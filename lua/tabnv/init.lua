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
