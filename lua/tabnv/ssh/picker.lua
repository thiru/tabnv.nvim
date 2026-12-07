--- Picker module for SSH connections using vim.ui.select.

local M = {}

local ssh_parser = require('tabnv.ssh.parser')

M.selected_host = ''

local targets = {
  { name = 'Current buffer', target = 'this' },
  { name = 'New tab', target = 'tab' },
  { name = 'Horizontal split', target = 'split' },
  { name = 'Vertical split', target = 'vsplit' },
}

--- Setup the picker.
---@param config table SSH config (tabnv.Config.ssh)
---@param on_picker_action fun(target: string) This function is run when a picker selection is made
---@see tabnv.ssh.launcher.open_ssh_terminal
M.setup = function(config, on_picker_action)
  M.on_picker_action = on_picker_action
  M.config = config

  vim.api.nvim_create_user_command(
    'TabnvSshPicker',
    M.picker,
    { bang = true, desc = 'Open SSH connection picker' }
  )
end

--- Get the host the user selected from the picker.
---@return string hostname The selected host name
M.get_user_sel_host = function()
  return M.selected_host
end

--- Open the SSH picker.
---@param _ table? Options from the user command
M.picker = function(_)
  M.selected_host = ''
  local hosts = ssh_parser.parse_hosts()
  if #hosts == 0 then
    vim.notify('No SSH hosts found in ~/.ssh/config or ~/.ssh/known_hosts.', vim.log.levels.INFO)
    return
  end

  vim.ui.select(hosts, { prompt = 'SSH host' }, function(host)
    if not host then
      return
    end

    M.selected_host = host
    vim.ui.select(targets, {
      prompt = 'Open SSH connection in',
      format_item = function(item)
        return item.name
      end,
    }, function(selection)
      if selection then
        M.on_picker_action(selection.target)
      end
    end)
  end)
end

return M
