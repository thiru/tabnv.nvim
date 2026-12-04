local u = require('tabnv.utils')

local icons = {
  process_running = '◉',
  process_active = '⚙',
  agent_running = '✦',
  terminal_tab = ' ',
  regular_tab = '󰈙 ',
}

local function cwd_name(path)
  local full_path = vim.fn.fnamemodify(path or vim.fn.getcwd(), ':p')
  local trimmed_path = full_path:gsub('[\\/]+$', '')
  if trimmed_path == '' then
    return full_path
  end

  local name = vim.fn.fnamemodify(trimmed_path, ':t')
  return name ~= '' and name or trimmed_path
end

local function new_workspace(id)
  return {
    id = id,
    name = cwd_name(),
    has_custom_name = false,
    first_tab = nil,
    tabs = {},
    recent_tabs = {},
  }
end

local function remember_active_tab(workspace, tab)
  if not workspace then
    return
  end

  workspace.recent_tabs = workspace.recent_tabs or {}
  for i = #workspace.recent_tabs, 1, -1 do
    if workspace.recent_tabs[i] == tab then
      table.remove(workspace.recent_tabs, i)
    end
  end
  table.insert(workspace.recent_tabs, 1, tab)
  workspace.last_active_tab = tab
end

local function update_workspace_name(workspace, tab)
  if not workspace or workspace.has_custom_name then
    return
  end

  workspace.first_tab = workspace.first_tab or tab
  if workspace.first_tab and vim.api.nvim_tabpage_is_valid(workspace.first_tab) then
    local tabnr = vim.api.nvim_tabpage_get_number(workspace.first_tab)
    workspace.name = cwd_name(vim.fn.getcwd(-1, tabnr))
  end
end

local M = {
  state = {
    all_workspaces = {},
    active_workspace = nil,
    previous_workspace = nil,
    pending_tab_after_close = nil,
    cached_tabline_workspaces = '',
    cached_tabline_tabs = '',
  },
}

function M.setup(config)
  M.state.all_workspaces[1] = new_workspace(1)
  M.state.active_workspace = M.state.all_workspaces[1]
  M.add_tab_to_workspace()
  M.recompute_tabline_workspaces()
  M.update_window_title()

  if config.default_keymaps_enabled then
    -- Go to tab: prev/next
    vim.keymap.set({ 'n', 't' }, '<C-h>', M.go_to_prev_tab, { desc = 'Go to previous tab' })
    vim.keymap.set({ 'n', 't' }, '<C-S-tab>', M.go_to_prev_tab, { desc = 'Go to previous tab' })
    vim.keymap.set({ 'n', 't' }, '<C-l>', M.go_to_next_tab, { desc = 'Go to next tab' })
    vim.keymap.set({ 'n', 't' }, '<C-tab>', M.go_to_next_tab, { desc = 'Go to next tab' })

    -- Go to tab: 1 -> 10
    vim.keymap.set('n', config.leader .. 'g1', function()
      M.go_to_tab_by_index(1)
    end, { desc = 'Go to tab 1' })
    vim.keymap.set('n', config.leader .. 'g2', function()
      M.go_to_tab_by_index(2)
    end, { desc = 'Go to tab 2' })
    vim.keymap.set('n', config.leader .. 'g3', function()
      M.go_to_tab_by_index(3)
    end, { desc = 'Go to tab 3' })
    vim.keymap.set('n', config.leader .. 'g4', function()
      M.go_to_tab_by_index(4)
    end, { desc = 'Go to tab 4' })
    vim.keymap.set('n', config.leader .. 'g5', function()
      M.go_to_tab_by_index(5)
    end, { desc = 'Go to tab 5' })
    vim.keymap.set('n', config.leader .. 'g6', function()
      M.go_to_tab_by_index(6)
    end, { desc = 'Go to tab 6' })
    vim.keymap.set('n', config.leader .. 'g7', function()
      M.go_to_tab_by_index(7)
    end, { desc = 'Go to tab 7' })
    vim.keymap.set('n', config.leader .. 'g8', function()
      M.go_to_tab_by_index(8)
    end, { desc = 'Go to tab 8' })
    vim.keymap.set('n', config.leader .. 'g9', function()
      M.go_to_tab_by_index(9)
    end, { desc = 'Go to tab 9' })
    vim.keymap.set('n', config.leader .. 'g0', function()
      M.go_to_tab_by_index(10)
    end, { desc = 'Go to tab 10' })

    -- Go to workspace: prev/next
    vim.keymap.set(
      { 'n', 't' },
      '<C-,>',
      M.go_to_prev_workspace,
      { desc = 'Go to previous workspace' }
    )
    vim.keymap.set({ 'n', 't' }, '<C-.>', M.go_to_next_workspace, { desc = 'Go to next workspace' })

    -- Go to workspace: last active
    vim.keymap.set(
      { 'n', 't' },
      '<C-`>',
      M.go_to_last_active_workspace,
      { desc = 'Go to last active workspace' }
    )

    -- Rename workspace
    vim.keymap.set(
      'n',
      config.leader .. 'R',
      M.rename_workspace_prompt,
      { desc = 'Rename workspace' }
    )

    -- Go to workspace: 1 -> 10
    vim.keymap.set({ 'n', 't' }, '<C-1>', function()
      M.go_to_workspace_by_index(1)
    end, { desc = 'Go to workspace 1' })
    vim.keymap.set({ 'n', 't' }, '<C-2>', function()
      M.go_to_workspace_by_index(2)
    end, { desc = 'Go to workspace 2' })
    vim.keymap.set({ 'n', 't' }, '<C-3>', function()
      M.go_to_workspace_by_index(3)
    end, { desc = 'Go to workspace 3' })
    vim.keymap.set({ 'n', 't' }, '<C-4>', function()
      M.go_to_workspace_by_index(4)
    end, { desc = 'Go to workspace 4' })
    vim.keymap.set({ 'n', 't' }, '<C-5>', function()
      M.go_to_workspace_by_index(5)
    end, { desc = 'Go to workspace 5' })
    vim.keymap.set({ 'n', 't' }, '<C-6>', function()
      M.go_to_workspace_by_index(6)
    end, { desc = 'Go to workspace 6' })
    vim.keymap.set({ 'n', 't' }, '<C-7>', function()
      M.go_to_workspace_by_index(7)
    end, { desc = 'Go to workspace 7' })
    vim.keymap.set({ 'n', 't' }, '<C-8>', function()
      M.go_to_workspace_by_index(8)
    end, { desc = 'Go to workspace 8' })
    vim.keymap.set({ 'n', 't' }, '<C-9>', function()
      M.go_to_workspace_by_index(9)
    end, { desc = 'Go to workspace 9' })
    vim.keymap.set({ 'n', 't' }, '<C-0>', function()
      M.go_to_workspace_by_index(10)
    end, { desc = 'Go to workspace 10' })

    -- Move tab: left/right
    vim.keymap.set({ 'n', 't' }, '<C-S-h>', M.move_tab_left, { desc = 'Move tab left' })
    vim.keymap.set({ 'n', 't' }, '<C-S-l>', M.move_tab_right, { desc = 'Move tab right' })

    -- Move tab: to workspace 1 -> 10
    vim.keymap.set({ 'n', 't' }, '<C-!>', function()
      M.move_tab_to_workspace(1)
    end, { desc = 'Move tab to workspace 1' })
    vim.keymap.set({ 'n', 't' }, '<C-@>', function()
      M.move_tab_to_workspace(2)
    end, { desc = 'Move tab to workspace 2' })
    vim.keymap.set({ 'n', 't' }, '<C-#>', function()
      M.move_tab_to_workspace(3)
    end, { desc = 'Move tab to workspace 3' })
    vim.keymap.set({ 'n', 't' }, '<C-$>', function()
      M.move_tab_to_workspace(4)
    end, { desc = 'Move tab to workspace 4' })
    vim.keymap.set({ 'n', 't' }, '<C-%>', function()
      M.move_tab_to_workspace(5)
    end, { desc = 'Move tab to workspace 5' })
    vim.keymap.set({ 'n', 't' }, '<C-^>', function()
      M.move_tab_to_workspace(6)
    end, { desc = 'Move tab to workspace 6' })
    vim.keymap.set({ 'n', 't' }, '<C-&>', function()
      M.move_tab_to_workspace(7)
    end, { desc = 'Move tab to workspace 7' })
    vim.keymap.set({ 'n', 't' }, '<C-*>', function()
      M.move_tab_to_workspace(8)
    end, { desc = 'Move tab to workspace 8' })
    vim.keymap.set({ 'n', 't' }, '<C-(>', function()
      M.move_tab_to_workspace(9)
    end, { desc = 'Move tab to workspace 9' })
    vim.keymap.set({ 'n', 't' }, '<C-)>', function()
      M.move_tab_to_workspace(10)
    end, { desc = 'Move tab to workspace 10' })
  end

  vim.api.nvim_create_autocmd('TabNew', {
    callback = function()
      M.add_tab_to_workspace()
      M.recompute_tabline_workspaces()
    end,
    group = vim.api.nvim_create_augroup('tabnv_workspace_tabnew', { clear = true }),
  })

  vim.api.nvim_create_autocmd('TabEnter', {
    callback = function()
      local curr_tab = vim.api.nvim_get_current_tabpage()

      -- Reconcile the active workspace with the tab actually displayed. The
      -- user may have switched tabs without using the plugin's keymaps
      -- (e.g. `gt`, `:tabnext`, mouse clicks), which would otherwise leave
      -- the workspace state pointing at an unrelated workspace while the
      -- current tab belongs to another one.
      local containing = M.get_workspace_containing_tab(curr_tab)
      if containing and containing ~= M.state.active_workspace then
        local prev = M.state.active_workspace
        -- Only remember the workspace we're leaving if it still exists, so we
        -- don't record a workspace that was just emptied and removed.
        if prev and M.state.all_workspaces[prev.id] == prev then
          M.state.previous_workspace = prev
        end
        M.state.active_workspace = containing
      elseif not containing and M.state.active_workspace then
        -- A tab that isn't tracked anywhere (e.g. TabNew autocmds were
        -- disabled): attribute it to the active workspace so navigation
        -- within the workspace keeps working.
        table.insert(M.state.active_workspace.tabs, curr_tab)
      end

      if M.state.active_workspace then
        remember_active_tab(M.state.active_workspace, curr_tab)
        update_workspace_name(M.state.active_workspace, curr_tab)
      end

      M.recompute_tabline_workspaces()
      M.update_window_title()
    end,
    group = vim.api.nvim_create_augroup('tabnv_workspace_tabenter', { clear = true }),
  })

  vim.api.nvim_create_autocmd('TabClosedPre', {
    callback = function()
      M.remove_tab_from_workspace()
    end,
    group = vim.api.nvim_create_augroup('tabnv_workspace_tabclosedpre', { clear = true }),
  })

  vim.api.nvim_create_autocmd('TabClosed', {
    callback = function()
      local tab = M.state.pending_tab_after_close
      M.state.pending_tab_after_close = nil
      if tab then
        vim.schedule(function()
          if vim.api.nvim_tabpage_is_valid(tab) then
            vim.api.nvim_set_current_tabpage(tab)
          end
        end)
      end
    end,
    group = vim.api.nvim_create_augroup('tabnv_workspace_tabclosed', { clear = true }),
  })

  vim.api.nvim_create_autocmd('DirChanged', {
    callback = function()
      update_workspace_name(M.state.active_workspace)
      M.recompute_tabline_workspaces()
      vim.cmd('redrawstatus')
      M.update_window_title()
    end,
    group = vim.api.nvim_create_augroup('tabnv_workspace_dirchanged', { clear = true }),
  })
end

--- Get (cached) workspace labels for the tabline.
function M.tabline_workspaces()
  return M.state.cached_tabline_workspaces
end

--- Get (cached) tab labels for the active workspace.
function M.tabline_tabs()
  return M.state.cached_tabline_tabs
end

--- Get the name of the active workspace.
---@return string name The active workspace's name, or an empty string
function M.get_active_workspace_name()
  update_workspace_name(M.state.active_workspace)
  return M.state.active_workspace and M.state.active_workspace.name or ''
end

--- Update the window title with the optional prefix, active workspace, and tab name.
function M.update_window_title()
  local workspace_name = M.get_active_workspace_name()
  local tab_name = u.get_tab_name()
  local title = workspace_name ~= '' and (workspace_name .. ': ' .. tab_name) or tab_name
  vim.opt.titlestring = (vim.g.tabnv_window_prefix and (vim.g.tabnv_window_prefix .. ': ') or '')
    .. title
end

--- Show a prompt to rename the active workspace.
function M.rename_workspace_prompt()
  local curr_name = M.get_active_workspace_name()
  local new_name = vim.fn.input('Workspace Name: ', curr_name)

  if M.state.active_workspace then
    M.state.active_workspace.name = new_name
    M.state.active_workspace.has_custom_name = true
    vim.cmd('redrawstatus')
    M.update_window_title()
  end
end

local function tab_has_running_process(tab)
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.b[bufnr].tabnv_osc133_start_tab == tab then
      return true
    end
  end
  return false
end

local function tab_has_active_process(tab)
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.b[bufnr].tabnv_osc133_start_tab == tab and vim.b[bufnr].tabnv_output_active then
      return true
    end
  end
  return false
end

local function workspace_has_running_process(workspace)
  for _, tab in ipairs(workspace.tabs or {}) do
    if vim.api.nvim_tabpage_is_valid(tab) and tab_has_running_process(tab) then
      return true
    end
  end
  return false
end

local function workspace_has_active_process(workspace)
  for _, tab in ipairs(workspace.tabs or {}) do
    if vim.api.nvim_tabpage_is_valid(tab) and tab_has_active_process(tab) then
      return true
    end
  end
  return false
end

local function tab_has_agent_activity(tab)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    local bufnr = vim.api.nvim_win_get_buf(win)
    if vim.b[bufnr].tabnv_osc94_active then
      return true
    end
  end
  return false
end

local function workspace_has_agent_activity(workspace)
  for _, tab in ipairs(workspace.tabs or {}) do
    if vim.api.nvim_tabpage_is_valid(tab) and tab_has_agent_activity(tab) then
      return true
    end
  end
  return false
end

--- Recompute the cached tab labels for the active workspace.
function M.recompute_tabline_tabs()
  local workspace = M.state.active_workspace
  if not workspace then
    M.state.cached_tabline_tabs = ''
    return M.state.cached_tabline_tabs
  end

  local current_tab = vim.api.nvim_get_current_tabpage()
  local tabs = {}
  local valid_tab_count = 0
  local has_running_activity = false

  for _, tab in ipairs(workspace.tabs or {}) do
    if vim.api.nvim_tabpage_is_valid(tab) then
      valid_tab_count = valid_tab_count + 1
      local running = tab_has_running_process(tab)
      local process_active = tab_has_active_process(tab)
      local agent_active = tab_has_agent_activity(tab)
      has_running_activity = has_running_activity or running or agent_active
      local ok, name = pcall(u.get_tab_name, tab)
      if ok and name then
        local highlight = tab == current_tab and '%#TabLineSel#' or '%#TabLine#'
        local display_name = name == '[No Name]' and '' or name
        if display_name == '' then
          display_name =
            u.replace_home_with_tilde(vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab)))
        end
        if display_name == workspace.name then
          display_name = ''
        end
        local icon = u.is_terminal_tab(tab) and icons.terminal_tab or icons.regular_tab
        local indicator = agent_active and (icons.agent_running .. ' ')
          or (process_active and (icons.process_active .. ' '))
          or (running and (icons.process_running .. ' ') or '')
        local label = string.format(
          '%s %s %s%s %%*',
          highlight,
          icon,
          indicator,
          display_name:gsub('%%', '%%%%')
        )
        table.insert(tabs, label)
      end
    end
  end

  -- Keep the usual single-tab layout compact, but reveal the label while a
  -- command or agent task is active so its indicator remains visible.
  if valid_tab_count == 1 and not has_running_activity then
    tabs = {}
  end

  M.state.cached_tabline_tabs = table.concat(tabs)
  return M.state.cached_tabline_tabs
end

function M.recompute_tabline_workspaces()
  if not M.state.active_workspace then
    M.state.cached_tabline_workspaces = ''
    M.recompute_tabline_tabs()
    return
  end

  update_workspace_name(M.state.active_workspace)

  local workspaces = M.state.all_workspaces
  local workspace_ids = vim.tbl_keys(workspaces)
  table.sort(workspace_ids)

  M.state.cached_tabline_workspaces = table.concat(vim.tbl_map(function(id)
    local workspace = workspaces[id]
    local highlight = id == M.state.active_workspace.id and '%#Directory#' or '%#Whitespace#'
    local indicator = ''
    if workspace_has_agent_activity(workspace) then
      indicator = ' ' .. icons.agent_running
    elseif workspace_has_active_process(workspace) then
      indicator = ' ' .. icons.process_active
    elseif workspace_has_running_process(workspace) then
      indicator = ' ' .. icons.process_running
    end
    local trailing_space = indicator == '' and ' ' or ''
    return string.format('%s %s%s%s%%*', highlight, id, indicator, trailing_space)
  end, workspace_ids))
  M.recompute_tabline_tabs()
end

--- Remove the given tab from every workspace's tab list and clear any
--- references to it. A tab is only ever tracked by exactly one workspace.
---@param tab number A tab page handle
function M.untrack_tab(tab)
  for _, ws in pairs(M.state.all_workspaces) do
    if type(ws.tabs) == 'table' then
      local cleaned = {}
      for _, tracked in ipairs(ws.tabs) do
        if tracked ~= tab then
          table.insert(cleaned, tracked)
        end
      end
      ws.tabs = cleaned
    end
    if ws.last_active_tab == tab then
      ws.last_active_tab = nil
    end
    if type(ws.recent_tabs) == 'table' then
      for i = #ws.recent_tabs, 1, -1 do
        if ws.recent_tabs[i] == tab then
          table.remove(ws.recent_tabs, i)
        end
      end
    end
  end
end

--- Find the workspace that tracks the given tab page.
--- Prefers the active workspace when it already tracks the tab.
---@param tab number A tab page handle
---@return table? workspace The workspace tracking `tab`, or nil
function M.get_workspace_containing_tab(tab)
  local workspaces = M.state.all_workspaces

  if M.state.active_workspace then
    local active_tabs = M.state.active_workspace.tabs or {}
    for _, tracked in ipairs(active_tabs) do
      if tracked == tab then
        return M.state.active_workspace
      end
    end
  end

  local workspace_ids = vim.tbl_keys(workspaces)
  table.sort(workspace_ids)

  for _, id in ipairs(workspace_ids) do
    for _, tracked in ipairs(workspaces[id].tabs or {}) do
      if tracked == tab then
        return workspaces[id]
      end
    end
  end

  return nil
end

function M.add_tab_to_workspace()
  local new_tab = vim.api.nvim_get_current_tabpage()
  local workspace = M.state.active_workspace
  if not workspace then
    return
  end

  -- The new tab must not already be tracked by another workspace
  M.untrack_tab(new_tab)

  local tabs = workspace.tabs
  local insert_pos = #tabs + 1

  local last_active_tab = workspace.last_active_tab
  if last_active_tab then
    for i = 1, #tabs do
      if tabs[i] == last_active_tab then
        insert_pos = i + 1
        break
      end
    end
  end

  table.insert(tabs, insert_pos, new_tab)
  remember_active_tab(workspace, new_tab)
  update_workspace_name(workspace, new_tab)
end

function M.remove_tab_from_workspace()
  M.state.pending_tab_after_close = nil
  local curr_tab = vim.api.nvim_get_current_tabpage()
  local workspaces = M.state.all_workspaces

  -- NOTE: don't assume the tab being closed belongs to the active workspace.
  -- The state can drift in some edge cases, so locate the workspace that
  -- actually tracks this tab.
  local containing_ws
  for _, ws in pairs(workspaces) do
    for _, tab in ipairs(ws.tabs or {}) do
      if tab == curr_tab then
        containing_ws = ws
        break
      end
    end
    if containing_ws then
      break
    end
  end

  -- If this workspace has another tab, restore its most recently active tab
  -- after Neovim performs its normal close-tab selection.
  local restore_tab
  if containing_ws and #containing_ws.tabs > 1 then
    local function is_remaining_tab(tab)
      if not tab or tab == curr_tab or not vim.api.nvim_tabpage_is_valid(tab) then
        return false
      end
      for _, tracked in ipairs(containing_ws.tabs) do
        if tracked == tab then
          return true
        end
      end
      return false
    end

    for _, tab in ipairs(containing_ws.recent_tabs or {}) do
      if is_remaining_tab(tab) then
        restore_tab = tab
        break
      end
    end
    if not restore_tab then
      for _, tab in ipairs(containing_ws.tabs) do
        if is_remaining_tab(tab) then
          restore_tab = tab
          break
        end
      end
    end
  end

  -- Remove the closing tab from every workspace's tab list and clear references
  -- to it, so duplicate trackings and stale last_active_tab pointers left
  -- over from earlier state drift don't survive the close.
  M.untrack_tab(curr_tab)
  if restore_tab then
    M.state.pending_tab_after_close = restore_tab
  end

  if not containing_ws then
    M.recompute_tabline_workspaces()
    return
  end

  -- NOTE: don't re-assign `active_workspace` to the workspace that owned the
  -- closed tab. The closed tab may not belong to the active workspace (e.g.
  -- the user closed a tab of a workspace reached without the plugin's
  -- keymaps), so forcing it here would desync state from the tab actually on
  -- display. Attribution to the tab the user ends up on is handled by the
  -- TabEnter autocommand instead.

  local tabs = containing_ws.tabs
  local curr_workspace_id = containing_ws.id

  -- When the last tab of a workspace is closed, delete the (now empty) workspace.
  if #tabs == 0 then
    local workspace_ids = vim.tbl_keys(workspaces)
    table.sort(workspace_ids)

    -- Always keep at least one workspace around.
    if #workspace_ids <= 1 then
      M.recompute_tabline_workspaces()
      return
    end

    workspaces[curr_workspace_id] = nil

    -- Don't keep `previous_workspace` pointing at the workspace that was just
    -- removed.
    local prev_workspace = M.state.previous_workspace
    if prev_workspace == nil or prev_workspace.id == curr_workspace_id then
      workspace_ids = vim.tbl_keys(workspaces)
      table.sort(workspace_ids)
      M.state.previous_workspace = workspaces[workspace_ids[#workspace_ids]]
      for j = #workspace_ids, 1, -1 do
        if workspace_ids[j] < curr_workspace_id then
          M.state.previous_workspace = workspaces[workspace_ids[j]]
          break
        end
      end
    end
  end

  M.recompute_tabline_workspaces()
end

function M.go_to_prev_tab()
  local curr_tab = vim.api.nvim_get_current_tabpage()
  local tabs = M.state.active_workspace.tabs

  if #tabs == 1 then
    return
  elseif tabs[1] == curr_tab then
    vim.api.nvim_set_current_tabpage(tabs[#tabs])
    return
  end

  for i = 2, #tabs do
    if tabs[i] == curr_tab then
      local prev_tab = tabs[i - 1]
      vim.api.nvim_set_current_tabpage(prev_tab)
      break
    end
  end
end

function M.go_to_next_tab()
  local curr_tab = vim.api.nvim_get_current_tabpage()
  local tabs = M.state.active_workspace.tabs

  if #tabs == 1 then
    return
  elseif tabs[#tabs] == curr_tab then
    vim.api.nvim_set_current_tabpage(tabs[1])
    return
  end

  for i = 1, #tabs do
    if tabs[i] == curr_tab then
      local next_tab = tabs[i + 1]
      vim.api.nvim_set_current_tabpage(next_tab)
      break
    end
  end
end

function M.get_workspace_target_tab(workspace)
  if not workspace or not workspace.tabs then
    return vim.api.nvim_get_current_tabpage()
  end

  if workspace.last_active_tab and vim.api.nvim_tabpage_is_valid(workspace.last_active_tab) then
    for _, tab in ipairs(workspace.tabs) do
      if tab == workspace.last_active_tab then
        return tab
      end
    end
  end

  -- Fall back to the first still-valid tab so we never navigate to a closed tab
  for _, tab in ipairs(workspace.tabs) do
    if vim.api.nvim_tabpage_is_valid(tab) then
      return tab
    end
  end

  -- Last resort: any live tab page (there is always at least one)
  local tabs = vim.api.nvim_list_tabpages()
  if #tabs > 0 then
    return tabs[1]
  end

  return vim.api.nvim_get_current_tabpage()
end

function M.go_to_tab_by_index(idx)
  local tabs = M.state.active_workspace and M.state.active_workspace.tabs or {}
  if idx >= 1 and idx <= #tabs then
    vim.api.nvim_set_current_tabpage(tabs[idx])
  end
end

function M.go_to_workspace_by_index(idx)
  local workspaces = M.state.all_workspaces
  if idx < 1 or idx == M.state.active_workspace.id then
    return
  end

  if workspaces[idx] then
    M.state.previous_workspace = M.state.active_workspace
    M.state.active_workspace = workspaces[idx]
    vim.api.nvim_set_current_tabpage(M.get_workspace_target_tab(workspaces[idx]))
  else
    local new_workspace = new_workspace(idx)
    M.state.active_workspace = new_workspace
    workspaces[idx] = new_workspace
    vim.cmd('tabnew')
    local home = vim.uv.os_homedir()
    if home then
      vim.cmd('tcd ' .. vim.fn.fnameescape(home))
    end
  end
end

function M.go_to_prev_workspace()
  local workspaces = M.state.all_workspaces
  local workspace_ids = vim.tbl_keys(workspaces)
  table.sort(workspace_ids)

  if #workspace_ids <= 1 then
    return
  end

  local curr_workspace_id = M.state.active_workspace.id

  for i = #workspace_ids, 1, -1 do
    if workspace_ids[i] < curr_workspace_id then
      M.state.previous_workspace = M.state.active_workspace
      M.state.active_workspace = workspaces[workspace_ids[i]]
      vim.api.nvim_set_current_tabpage(M.get_workspace_target_tab(workspaces[workspace_ids[i]]))
      return
    end
  end

  M.state.previous_workspace = M.state.active_workspace
  M.state.active_workspace = workspaces[workspace_ids[#workspace_ids]]
  vim.api.nvim_set_current_tabpage(
    M.get_workspace_target_tab(workspaces[workspace_ids[#workspace_ids]])
  )
end

function M.go_to_next_workspace()
  local workspaces = M.state.all_workspaces
  local workspace_ids = vim.tbl_keys(workspaces)
  table.sort(workspace_ids)

  if #workspace_ids <= 1 then
    return
  end

  local curr_workspace_id = M.state.active_workspace.id

  for i = 1, #workspace_ids do
    if workspace_ids[i] > curr_workspace_id then
      M.state.previous_workspace = M.state.active_workspace
      M.state.active_workspace = workspaces[workspace_ids[i]]
      vim.api.nvim_set_current_tabpage(M.get_workspace_target_tab(workspaces[workspace_ids[i]]))
      return
    end
  end

  M.state.previous_workspace = M.state.active_workspace
  M.state.active_workspace = workspaces[workspace_ids[1]]
  vim.api.nvim_set_current_tabpage(M.get_workspace_target_tab(workspaces[workspace_ids[1]]))
end

function M.go_to_last_active_workspace()
  local prev = M.state.previous_workspace
  local curr = M.state.active_workspace
  if not prev or prev == curr then
    return
  end

  -- Don't navigate to a workspace that no longer has any tabs
  if not prev.tabs or #prev.tabs == 0 then
    M.state.previous_workspace = nil
    return
  end

  M.state.previous_workspace = curr
  M.state.active_workspace = prev
  vim.api.nvim_set_current_tabpage(M.get_workspace_target_tab(prev))
end

function M.move_tab_to_workspace(target_ws_idx)
  -- don't do anything if current/same workspace is selected
  if target_ws_idx == M.state.active_workspace.id then
    return
  end

  local workspace_to_save = M.state.active_workspace

  local curr_tab = vim.api.nvim_get_current_tabpage()

  -- The tab is moving to the target workspace, so it must be tracked by no
  -- other workspace. This also heals duplicate trackings from earlier state
  -- drift.
  M.untrack_tab(curr_tab)

  local workspaces = M.state.all_workspaces
  local curr_id = workspace_to_save.id

  -- if current workspace is now empty, remove the entire workspace
  if #workspace_to_save.tabs == 0 then
    workspaces[curr_id] = nil
  end

  -- create target workspace if it doesn't exist
  if not workspaces[target_ws_idx] then
    workspaces[target_ws_idx] = new_workspace(target_ws_idx)
  end

  -- add tab after the last active tab in the target workspace
  local target_ws = workspaces[target_ws_idx]
  local insert_pos = #target_ws.tabs + 1
  local last_active_tab = target_ws.last_active_tab
  if last_active_tab and vim.api.nvim_tabpage_is_valid(last_active_tab) then
    for i = 1, #target_ws.tabs do
      if target_ws.tabs[i] == last_active_tab then
        insert_pos = i + 1
        break
      end
    end
  end
  table.insert(target_ws.tabs, insert_pos, curr_tab)
  update_workspace_name(target_ws, curr_tab)

  -- remember the source workspace so `<C-`>` can return to it, but only if it
  -- still exists (don't leave a dangling reference to an emptied workspace)
  if workspaces[curr_id] then
    M.state.previous_workspace = workspace_to_save
  elseif M.state.previous_workspace == workspace_to_save then
    M.state.previous_workspace = nil
  end

  M.state.active_workspace = target_ws

  M.recompute_tabline_workspaces()
  M.update_window_title()
end

function M.move_tab_left()
  local curr_tab = vim.api.nvim_get_current_tabpage()
  local tabs = M.state.active_workspace.tabs

  if #tabs <= 1 then
    return
  end

  for i = 1, #tabs do
    if tabs[i] == curr_tab then
      if i == 1 then
        return
      end
      tabs[i], tabs[i - 1] = tabs[i - 1], tabs[i]
      break
    end
  end
  M.recompute_tabline_workspaces()
end

function M.move_tab_right()
  local curr_tab = vim.api.nvim_get_current_tabpage()
  local tabs = M.state.active_workspace.tabs

  if #tabs <= 1 then
    return
  end

  for i = 1, #tabs do
    if tabs[i] == curr_tab then
      if i == #tabs then
        return
      end
      tabs[i], tabs[i + 1] = tabs[i + 1], tabs[i]
      break
    end
  end
  M.recompute_tabline_workspaces()
end

return M
