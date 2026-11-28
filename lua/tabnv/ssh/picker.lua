--- Picker module for SSH connections using telescope.nvim or mini.pick.

local M = {}

local ssh_parser = require('tabnv.ssh.parser')

M.selected_host = ''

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
---@param opts table? Options for the picker
M.picker = function(opts)
  opts = opts or {}
  M.selected_host = ''

  local has_telescope = pcall(require, 'telescope.actions.state')
  if has_telescope then
    M.picker_telescope(opts)
    return
  end

  local has_mini_pick = pcall(require, 'mini.pick')
  if has_mini_pick then
    M.picker_mini_pick(opts)
    return
  end

  vim.notify(
    'SSH picker requires telescope.nvim or mini.pick. Install one to use the SSH picker.',
    vim.log.levels.ERROR
  )
end

M.picker_telescope = function(opts)
  local action_state = require('telescope.actions.state')
  local actions = require('telescope.actions')
  local conf = require('telescope.config').values
  local finders = require('telescope.finders')
  local pickers = require('telescope.pickers')

  pickers
    .new(opts, {
      prompt_title = 'SSH Picker',
      finder = finders.new_table({ results = ssh_parser.parse_hosts() }),
      sorter = conf.generic_sorter(opts),
      attach_mappings = function(prompt_bufnr, _)
        actions.select_default:replace(function()
          actions.close(prompt_bufnr)
          local sel = action_state.get_selected_entry()
          M.selected_host = sel and sel[1] or action_state.get_current_line()
          M.on_picker_action('this')
        end)

        actions.select_tab:replace(function()
          actions.close(prompt_bufnr)
          local sel = action_state.get_selected_entry()
          M.selected_host = sel and sel[1] or action_state.get_current_line()
          M.on_picker_action('tab')
        end)

        actions.select_horizontal:replace(function()
          actions.close(prompt_bufnr)
          local sel = action_state.get_selected_entry()
          M.selected_host = sel and sel[1] or action_state.get_current_line()
          M.on_picker_action('split')
        end)

        actions.select_vertical:replace(function()
          actions.close(prompt_bufnr)
          local sel = action_state.get_selected_entry()
          M.selected_host = sel and sel[1] or action_state.get_current_line()
          M.on_picker_action('vsplit')
        end)

        return true
      end,
    })
    :find()
end

M.picker_mini_pick = function(_)
  local mini_pick = require('mini.pick')
  local choose = function(target)
    return function()
      local matches = mini_pick.get_picker_matches()
      local host = matches and matches.current
      if not host then return false end

      M.selected_host = host
      vim.schedule(function() M.on_picker_action(target) end)
      return true
    end
  end

  mini_pick.start({
    source = {
      name = 'SSH Picker',
      items = ssh_parser.parse_hosts(),
    },
    mappings = {
      choose = '',
      choose_in_tabpage = '',
      choose_in_split = '',
      choose_in_vsplit = '',
      choose_marked = '',
      ssh_choose = { char = '<CR>', func = choose('this') },
      ssh_choose_in_tabpage = { char = '<C-t>', func = choose('tab') },
      ssh_choose_in_split = { char = '<C-s>', func = choose('split') },
      ssh_choose_in_vsplit = { char = '<C-v>', func = choose('vsplit') },
    },
  })
end

return M
