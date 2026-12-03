--- Track recent output changes in running terminal buffers.

local M = {
  attached = {},
  generations = {},
  pending = {},
  timer_tokens = {},
  timers = {},
}

local TIMEOUT_MS = 1000

local function stop_timer(bufnr)
  local timer = M.timers[bufnr]
  if timer then
    M.timers[bufnr] = nil
    timer:stop()
    timer:close()
  end
end

local function refresh(bufnr, on_change)
  if not vim.api.nvim_buf_is_valid(bufnr) or not vim.b[bufnr].tabnv_osc133_start_tab then
    return
  end

  local was_active = vim.b[bufnr].tabnv_output_active
  vim.b[bufnr].tabnv_output_active = true

  local timer = M.timers[bufnr]
  if not timer then
    timer = vim.uv.new_timer()
    M.timers[bufnr] = timer
  else
    timer:stop()
  end

  local token = (M.timer_tokens[bufnr] or 0) + 1
  M.timer_tokens[bufnr] = token
  timer:start(TIMEOUT_MS, 0, function()
    vim.schedule(function()
      if M.timers[bufnr] ~= timer or M.timer_tokens[bufnr] ~= token then
        return
      end

      M.timers[bufnr] = nil
      timer:stop()
      timer:close()
      if vim.api.nvim_buf_is_valid(bufnr) and vim.b[bufnr].tabnv_output_active then
        vim.b[bufnr].tabnv_output_active = nil
        on_change()
      end
    end)
  end)

  if not was_active then
    on_change()
  end
end

--- Attach output tracking to a terminal buffer.
---@param bufnr number Terminal buffer to observe
---@param on_change function Refresh callback for tabline indicators
function M.attach(bufnr, on_change)
  if not vim.api.nvim_buf_is_valid(bufnr) or M.attached[bufnr] then
    return
  end

  M.attached[bufnr] = true
  vim.api.nvim_buf_attach(bufnr, false, {
    on_lines = function(_, changed_buf)
      local generation = M.generations[changed_buf] or 0
      if M.pending[changed_buf] == generation then
        return
      end

      M.pending[changed_buf] = generation
      vim.schedule(function()
        if M.pending[changed_buf] == generation then
          M.pending[changed_buf] = nil
        end
        if (M.generations[changed_buf] or 0) == generation then
          refresh(changed_buf, on_change)
        end
      end)
    end,
    on_detach = function(_, detached_buf)
      vim.schedule(function()
        M.attached[detached_buf] = nil
        M.clear(detached_buf)
      end)
    end,
  })
end

--- Clear output activity and invalidate any pending updates for a buffer.
---@param bufnr number Terminal buffer to clear
function M.clear(bufnr)
  M.generations[bufnr] = (M.generations[bufnr] or 0) + 1
  M.timer_tokens[bufnr] = (M.timer_tokens[bufnr] or 0) + 1
  M.pending[bufnr] = nil
  stop_timer(bufnr)
  if vim.api.nvim_buf_is_valid(bufnr) then
    vim.b[bufnr].tabnv_output_active = nil
  end
end

return M
