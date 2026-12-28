--- Default Lualine layout for tabnv.

local M = {}

local function is_non_terminal_buffer()
  return vim.bo.buftype ~= 'terminal'
end

local function show_winbar()
  return is_non_terminal_buffer()
end

local function get_cwd()
  return require('tabnv.utils').replace_home_with_tilde(vim.fn.getcwd())
end

local function get_file_parent()
  local abs_path = vim.api.nvim_buf_get_name(0)
  if abs_path == '' then
    return ''
  end

  local cwd = vim.fn.getcwd()
  local final_path = abs_path
  if vim.startswith(abs_path, cwd) then
    final_path = string.sub(abs_path, #cwd + 2)
  end

  local parent_dir = ''
  for dir in vim.fs.parents(final_path) do
    parent_dir = dir
    break
  end

  if parent_dir == '' or parent_dir == '.' then
    return ''
  end

  return require('tabnv.utils').replace_home_with_tilde(parent_dir) .. '/'
end

--- Get the location in the buffer: line, column, and current line percentage.
local function buffer_location()
  if vim.fn.mode():find('t') then
    return ''
  end

  return '%{printf("%d:%d|%d%%", line("."), col("."), float2nr(100.0 * line(".") / line("$")))}'
end

--- Update a terminal buffer's term:// name when its shell reports a new cwd via OSC 7.
--- This keeps Lualine's Git branch component in sync with the terminal directory.
local function update_terminal_name_from_osc7(ev, lualine)
  local buf = ev.buf
  if vim.bo[buf].buftype ~= 'terminal' then
    return
  end

  local uri = ev.data.sequence:match('\027%]7;(.*)')
  if not uri then
    return
  end
  uri = uri:gsub('\007$', ''):gsub('\027\\$', '')

  local path = uri:match('^file://[^/]*(/.*)$')
  if not path then
    return
  end

  local ok, cwd = pcall(vim.uri.to_fname, 'file://' .. path)
  if not ok or vim.fn.isdirectory(cwd) ~= 1 then
    return
  end

  local name = vim.api.nvim_buf_get_name(buf)
  local suffix = name:match('^term://.-(//.*)$')
  if not suffix then
    return
  end

  local new_name = 'term://' .. cwd .. suffix
  if new_name == name then
    return
  end

  vim.api.nvim_buf_set_name(buf, new_name)

  if vim.api.nvim_get_current_buf() == buf then
    local branch_ok, branch = pcall(require, 'lualine.components.branch.git_branch')
    if branch_ok then
      branch.find_git_dir()
    end
    lualine.refresh()
  end
end

function M.setup(overrides)
  local ok, lualine = pcall(require, 'lualine')
  if not ok then
    vim.notify_once(
      'tabnv: lualine_enabled is true, but Lualine is not installed; install nvim-lualine/lualine.nvim with your plugin manager or set lualine_enabled = false',
      vim.log.levels.WARN
    )
    return
  end

  local workspace = require('tabnv.workspace')

  local setup_config = {
    options = {
      always_show_tabline = false,
      disabled_filetypes = {
        winbar = { 'aerial', 'DiffviewFileHistory' },
      },
      icons_enabled = true,
      component_separators = '',
      globalstatus = true,
      section_separators = '',
    },

    tabline = {
      lualine_a = {
        workspace.tabline_workspaces,
      },
      lualine_b = {
        { workspace.get_active_workspace_name, separator = { right = '' } },
      },
      lualine_z = {
        { workspace.tabline_tabs, padding = { left = 0, right = 0 } },
      },
    },

    winbar = {
      lualine_c = {
        {
          'buffers',
          cond = show_winbar,
          symbols = {
            alternate_file = '',
          },
        },
      },
    },
    inactive_winbar = {
      lualine_c = {
        { 'filename', cond = show_winbar, path = 0 },
      },
    },

    sections = {
      lualine_a = {
        { get_cwd },
        { get_file_parent, cond = is_non_terminal_buffer, color = 'Directory' },
      },
      lualine_b = {},
      lualine_c = {},
      lualine_x = {
        'selectioncount',
        'searchcount',
      },
      lualine_y = {
        { buffer_location, color = 'Directory' },
      },
      lualine_z = {
        { 'branch', color = 'ErrorMsg' },
      },
    },
  }

  lualine.setup(vim.tbl_extend('force', setup_config, overrides or {}))

  vim.api.nvim_create_autocmd('TermRequest', {
    group = vim.api.nvim_create_augroup('tabnv_lualine_termrequest_osc7', { clear = true }),
    desc = 'Update terminal buffer name from OSC 7 cwd for Lualine',
    callback = function(ev)
      update_terminal_name_from_osc7(ev, lualine)
    end,
  })
end

return M
