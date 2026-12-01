--- Domain-agnostic helper functions.

local M = {}

function M.create_centred_float_win()
  local width = vim.o.columns * 0.8
  local height = vim.o.lines * 0.8
  local row = (vim.o.lines - height) / 2
  local col = (vim.o.columns - width) / 2

  local buf = vim.api.nvim_create_buf(false, true)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = math.floor(width),
    height = math.floor(height),
    row = math.floor(row),
    col = math.floor(col),
    style = 'minimal',
  })
  return win, buf
end

--- Create a terminal in a centred floating window.
function M.new_float_term()
  M.create_centred_float_win()
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

return M
