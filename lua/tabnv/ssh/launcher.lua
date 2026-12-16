--- Launches SSH connections in a Neovim terminal emulator.

local M = {}

local picker = require('tabnv.ssh.picker')
local u = require('tabnv.utils')
local ws = require('tabnv.workspace')

--- On SSH authentication requests, at most this many lines will be inspected. This is an optimisation attempt in order to reduce unnecessary processing after a login has succeeded.
---@type number
local max_lines_detect = 50

---@class tabnv.ssh.launcher.BufferCache
---@field host string SSH hostname, alias or IP address
---@field reinject boolean Whether we should reinject a password
---@field stdout_line_count number The number of lines read from stdout so far

---@class tabnv.ssh.launcher.State
---@field buffers {[string]: tabnv.ssh.launcher.BufferCache} Buffer details by bufnr
---@field pwds {[string]: string} Cached passwords by SSH hostname
M.state = {
  buffers = {},
  pwds = {},
}

--- Setup the launcher.
---@param config tabnv.Config
M.setup = function(config)
  M.config = config.ssh
  M.create_user_commands()
  picker.setup(config.ssh, M.open_ssh_terminal)
end

--- Create user command to facilitate SSH password injection.
M.create_user_commands = function()
  vim.api.nvim_create_user_command('TabnvSshPwdReinject', function(opts)
    M.ssh_pwd_reinject(opts.args)
  end, { bang = true, nargs = 1, desc = 'Request SSH password injection from cache' })
end

--- Re-arm password detection for the specified buffer: forces the detection loop to run
--- again (bypassing the scanned-output limit) so the next SSH password prompt is detected
--- and the cached password is offered. Untracked buffers are silently ignored.
---@param bufnr string The buffer number of a tracked SSH terminal, as a string
M.ssh_pwd_reinject = function(bufnr)
  if bufnr then
    vim.schedule(function()
      local buffer_cache = M.state.buffers[tonumber(bufnr)]
      if buffer_cache == nil then
        return
      end
      buffer_cache.reinject = true
      buffer_cache.stdout_line_count = 0
    end)
  end
end

--- Get argv for starting an SSH connection, optionally wrapped in a POSIX reconnect loop.
---@param host string The hostname or SSH config alias
---@param bufnr number The respective buffer number
---@return string[] argv Command and arguments for `jobstart`
M.get_ssh_cmd = function(host, bufnr)
  if not M.config.auto_reconnect then
    return { 'ssh', host }
  end

  -- Pass user/config-derived values as positional arguments instead of embedding
  -- them in shell source. This keeps aliases and server names from being parsed
  -- as shell syntax.
  local script = [[
while :; do
  ssh "$1" || :
  printf '%s' "Press ENTER to reconnect to $1 (CTRL-C to cancel) "
  IFS= read -r dummy </dev/tty || exit
  if [ "$4" = "1" ]; then
    nvim --server "$2" --remote-expr "execute('TabnvSshPwdReinject $3')" || :
  fi
done
]]

  return {
    'sh',
    '-c',
    script,
    'tabnv-ssh',
    host,
    vim.v.servername,
    tostring(bufnr),
    M.config.password_detection.enabled and '1' or '0',
  }
end

local function prompt_for_password(bufnr, buffer_cache, chan_id)
  if buffer_cache.password_prompt_pending then
    return
  end
  buffer_cache.password_prompt_pending = true

  -- Job callbacks can run in a fast-event context. Schedule UI and channel
  -- operations so inputsecret and chansend run from Neovim's main loop.
  vim.schedule(function()
    if M.state.buffers[bufnr] ~= buffer_cache or not vim.api.nvim_buf_is_valid(bufnr) then
      buffer_cache.password_prompt_pending = nil
      return
    end

    local prompt = 'Enter password for ' .. buffer_cache.host .. ': '
    local ok, password = pcall(
      vim.fn.inputsecret,
      prompt,
      M.state.pwds[buffer_cache.host] or ''
    )
    buffer_cache.password_prompt_pending = nil
    if not ok or type(password) ~= 'string' or password == '' then
      return
    end

    M.state.pwds[buffer_cache.host] = password
    pcall(vim.api.nvim_chan_send, chan_id, password .. '\n')
  end)
end

--- Create a stdout callback for a specific terminal buffer.
--- Reads each line of stdout to detect and schedule SSH password prompts.
---@param bufnr number The buffer number to track
---@return fun(chan_id: number, data: string[], name: string)
M.create_stdout_callback = function(bufnr)
  return function(chan_id, data, _)
    local buffer_cache = M.state.buffers[bufnr]
    if buffer_cache == nil then
      return
    end

    local max_stdout_lines_read = buffer_cache.stdout_line_count >= max_lines_detect
    if buffer_cache.reinject or not max_stdout_lines_read then
      for _, line in ipairs(data) do
        line = vim.trim(line)
        buffer_cache.stdout_line_count = buffer_cache.stdout_line_count + 1
        if not buffer_cache.password_prompt_pending then
          for _, pattern in ipairs(M.config.password_detection.patterns) do
            if line:find(pattern) then
              prompt_for_password(bufnr, buffer_cache, chan_id)
              break
            end
          end
        end
      end
    end
  end
end

--- Launch a new SSH terminal.
---@param target string Specifies the target of the terminal session. This is one of: 'this' (the current window), 'tab' (a new tab), or a vim target command like `split`, `vsplit`, etc.
M.open_ssh_terminal = function(target)
  local host = picker.get_user_sel_host()

  -- Prompt to replace current buffer with terminal
  if target == 'this' then
    local choice =
      vim.fn.confirm('Discard current buffer and connect to ' .. host .. '?', '&Yes\n&No')
    if choice ~= 1 then
      return
    else
      vim.api.nvim_set_option_value('modified', false, { buf = vim.api.nvim_get_current_buf() })
      vim.cmd.enew()
    end
  -- Start terminal in a new tab
  elseif target == 'tab' then
    vim.cmd.tabnew()
    u.set_terminal_tab_var()
    ws.recompute_tabline_tabs()
    vim.cmd('redrawtabline')
  -- Start terminal in a split
  else
    vim.cmd(target)
    vim.cmd.enew()
  end

  local bufnr = vim.api.nvim_get_current_buf()
  local cmd = M.get_ssh_cmd(host, bufnr)

  vim.notify('Connecting to ' .. host, vim.log.levels.INFO)

  -- Start a Neovim terminal
  local job_opts = { term = true }

  if M.config.password_detection.enabled then
    M.state.buffers[bufnr] = {
      host = host,
      reinject = false,
      -- Count stdout lines processed so we don't keep trying to detect an SSH password prompt for too long
      stdout_line_count = 0,
    }

    job_opts.on_stdout = M.create_stdout_callback(bufnr)
  end

  vim.fn.jobstart(cmd, job_opts)

  if M.config.auto_rename_tab then
    u.set_tab_name(host)
    ws.recompute_tabline_tabs()
    ws.update_window_title()
  end

  vim.schedule(function()
    vim.cmd.startinsert()
  end)
end

return M
