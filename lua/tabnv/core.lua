--- Contains the core functionality of this plugin.

local M = {
  state = { nvim_focused = true },
}

local output_activity = require('tabnv.output_activity')
local h = require('tabnv.helpers')
local u = require('tabnv.utils')
local ws = require('tabnv.workspace')
local notifications = require('tabnv.notifications')

local terminal_win_opts = {
  hide_cursorline = { option = 'cursorline', value = false },
  reset_scrolloff = { option = 'scrolloff', value = 0 },
  hide_number = { option = 'number', value = false },
  hide_relativenumber = { option = 'relativenumber', value = false },
  hide_signcolumn = { option = 'signcolumn', value = 'no' },
}

local function save_normal_window_options(win)
  local options = {}
  for key, setting in pairs(terminal_win_opts) do
    if (M.config.terminal_options or {})[key] then
      options[setting.option] = vim.wo[win][setting.option]
    end
  end
  M.state.normal_win_opts = options
end

local function restore_normal_window_options(win)
  for option, value in pairs(M.state.normal_win_opts or {}) do
    vim.wo[win][option] = value
  end
end

local function terminal_tabs(bufnr)
  local tabs, seen = {}, {}
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(win) == bufnr then
      local tab = vim.api.nvim_win_get_tabpage(win)
      if not seen[tab] then
        seen[tab] = true
        table.insert(tabs, tab)
      end
    end
  end

  -- A terminal may be hidden after reporting its cwd. Keep its last owning tab
  -- so the directory can still be applied to that tab.
  if #tabs == 0 then
    local tab = vim.b[bufnr].tabnv_tabpage
    if type(tab) == 'number' and vim.api.nvim_tabpage_is_valid(tab) then
      table.insert(tabs, tab)
    end
  end

  return tabs
end

local function terminal_tab_for_buffer(bufnr)
  local owner = vim.b[bufnr].tabnv_tabpage
  if type(owner) == 'number' and vim.api.nvim_tabpage_is_valid(owner) then
    return owner
  end

  local tabs = terminal_tabs(bufnr)
  local current = vim.api.nvim_get_current_tabpage()
  for _, tab in ipairs(tabs) do
    if tab == current then
      return tab
    end
  end
  return tabs[1]
end

local function apply_terminal_dir(tab, dir)
  if not vim.api.nvim_tabpage_is_valid(tab) then
    return
  end

  vim.api.nvim_tabpage_set_var(tab, 'tab_dir', vim.fn.fnamemodify(dir, ':t'))
  local wins = vim.api.nvim_tabpage_list_wins(tab)
  if #wins > 0 then
    pcall(vim.api.nvim_win_call, wins[1], function()
      vim.cmd('tcd ' .. vim.fn.fnameescape(dir))
    end)
  end
end

local function parse_osc7_dir(sequence)
  local uri = sequence:match('^\027%]7;(.*)')
  if not uri then
    return nil
  end

  uri = uri:gsub('\007$', ''):gsub('\027\\$', '')
  local path = uri:match('^file://[^/]*(/.*)$')
  if not path then
    return nil
  end

  local ok, dir = pcall(vim.uri.to_fname, 'file://' .. path)
  if not ok or type(dir) ~= 'string' or vim.fn.isdirectory(dir) ~= 1 then
    return nil
  end
  return dir
end

local function notify_os(msg)
  if M.config.os_notifications and not M.state.nvim_focused then
    notifications.send('Tabnv - Neovim', msg)
  end
end

--- Setup core aspects of the plugin.
---@param config tabnv.Config
function M.setup(config)
  M.config = config
  save_normal_window_options(vim.api.nvim_get_current_win())
  M.set_keybinds()
  M.create_usercmds()
  M.create_autocmds()
  ws.setup(config)
end

--- Refresh process indicators in the tabline.
function M.update_process_indicator()
  ws.recompute_tabline_workspaces()
  vim.cmd('redrawtabline')
end

--- Create user commands.
function M.create_usercmds()
  vim.api.nvim_create_user_command('TabnvStart', M.start_terminal, {
    desc = 'Start a terminal in the current window',
  })
end

--- Create various auto-commands to provide a more seamless experience
function M.create_autocmds()
  vim.api.nvim_create_autocmd({ 'FocusGained', 'FocusLost' }, {
    callback = function(ev)
      M.state.nvim_focused = ev.event == 'FocusGained'
    end,
    group = vim.api.nvim_create_augroup('tabnv_focus', { clear = true }),
  })

  -- NOTE: use these two autocmds to save and restore terminal tab mode & coord
  vim.api.nvim_create_autocmd('WinLeave', {
    callback = function()
      if u.is_terminal_buf() then
        u.save_tab_mode_and_coord()
      end
    end,
    group = vim.api.nvim_create_augroup('tabnv_winleave', { clear = true }),
  })
  vim.api.nvim_create_autocmd('WinEnter', {
    callback = function()
      if u.is_terminal_buf() then
        u.restore_tab_mode_and_coord()
      end
    end,
    group = vim.api.nvim_create_augroup('tabnv_winenter', { clear = true }),
  })

  -- A new tab inherits window-local options from its source window. Restore the
  -- saved regular-window values here, while leaving terminal buffers untouched.
  vim.api.nvim_create_autocmd('TabNewEntered', {
    callback = function()
      if not u.is_terminal_buf() then
        restore_normal_window_options(vim.api.nvim_get_current_win())
      end
    end,
    group = vim.api.nvim_create_augroup('tabnv_restore_normal_win_opts', { clear = true }),
  })

  vim.api.nvim_create_autocmd('BufEnter', {
    callback = function(ev)
      if vim.bo[ev.buf].buftype == 'terminal' then
        local tab = vim.api.nvim_get_current_tabpage()
        vim.b[ev.buf].tabnv_tabpage = tab
        local dir = vim.b[ev.buf].osc7_dir
        if type(dir) == 'string' and vim.fn.isdirectory(dir) == 1 then
          apply_terminal_dir(tab, dir)
        end
      end
      ws.recompute_tabline_tabs()
      ws.update_window_title()
    end,
    group = vim.api.nvim_create_augroup('tabnv_bufenter', { clear = true }),
  })

  vim.api.nvim_create_autocmd({ 'BufWipeout', 'TabClosed' }, {
    callback = function(ev)
      if ev.event == 'BufWipeout' then
        output_activity.clear(ev.buf)
      end
      vim.schedule(M.update_process_indicator)
    end,
    group = vim.api.nvim_create_augroup('tabnv_process_cleanup', { clear = true }),
  })

  vim.api.nvim_create_autocmd('TabEnter', {
    callback = function()
      ws.update_window_title()

      vim.schedule(function()
        M.state.is_term_tab = u.is_terminal_buf()
        if M.config.on_tab_changed then
          M.config.on_tab_changed(M.state.is_term_tab)
        end
      end)
    end,
    group = vim.api.nvim_create_augroup('tabnv_tabenter', { clear = true }),
  })

  -- Avoid 'modifiable is off' message and allow terminal to be editable
  vim.api.nvim_create_autocmd('TermOpen', {
    callback = function(ev)
      vim.b[ev.buf].tabnv_tabpage = vim.api.nvim_get_current_tabpage()
      vim.opt_local.modifiable = true

      local win = vim.api.nvim_get_current_win()
      local terminal_options = M.config.terminal_options or {}
      if vim.api.nvim_win_get_buf(win) == ev.buf then
        for key, setting in pairs(terminal_win_opts) do
          if terminal_options[key] then
            vim.wo[win][setting.option] = setting.value
          end
        end
      end

      output_activity.attach(ev.buf, M.update_process_indicator)
    end,
    group = vim.api.nvim_create_augroup('tabnv_termopen', { clear = true }),
  })

  -- Close tab if empty, or exit Neovim altogether if this is also the last tab
  vim.api.nvim_create_autocmd('TermLeave', {
    callback = function()
      local leaving_tab = vim.api.nvim_get_current_tabpage()
      vim.schedule(function()
        -- NOTE: only auto-close if we're still on the tab that was left. The
        -- scheduled callback may otherwise run after the user has switched to
        -- another (empty) tab, and we'd close the wrong one.
        if vim.api.nvim_get_current_tabpage() ~= leaving_tab then
          return
        end
        if M.state.is_term_tab and u.is_empty_tab(leaving_tab) then
          local tabs = vim.api.nvim_list_tabpages()
          if #tabs == 1 then
            vim.cmd.quit()
          else
            vim.cmd.tabclose()
          end
        end
      end)
    end,
    group = vim.api.nvim_create_augroup('tabnv_termleave', { clear = true }),
  })

  -- NOTE: The DirChangedPre event is used instead of DirChanged in order capture the original
  -- path before vim alters it by resolving symlinks.
  vim.api.nvim_create_autocmd('DirChangedPre', {
    callback = function()
      ws.recompute_tabline_tabs()
      ws.update_window_title()
    end,
    group = vim.api.nvim_create_augroup('tabnv_dirchangedpre', { clear = true }),
  })

  -- Handles OSC escape sequences
  vim.api.nvim_create_autocmd({ 'TermRequest' }, {
    callback = function(ev)
      local seq = ev.data.sequence

      -- OSC 9;4 terminal progress (used by Pi/OpenCode and supported terminals).
      local progress_state = tonumber(seq:match('^\027]9;4;(%d+)'))
      if progress_state and progress_state >= 0 and progress_state <= 4 then
        local was_active = vim.b[ev.buf].tabnv_osc94_active
        if progress_state == 0 then
          vim.b[ev.buf].tabnv_osc94_active = nil
          M.update_process_indicator()
          if was_active then
            M.handle_agent_complete()
          end
        else
          vim.b[ev.buf].tabnv_osc94_active = true
          M.update_process_indicator()
        end
        return
      end

      -- FinalTerm/FTCS (OSC 133) shell integration markers
      local marker = seq:match('^\027]133;(%a)')
      if marker == 'C' then
        -- Command starting: associate activity with the tab containing this
        -- terminal, not whichever tab happens to be selected when OSC is handled.
        output_activity.attach(ev.buf, M.update_process_indicator)
        output_activity.clear(ev.buf)
        local start_tab = terminal_tab_for_buffer(ev.buf)
        vim.b[ev.buf].tabnv_osc133_start_tab = start_tab

        -- The marker may report the command line (percent-encoded) via cmdline_url:
        -- e.g. \e]133;C;cmdline_url=echo%20hi\a — capture it for the completion notification
        vim.b[ev.buf].tabnv_osc133_cmdline = nil
        local encoded = seq:match('cmdline_url=([^;]*)')
        if encoded then
          local cmd = vim.uri.decode(encoded):gsub('%s+$', '')
          if #cmd > 0 then
            vim.b[ev.buf].tabnv_osc133_cmdline = cmd

            -- Store the command name separately so the original tab name is
            -- preserved while the command is running.
            if start_tab then
              u.set_tab_name(cmd, start_tab, true, M.config.tab_name_as_command_max_length)
            end
          end
        end
        M.update_process_indicator()
        return
      elseif marker == 'D' then
        -- Command finished (optionally reporting the exit status)
        local exit_code = seq:match('^\027]133;D;(-?%d+)$')
        local cmd = vim.b[ev.buf].tabnv_osc133_cmdline
        vim.b[ev.buf].tabnv_osc133_cmdline = nil
        M.handle_process_complete(ev.buf, exit_code and tonumber(exit_code), cmd)
        return
      end

      -- OSC 7: URI-encoded terminal working directory.
      local dir = parse_osc7_dir(seq)
      if dir then
        vim.b[ev.buf].osc7_dir = dir
        for _, tab in ipairs(terminal_tabs(ev.buf)) do
          apply_terminal_dir(tab, dir)
        end
        ws.recompute_tabline_workspaces()
        ws.update_window_title()
      end
    end,
    group = vim.api.nvim_create_augroup('tabnv_termrequest', { clear = true }),
  })
end

--- Handle a command having finished in a terminal buffer (via an OSC 133:D sequence).
--- Only notifies if the user is no longer in the tab the command was started from
---@param bufnr number The buffer number the command ran in
---@param exit_code number? The command's exit status, or nil if the shell did not report one
---@param cmd string? The command that was run, if the shell reported it via cmdline_url
function M.handle_process_complete(bufnr, exit_code, cmd)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end

  local start_tab = vim.b[bufnr].tabnv_osc133_start_tab

  -- Clear the temporary command name after the command has finished.
  if start_tab and vim.api.nvim_tabpage_is_valid(start_tab) then
    u.clear_command_name(start_tab)
  end
  vim.b[bufnr].tabnv_osc133_start_tab = nil
  vim.b[bufnr].tabnv_osc94_active = nil
  output_activity.clear(bufnr)
  M.update_process_indicator()

  local start_tab_valid = start_tab and vim.api.nvim_tabpage_is_valid(start_tab)
  local tab_name = start_tab_valid and u.get_tab_name(start_tab) or 'Terminal'
  local safe_cmd = type(cmd) == 'string' and cmd ~= '' and cmd or 'command'
  local level = vim.log.levels.INFO
  local msg
  if exit_code == nil then
    msg = ('[%s] %q finished'):format(tab_name, safe_cmd)
  elseif exit_code == 0 then
    msg = ('[%s] %q finished successfully'):format(tab_name, safe_cmd)
  else
    msg = ('[%s] %q finished (exit code %d)'):format(tab_name, safe_cmd, exit_code)
    level = vim.log.levels.WARN
  end
  notify_os(msg)

  -- Keep the existing Neovim message for a command completed in another tab.
  if not start_tab_valid then
    return
  end

  local start_tab_ok = false
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(start_tab)) do
    if vim.api.nvim_win_get_buf(win) == bufnr then
      start_tab_ok = true
      break
    end
  end
  if start_tab_ok and start_tab ~= vim.api.nvim_get_current_tabpage() then
    vim.notify(msg, level)
  end
end

--- Handle an agent activity having ended (via an OSC 9;4 reset).
function M.handle_agent_complete()
  notify_os('Agent activity completed')
end

--- Create a new tab with a terminal and enter insert mode.
function M.new_tab()
  vim.cmd('tabnew')
  u.set_terminal_tab_var()
  M.state.is_term_tab = true
  vim.cmd.terminal()
  vim.cmd.startinsert()
  ws.recompute_tabline_tabs()
end

--- Show prompt to rename the current tab.
function M.rename_tab_prompt()
  local curr_name = u.get_tab_name()
  local new_name = vim.fn.input('Tab Name: ', curr_name)

  if #new_name > 0 then
    u.set_tab_name(new_name)
    ws.recompute_tabline_tabs()
    ws.update_window_title()
  end
end

--- Show prompt to set a window prefix.
function M.set_window_prefix_prompt()
  local curr_prefix = vim.g.tabnv_window_prefix or ''
  local new_prefix = vim.fn.input('Window Prefix: ', curr_prefix)

  if #new_prefix > 0 then
    vim.g.tabnv_window_prefix = new_prefix
    ws.update_window_title()
  end
end

function M.start_terminal()
  u.set_terminal_tab_var()
  M.state.is_term_tab = true
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

function M.new_buffer_tab()
  vim.cmd('tabnew')
end

function M.new_vertical_split_terminal()
  vim.cmd.vsplit()
  vim.cmd.enew()
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

function M.new_horizontal_split_terminal()
  vim.cmd.split()
  vim.cmd.enew()
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

function M.paste_system_clipboard()
  local terminal_job_id = vim.fn.getbufvar(vim.fn.bufnr(), 'terminal_job_id')
  vim.api.nvim_chan_send(terminal_job_id, vim.fn.getreg('+'))
end

function M.close_tab()
  if #vim.api.nvim_list_tabpages() <= 1 then
    vim.cmd.quitall()
  else
    vim.cmd.tabclose()
  end
end

function M.force_exit()
  vim.cmd('qa!')
end

--- Define key bindings. These are mostly leader-key-based.
function M.set_keybinds()
  if not M.config.default_keymaps_enabled then
    return
  end

  local function map(modes, lhs, rhs, desc)
    local keys = type(lhs) == 'table' and lhs or { lhs }
    for _, key in ipairs(keys) do
      vim.keymap.set(modes, key, rhs, { desc = desc })
    end
  end

  map({ 'n', 't' }, '<C-t>', '<CMD>tabnew<CR>', 'New editor (tab)')
  map({ 'n', 't' }, '<C-cr>', M.new_tab, 'New terminal (tab)')
  map('n', M.config.leader .. 't', M.new_tab, 'New terminal (tab)')
  map('n', M.config.leader .. 'f', h.new_float_term, 'New terminal (float)')
  map('t', '<C-space>', '<C-\\><C-n>', 'Escape terminal mode')
  map({ 'c', 't' }, '<C-j>', '<Down>', 'Down arrow')
  map({ 'c', 't' }, '<C-k>', '<Up>', 'Up arrow')
  map('t', '<C-v>', M.paste_system_clipboard, 'Paste from system clipboard')
  map('t', '<C-S-v>', '<C-\\><C-n>pi', 'Paste from default register')
  map(
    'n',
    M.config.leader .. 'v',
    M.new_vertical_split_terminal,
    'New terminal (vertical split)'
  )
  map(
    'n',
    M.config.leader .. 'h',
    M.new_horizontal_split_terminal,
    'New terminal (horizontal split)'
  )
  map('n', M.config.leader .. 'r', M.rename_tab_prompt, 'Rename tab')
  map('n', M.config.leader .. 's', function()
    require('tabnv.ssh.picker').picker()
  end, 'Launch [S]SH connection picker')
  map('n', M.config.leader .. 'p', M.set_window_prefix_prompt, 'Set Window [P]refix')
  map('n', M.config.leader .. 'q', M.close_tab, 'Close tab (exit if last)')
  map('n', M.config.leader .. 'Q', M.force_exit, 'Forceful exit (ignore unsaved changes)')
end

return M
