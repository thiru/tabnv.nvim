--- Plugin configuration with defaults.

local M = {}

---@class tabnv.TerminalOptions Each true flag applies its terminal tweak; false leaves that option unchanged.
---@field hide_cursorline boolean? Disable the cursorline in terminal windows.
---@field reset_scrolloff boolean? Set scrolloff to zero in terminal windows.
---@field hide_number boolean? Disable line numbers in terminal windows.
---@field hide_relativenumber boolean? Disable relative line numbers in terminal windows.
---@field hide_signcolumn boolean? Hide the sign column in terminal windows.

---@class tabnv.DirectoryPickerScope
---@field label string Human-readable search root label.
---@field path string Absolute directory being searched.
---@field max_depth integer? Maximum search depth for this root.
---@field prioritize_git boolean? Whether Git repositories should appear first.

---@class tabnv.DirectoryPickerConfig
---@field command fun(scope: tabnv.DirectoryPickerScope): string[] Command argv that prints absolute directory paths separated by NUL bytes.

---@class tabnv.Config
---@field directory_picker tabnv.DirectoryPickerConfig? Directory picker command configuration.
---@field leader string? Most keybinds will be prefixed with this key sequence.
---@field default_keymaps_enabled boolean? Whether to define the plugin's default keybinds.
---@field lualine_enabled boolean? Whether to enable the default Lualine tabline and statusline. Requires Lualine to be installed separately.
---@field lualine_config table? Overrides for the default Lualine setup.
---@field terminal_options tabnv.TerminalOptions? Window-local terminal option tweaks, applied when terminal buffers open.
---@field os_notifications boolean? Enable OS notifications when Neovim is not focused.
---@field ssh.auto_reconnect boolean? Automatically prompt to reconnect disconnected sessions
---@field ssh.auto_rename_tab boolean? Automatically rename the current tab to the SSH connection name
---@field ssh.password_detection table? Attempt to detect SSH authentication requests. Passwords will be cached and reused for future connections.
---@field ssh.password_detection.enabled boolean? Enable SSH authentication request detection.
---@field ssh.password_detection.patterns string[]? Lua patterns used to detect an SSH authentication request
M.config = {
  directory_picker = {
    command = function(scope)
      local command = { 'fd', '--follow', '--type', 'directory', '--hidden', '--print0' }
      if scope.max_depth then
        vim.list_extend(command, { '--max-depth', tostring(scope.max_depth) })
      end
      vim.list_extend(command, { '.', scope.path })
      return command
    end,
  },
  leader = '<leader><leader>',
  default_keymaps_enabled = true,
  lualine_enabled = true,
  lualine_config = {},
  terminal_options = {
    hide_cursorline = true,
    reset_scrolloff = true,
    hide_number = true,
    hide_relativenumber = true,
    hide_signcolumn = true,
  },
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
