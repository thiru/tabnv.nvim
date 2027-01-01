--- A plugin to use Neovim as a terminal multiplexor.

local M = {}

local default_config = require('tabnv.config')
local core = require('tabnv.core')
local ssh = require('tabnv.ssh')
local u = require('tabnv.utils')
local workspace = require('tabnv.workspace')
local helpers = require('tabnv.helpers')

M.new_tab = core.new_tab

---@class tabnv.Actions
---@field start_terminal fun()
---@field new_buffer_tab fun()
---@field new_terminal_tab fun()
---@field new_floating_terminal fun()
---@field new_vertical_split_terminal fun()
---@field new_horizontal_split_terminal fun()
---@field paste_system_clipboard fun()
---@field rename_tab fun()
---@field set_window_prefix fun()
---@field close_tab fun()
---@field force_exit fun()
---@field open_ssh_picker fun()
---@field change_directory fun(scope?: 'cwd'|tabnv.DirectoryPickerScope, on_choice?: fun(path: string))
---@field previous_tab fun()
---@field next_tab fun()
---@field go_to_tab fun(index: number)
---@field previous_workspace fun()
---@field next_workspace fun()
---@field last_active_workspace fun()
---@field rename_workspace fun()
---@field go_to_workspace fun(index: number)
---@field move_tab_left fun()
---@field move_tab_right fun()
---@field move_tab_to_workspace fun(index: number)

--- Public actions for custom keymaps and integrations.
---@type tabnv.Actions
M.actions = {
  start_terminal = core.start_terminal,
  new_buffer_tab = core.new_buffer_tab,
  new_terminal_tab = core.new_tab,
  new_floating_terminal = helpers.new_float_term,
  new_vertical_split_terminal = core.new_vertical_split_terminal,
  new_horizontal_split_terminal = core.new_horizontal_split_terminal,
  paste_system_clipboard = core.paste_system_clipboard,
  rename_tab = core.rename_tab_prompt,
  set_window_prefix = core.set_window_prefix_prompt,
  close_tab = core.close_tab,
  force_exit = core.force_exit,
  open_ssh_picker = function()
    require('tabnv.ssh.picker').picker()
  end,
  change_directory = function(scope, on_choice)
    require('tabnv.directory_picker').open(scope, on_choice)
  end,
  previous_tab = workspace.go_to_prev_tab,
  next_tab = workspace.go_to_next_tab,
  go_to_tab = workspace.go_to_tab_by_index,
  previous_workspace = workspace.go_to_prev_workspace,
  next_workspace = workspace.go_to_next_workspace,
  last_active_workspace = workspace.go_to_last_active_workspace,
  rename_workspace = workspace.rename_workspace_prompt,
  go_to_workspace = workspace.go_to_workspace_by_index,
  move_tab_left = workspace.move_tab_left,
  move_tab_right = workspace.move_tab_right,
  move_tab_to_workspace = workspace.move_tab_to_workspace,
}

--- Setup and start plugin.
---
---@param config tabnv.Config? Custom user configuration
---
---@return tabnv.Config config The effective configuration in use
function M.setup(config)
  local merged_config = vim.tbl_deep_extend('force', default_config, (config or {}))

  require('tabnv.directory_picker').setup(merged_config)
  core.setup(merged_config)
  ssh.setup(merged_config)

  if merged_config.lualine_enabled then
    require('tabnv.lualine').setup(merged_config.lualine_config)
  end

  local auto_start_cmd = vim.g.tabnv_auto_start_cmd
  if auto_start_cmd ~= nil and #auto_start_cmd > 0 then
    vim.api.nvim_create_autocmd('TermOpen', {
      once = true,
      callback = function(args)
        local terminal_buf = args.buf
        local close_autocmd
        close_autocmd = vim.api.nvim_create_autocmd('TermClose', {
          callback = function(close_args)
            if close_args.buf ~= terminal_buf then return end
            vim.api.nvim_del_autocmd(close_autocmd)
            local status = vim.v.event.status
            vim.schedule(function()
              if status == 0 then
                vim.cmd('qa!')
              else
                vim.cmd('cquit ' .. math.max(status, 1))
              end
            end)
          end,
        })
        u.with_timer(500, function()
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(args.buf) then return end
            local job_id = vim.b[args.buf].terminal_job_id
            if type(job_id) == 'number' then
              vim.api.nvim_chan_send(job_id, auto_start_cmd .. '; exit\r')
            end
          end)
        end)
      end,
      group = vim.api.nvim_create_augroup('tabnv_auto_start', { clear = true }),
    })
  end

  return merged_config
end

return M
