--- A plugin to use Neovim as a terminal multiplexor.

local M = {}

local default_config = require('tabnv.config')
local core = require('tabnv.core')
local ssh = require('tabnv.ssh')
local u = require('tabnv.utils')

M.new_tab = core.new_tab

--- Setup and start plugin.
---
---@param config tabnv.Config? Custom user configuration
---
---@return tabnv.Config config The effective configuration in use
function M.setup(config)
  local merged_config = vim.tbl_deep_extend('force', default_config, (config or {}))

  core.setup(merged_config)
  ssh.setup(merged_config)

  if merged_config.lualine_enabled then
    require('tabnv.lualine').setup()
  end

  if vim.g.tabnv_auto_start_cmd ~= nil and #vim.g.tabnv_auto_start_cmd > 0 then
    u.with_timer(100, function()
      vim.schedule(function()
        vim.fn.feedkeys(vim.g.tabnv_auto_start_cmd .. '\r\n')
      end)
    end)
  end

  return merged_config
end

return M
