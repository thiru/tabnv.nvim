--- Utility functions.

local M = {}

local COMMAND_TAB_NAME_MAX_LENGTH = 30

function M.is_non_empty_string(val)
  return val and val ~= ''
end

function M.truncate_with_ellipsis(name, max_length)
  local ellipsis = '...'
  if not max_length or vim.fn.strchars(name) <= max_length then
    return name
  end

  if max_length <= vim.fn.strchars(ellipsis) then
    return vim.fn.strcharpart(ellipsis, 0, max_length)
  end

  return vim.fn.strcharpart(name, 0, max_length - vim.fn.strchars(ellipsis)) .. ellipsis
end

--- Runs `func` after `timeout` milliseconds.
---@param timeout number The timeout in milliseconds
---@param func function The function to execute
function M.with_timer(timeout, func)
  local timer = vim.uv.new_timer()
  if timer ~= nil then
    timer:start(timeout, 0, function()
      timer:stop()
      timer:close()
      func()
    end)
  end
end

--- Get path with home directory replaced with tilde.
---@param path string The path
function M.replace_home_with_tilde(path)
  local home_dir = vim.uv.os_homedir() or ''
  if vim.startswith(path, home_dir) then
    return '~' .. string.sub(path, #home_dir + 1)
  else
    return path
  end
end

function M.set_terminal_tab_var()
  vim.api.nvim_tabpage_set_var(0, 'is_terminal_tab', true)
end

function M.is_terminal_tab(tab)
  local is_terminal_tab_ok, is_terminal_tab = pcall(vim.api.nvim_tabpage_get_var, tab, 'is_terminal_tab')
  return is_terminal_tab_ok and is_terminal_tab
end

--- Get the name of the respective tab.
---@param tab number A tab page handle
function M.get_tab_name(tab)
  tab = tab or vim.api.nvim_get_current_tabpage()

  -- Show command if one is running:
  local tab_cmd_ok, tab_cmd = pcall(vim.api.nvim_tabpage_get_var, tab, 'tab_cmd')
  local user_def_tab_name_ok, user_def_tab_name =
    pcall(vim.api.nvim_tabpage_get_var, tab, 'user_def_tab_name')
  if tab_cmd_ok and M.is_non_empty_string(tab_cmd) then
    if user_def_tab_name_ok and M.is_non_empty_string(user_def_tab_name) then
      return ('%s: %s'):format(user_def_tab_name, tab_cmd)
    end
    return tab_cmd
  end

  -- Show user-defined name if it exists
  if user_def_tab_name_ok and M.is_non_empty_string(user_def_tab_name) then
    return user_def_tab_name
  end

  -- Show tab directory if it exists
  local tab_dir_ok, tab_dir = pcall(vim.api.nvim_tabpage_get_var, tab, 'tab_dir')
  if tab_dir_ok and M.is_non_empty_string(tab_dir) then
    return tab_dir
  end

  -- Fallback to the active buffer's filename
  local win = vim.api.nvim_tabpage_get_win(tab)
  local buf = vim.api.nvim_win_get_buf(win)
  local bufname = vim.api.nvim_buf_get_name(buf)
  return bufname:match('([^/\\]+)$') or '[No Name]'
end

--- Set a tab's name to what is given.
---@param name string The tab name or command name
---@param tab any? A tab page handle (defaults to the current tab)
---@param command boolean? Whether to set a temporary command name
function M.set_tab_name(name, tab, command)
  tab = tab or vim.api.nvim_get_current_tabpage()
  if command then
    vim.api.nvim_tabpage_set_var(tab, 'tab_cmd', M.truncate_with_ellipsis(name, COMMAND_TAB_NAME_MAX_LENGTH))
  else
    vim.api.nvim_tabpage_set_var(tab, 'user_def_tab_name', name)
  end
  vim.cmd('redrawtabline')
end

--- Clear a temporary command name from a tab.
---@param tab any A tab page handle
function M.clear_command_name(tab)
  pcall(vim.api.nvim_tabpage_del_var, tab, 'tab_cmd')
end

--- Determine if the current buffer is a terminal.
function M.is_terminal_buf()
  return type(vim.fn.getbufvar(vim.fn.bufnr(), 'terminal_job_id')) == 'number'
end

--- Sort the given strings such that strings starting with alphabetic characters precede those
--- starting with numeric characters.
--- This is useful for the SSH picker as we probably want named connections to be more visible that
--- IP addresses.
---@param a string
---@param b string
---@return boolean diff
function M.sort_alpha_before_number(a, b)
  local a_is_alphabetic = string.match(a, '^%a')
  local b_is_alphabetic = string.match(b, '^%a')

  if a_is_alphabetic and not b_is_alphabetic then
    return true
  elseif not a_is_alphabetic and b_is_alphabetic then
    return false
  end

  return a < b
end

--- Get details of valid buffers in the current tab.
---@param tab number? A tab page handle (defaults to the current tab)
function M.buffer_tabs(tab)
  local tabnr = tab or vim.api.nvim_get_current_tabpage()
  local windows = vim.api.nvim_tabpage_list_wins(tabnr)
  local buffers = {}

  for _, win in ipairs(windows) do
    local buf_id = vim.api.nvim_win_get_buf(win)
    if not buffers[buf_id] then
      local buf_info = {
        id = buf_id,
        name = vim.api.nvim_buf_get_name(buf_id),
        is_valid = vim.api.nvim_buf_is_valid(buf_id),
        is_loaded = vim.api.nvim_buf_is_loaded(buf_id),
        is_modified = vim.api.nvim_get_option_value('modified', { buf = buf_id }),
        is_listed = vim.api.nvim_get_option_value('buflisted', { buf = buf_id }),
        -- filetype = vim.api.nvim_get_option_value('filetype', {buf=buf_id}),
        -- line_count = vim.api.nvim_buf_line_count(buf_id)
      }

      if buf_info.is_valid and buf_info.is_listed and buf_info.is_loaded then
        table.insert(buffers, buf_info)
      end
    end
  end

  return buffers
end

--- Determine if the given tab is empty.
---@param tab number? A tab page handle (defaults to the current tab)
function M.is_empty_tab(tab)
  local buffers = M.buffer_tabs(tab)

  if #buffers == 0 then
    return true
  end

  return #buffers == 1 and buffers[1].name == '' and buffers[1].is_modified == false
end

--- Save terminal mode and cursor position for the current window.
function M.save_terminal_window_state()
  local win = vim.api.nvim_get_current_win()
  local coord = vim.api.nvim_win_get_cursor(win)
  vim.api.nvim_win_set_var(win, 'tabnv_lastmode', vim.fn.mode())
  vim.api.nvim_win_set_var(win, 'tabnv_lastline', coord[1])
  vim.api.nvim_win_set_var(win, 'tabnv_lastcol', coord[2])
end

--- Restore terminal mode and, when returning to normal mode, its saved cursor position.
function M.restore_terminal_window_state()
  local win = vim.api.nvim_get_current_win()
  local get_lastmode_ok, last_mode = pcall(vim.api.nvim_win_get_var, win, 'tabnv_lastmode')

  -- NOTE: no point in continuing if we don't have a mode stored
  if not get_lastmode_ok then
    return
  end

  local cur_mode = vim.fn.mode()

  if last_mode == 't' and cur_mode ~= 't' then
    vim.api.nvim_feedkeys('i', 'n', false)
  elseif (last_mode == 'n' or last_mode == 'nt') and cur_mode ~= 'n' and cur_mode ~= 'nt' then
    vim.api.nvim_feedkeys(
      vim.api.nvim_replace_termcodes('<C-\\><C-n>', true, false, true),
      'n',
      false
    )

    local line_ok, line = pcall(vim.api.nvim_win_get_var, win, 'tabnv_lastline')
    local col_ok, col = pcall(vim.api.nvim_win_get_var, win, 'tabnv_lastcol')
    if line_ok and col_ok then
      local bufnr = vim.api.nvim_win_get_buf(win)
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == bufnr then
          pcall(vim.api.nvim_win_set_cursor, win, { line, col })
        end
      end)
    end
  end
end

return M
