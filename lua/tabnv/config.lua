--- Plugin configuration with defaults.

local M = {}

---@class tabnv.Config
---@field leader string? Most keybinds will be prefixed with this key sequence.
---@field default_keymaps_enabled boolean? Whether to define the plugin's default keybinds.
---@field lualine_enabled boolean? Whether to enable the default Lualine tabline and statusline.
---@field neovide_term_opacity number? Optional opacity to use for terminal tabs if running within Neovide.
---@field neovide_non_term_opacity number? Optional opacity to use for non-terminal tabs if running within Neovide.
---@field on_tab_changed function? If specified, this function will be called when the tab changes. It takes one parameter which indicates whether the current tab is a terminal mode tab.
---@field tab_name_as_command_max_length number? Maximum length of a running command used as a tab name.
---@field os_notifications boolean? Enable OS notifications when Neovim is not focused.
---@field ssh.auto_reconnect boolean? Automatically prompt to reconnect disconnected sessions
---@field ssh.auto_rename_tab boolean? Automatically rename the current tab to the SSH connection name
---@field ssh.password_detection table? Attempt to detect SSH authentication requests. Passwords will be cached and reused for future connections.
---@field ssh.password_detection.enabled boolean? Enable SSH authentication request detection.
---@field ssh.password_detection.patterns string[]? Lua patterns used to detect an SSH authentication request
M.config = {
  leader = '<leader><leader>',
  default_keymaps_enabled = true,
  lualine_enabled = true,
  neovide_term_opacity = nil,
  neovide_non_term_opacity = nil,
  on_tab_changed = nil,
  tab_name_as_command_max_length = 30,
  os_notifications = true,
  ssh = {
    auto_reconnect = true,
    auto_rename_tab = true,
    password_detection = {
      enabled = true,
      patterns = {
        'password:$',
        '^Enter passphrase for key.*:$',
      },
    },
  },
}

return M.config
