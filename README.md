# tabnv

<br/>
<p align="center">
  <img src="assets/logo.svg" alt="tabnv logo">
</p>

<p align="center"><strong>A pure, Neovim-only approach to terminal and project multiplexing.</strong></p>

## Rationale

I started developing this plugin in early 2024 as I couldn't find a tool that met all of the following criteria.
This seems to be the case even today:

- Leverage the full power of Neovim _everywhere_ (even in terminals)
- Project-level grouping (workspaces)
- Full support for Linux, macOS and Windows

## Features

- Workspaces, which are simply a collection of tabs
- A tab containing a terminal is just a Neovim buffer
- Track terminal directories, running commands, and agent activity
- Seemlessly change working dir of tab/workspace
- OS notifications on process completion and agent activity
- Connect to SSH hosts from a picker, with optional reconnect and password caching
- Works equally well on Linux, macOS, and Windows (thanks to Neovide)

[Check out the walkthrough on YouTube](https://www.youtube.com/watch?v=hSMRw439oWs)

<div align="center">
  <img src="assets/screenshot.png" alt="tabnv screenshot">
</div>

- **Workspaces** (top-left)
  - four active workspaces: 1, 2, 3 and 10
  - #3 is the currnet one
    - it's named *tabnv.nvim* which is the name of the CWD
  - #2 has a ✦ symbol signifying agent activity
  - #10 has a ◉ symbol signifying a running process
- **Tabs** (top-right)
  - two tabs open in the current workspace
  - the first tab contains README.md as the active buffer
  - the second tab contains a terminal and is the current tab
- **CWD** (bottom-left)
  - the CWD (current working directory) is tracked as you change directory in your terminal
  - this way you don't need to include the CWD in your shell prompt
- **Git branch** (bottom-right)
  - kept in sync as you change your branch
  - again, no need to include this in your shell prompt

## Prerequisites

### Required

- Neovim 0.12+

### Recommended

- [Neovide](https://neovide.dev/)
  - GUI client that works equally well on Linux, macOS and Windows
  - no need for a terminal app (e.g. Kitty) as we're leveraging Neovim's builtin terminal emulator
- [lualine.nvim](https://github.com/nvim-lualine/lualine.nvim)
  - used to provide the pre-configured tabline and statusline
- [scope.nvim](https://github.com/tiagovla/scope.nvim)
  - scopes buffers to the tabs where they were created
  - without it, the buffer lists would include buffers across all tabs
- [mini.pick](https://nvim-mini.org/mini.nvim/readmes/mini-pick.html)
  - changing directories is a core aspect of tabnv's workflow
  - mini.pick provides a featureful interface facilitating this (via `vim.ui.select`)
- [fd](https://github.com/sharkdp/fd)
  - native, fast cross-platform file/directory finder
  - used by the directory picker

## Installation

### vim.pack

```lua
-- Highly recommended (scopes buffers to their tabs)
vim.pack.add({ 'https://github.com/tiagovla/scope.nvim' })

-- Not needed if you don't want to use the pre-configured tabline and statusline
vim.pack.add({ 'https://github.com/nvim-lualine/lualine.nvim' })

vim.pack.add({ 'https://github.com/thiru/tabnv.nvim' })
require('tabnv').setup()
```

### lazy.nvim

```lua
{
  'thiru/tabnv.nvim',
  dependencies = {
    -- Highly recommended (scopes buffers to their tabs)
    'tiagovla/scope.nvim',
    -- Not needed if you don't want to use the pre-configured tabline and statusline
    'nvim-lualine/lualine.nvim',
  },
  ---@type tabnv.Config
  opts = {},
}
```

## Usage

Start Neovim normally, then use:

- `<C-CR>` to open a terminal in a new tab.
- `<C-t>` to open a regular buffer in a new tab.
- `<C-1>`…`<C-0>` to go to workspace 1-10

To start Neovim with an immediate terminal, run:

```sh
nvim +TabnvStart
```

To run a command automatically when the terminal starts:

```sh
nvim +TabnvStart --cmd 'lua vim.g.tabnv_auto_start_cmd = "htop"'
```

As mentioned earlier, I like to use Neovide as the client rather than a terminal app. Here's an example of starting Neovide with an immediate terminal:

```sh
neovide -- +TabnvStart
```

The configured keymap prefix is `leader`, which defaults to `<leader><leader>` (your Neovim leader key pressed twice). In the tables below, `<leader>` is shorthand for that configured prefix, so `<leader>t` means `<leader><leader>t` by default.

### Default keymaps

#### Terminal mode

| Keymap | Action |
| --- | --- |
| `<C-Space>` | Leave terminal mode |
| `<C-v>` | Paste from the system clipboard |
| `<C-S-v>` | Paste from the default register |
| `<C-j>` | Down |
| `<C-k>` | Up |

#### Tabs

| Keymap | Action |
| --- | --- |
| `<C-t>` | Open a regular buffer in a new tab |
| `<C-CR>` | Open a terminal in a new tab |
| `<leader>v` | Open a terminal in a vertical split |
| `<leader>h` | Open a terminal in a horizontal split |
| `<leader>f` | Open a centered floating terminal |
| `<leader>r` | Rename the current tab |
| `<leader>p` | Set a window-title prefix |
| `<leader>s` | Open the SSH picker |
| `<leader>q` | Close the current tab, or quit if it is the last |
| `<leader>Q` | Forceful exit (ignore unsaved changes) |

#### Workspaces and navigation

| Keymap | Action |
| --- | --- |
| `<C-g>` | Open the directory picker |
| `<C-h>` / `<C-S-tab>` | Go to previous tab in the current workspace |
| `<C-l>` / `<C-tab>` | Go to next tab in the current workspace |
| `<leader>g1`…`<leader>g0` | Go to tab 1–10 in the current workspace |
| `<C-,>` / `<C-.>` | Previous / next workspace |
| ``<C-`>`` | Return to the last active workspace |
| `<C-1>`…`<C-0>` | Go to workspace 1–10 |
| `<leader>R` | Rename the current workspace |
| `<C-S-h>` / `<C-S-l>` | Move the current tab left / right |
| `<C-!>`…`<C-)>` | Move the current tab to workspace 1–10 |

## Configuration

Pass options to `setup()` or your plugin manager. See [`lua/tabnv/config.lua`](lua/tabnv/config.lua) for the defaults.

```lua
{
  -- Prefix used by most default keymaps (also see the keymap tables above)
  leader = '<leader><leader>',

  -- Whether to use the default keymaps
  default_keymaps_enabled = true,

  -- Whether to use the default statusline and tabline (via Lualine)
  -- Install nvim-lualine/lualine.nvim separately to enable this
  lualine_enabled = true,

  -- Overrides for the default Lualine setup
  lualine_config = {},

  -- Window-local tweaks applied when terminal buffers open
  terminal_options = {
    hide_cursorline = true,
    reset_scrolloff = true,
    hide_number = true,
    hide_relativenumber = true,
    hide_signcolumn = true,
  },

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
```

### Custom keymaps

Set `default_keymaps_enabled = false` to disable all built-in mappings. The example below recreates **every default keymap** using the public actions where available. Keep the mappings you want and remove or comment out the rest.

```lua
local config = require('tabnv').setup({
  default_keymaps_enabled = false,
})

local actions = require('tabnv').actions
local leader = config.leader

-- Terminal mode and editor tabs
vim.keymap.set({ 'n', 't' }, '<C-t>', actions.new_buffer_tab, { desc = 'New editor (tab)' })
vim.keymap.set({ 'n', 't' }, '<C-CR>', actions.new_terminal_tab, { desc = 'New terminal (tab)' })
vim.keymap.set('n', leader .. 't', actions.new_terminal_tab, { desc = 'New terminal (tab)' })
vim.keymap.set('n', leader .. 'f', actions.new_floating_terminal, { desc = 'New terminal (float)' })
vim.keymap.set('n', leader .. 'v', actions.new_vertical_split_terminal, { desc = 'New terminal (vertical split)' })
vim.keymap.set('n', leader .. 'h', actions.new_horizontal_split_terminal, { desc = 'New terminal (horizontal split)' })
vim.keymap.set('t', '<C-Space>', '<C-\\><C-n>', { desc = 'Escape terminal mode' })
vim.keymap.set({ 'c', 't' }, '<C-j>', '<Down>', { desc = 'Down arrow' })
vim.keymap.set({ 'c', 't' }, '<C-k>', '<Up>', { desc = 'Up arrow' })
vim.keymap.set('t', '<C-v>', actions.paste_system_clipboard, { desc = 'Paste from system clipboard' })
vim.keymap.set('t', '<C-S-v>', '<C-\\><C-n>pi', { desc = 'Paste from default register' })

-- Tab actions
vim.keymap.set('n', leader .. 'r', actions.rename_tab, { desc = 'Rename tab' })
vim.keymap.set('n', leader .. 's', actions.open_ssh_picker, { desc = 'Launch [S]SH connection picker' })
vim.keymap.set('n', leader .. 'p', actions.set_window_prefix, { desc = 'Set Window [P]refix' })
vim.keymap.set('n', leader .. 'q', actions.close_tab, { desc = 'Close tab (exit if last)' })
vim.keymap.set('n', leader .. 'Q', actions.force_exit, { desc = 'Forceful exit (ignore unsaved changes)' })

-- Tab navigation within the current workspace
vim.keymap.set('n', '<C-g>', actions.change_directory, { desc = 'Change directory' })
vim.keymap.set({ 'n', 't' }, '<C-h>', actions.previous_tab, { desc = 'Go to previous tab' })
vim.keymap.set({ 'n', 't' }, '<C-S-tab>', actions.previous_tab, { desc = 'Go to previous tab' })
vim.keymap.set({ 'n', 't' }, '<C-l>', actions.next_tab, { desc = 'Go to next tab' })
vim.keymap.set({ 'n', 't' }, '<C-tab>', actions.next_tab, { desc = 'Go to next tab' })
for i = 1, 10 do
  local digit = tostring(i % 10)
  vim.keymap.set('n', leader .. 'g' .. digit, function()
    actions.go_to_tab(i)
  end, { desc = 'Go to tab ' .. i })
end

-- Workspace navigation and tab movement
vim.keymap.set({ 'n', 't' }, '<C-,>', actions.previous_workspace, { desc = 'Go to previous workspace' })
vim.keymap.set({ 'n', 't' }, '<C-.>', actions.next_workspace, { desc = 'Go to next workspace' })
vim.keymap.set({ 'n', 't' }, '<C-`>', actions.last_active_workspace, { desc = 'Go to last active workspace' })
vim.keymap.set('n', leader .. 'R', actions.rename_workspace, { desc = 'Rename workspace' })

local move_workspace_keys = { '!', '@', '#', '$', '%', '^', '&', '*', '(', ')' }
for i = 1, 10 do
  local digit = tostring(i % 10)
  vim.keymap.set({ 'n', 't' }, '<C-' .. digit .. '>', function()
    actions.go_to_workspace(i)
  end, { desc = 'Go to workspace ' .. i })
  vim.keymap.set({ 'n', 't' }, '<C-' .. move_workspace_keys[i] .. '>', function()
    actions.move_tab_to_workspace(i)
  end, { desc = 'Move tab to workspace ' .. i })
end

vim.keymap.set({ 'n', 't' }, '<C-S-h>', actions.move_tab_left, { desc = 'Move tab left' })
vim.keymap.set({ 'n', 't' }, '<C-S-l>', actions.move_tab_right, { desc = 'Move tab right' })
```

## Workspaces

Workspaces group related tabs, (similar to sessions in tmux but _without persistence_). Each workspace has its own tabs, and `<C-h>` / `<C-l>` navigation stays within the active workspace.

- Workspaces are created when you switch to an unused index with `<C-1>`…`<C-0>`
- Names default to the current working directory's name and update when it changes. Rename a workspace with `<leader>R`

## Directory picker

`<C-g>` opens Neovim's `vim.ui.select` interface to choose a search root (home, current directory, or filesystem root), then a directory. The chosen directory becomes the current tab's working directory. Home and root searches put Git repositories first.

The public `actions.change_directory(scope, on_choice)` action accepts an optional scope and callback. Use `'cwd'` as the scope to skip the root prompt and search directly under the current tab's working directory, or pass a scope table to search it directly. The callback receives the selected absolute path after the tab's working directory changes.

The default command is [fd](https://github.com/sharkdp/fd). To use another CLI, override `directory_picker.command` with a function that receives a scope (`path`, optional `max_depth`, `prioritize_git`, and `label`) and returns an argv list. The command must print absolute directory paths separated by NUL bytes; no shell is used. For example, with GNU `find`:

```lua
require('tabnv').setup({
  directory_picker = {
    command = function(scope)
      local cmd = { 'find', scope.path }
      if scope.max_depth then
        vim.list_extend(cmd, { '-maxdepth', tostring(scope.max_depth) })
      end
      vim.list_extend(cmd, { '-type', 'd', '-print0' })
      return cmd
    end,
  },
})
```

Its presentation and filtering depend on your configured `vim.ui.select` provider.

## Tabline and Statusline

The default Lualine setup displays workspaces and tabs in the tabline, while the CWD and Git branch are displayed in the statusline. Set `lualine_enabled = false` to disable it and configure your own statusline/tabline.

Use `lualine_config` to customize the default Lualine setup. For example, to keep tabnv's tabline but remove its statusline components:

```lua
require('tabnv').setup({
  lualine_config = {
    sections = {
      lualine_a = {},
      lualine_b = {},
      lualine_c = {},
      lualine_x = {},
      lualine_y = {},
      lualine_z = {},
    },
  },
})
```

Use these functions to add workspace and tab labels to a custom statusline or tabline:

- `require('tabnv.workspace').tabline_workspaces()` returns formatted workspace labels.
- `require('tabnv.workspace').tabline_tabs()` returns formatted tabs for the active workspace.

## Terminal integration

- **Window title:** combines the optional prefix (`<leader>p`), active workspace name, and current tab name.
- **Directory tracking:** OSC 7 updates the terminal tab's name and tab-local working directory (`tcd`).
- **Command status:** shell integration that emits OSC 133 enables a running-command icon and completion notifications.
- **Agent progress:** apps that emit OSC 9;4 progress sequences show an activity icon and trigger a
  notification when activity ends.
- **Desktop notifications:** enabled by default when Neovim loses focus.
- **Tab state:** terminal mode and cursor position are restored when returning to a terminal window.

## SSH picker

The picker reads `~/.ssh/config` and `~/.ssh/known_hosts`. Open it with `<leader>s` or `require('tabnv').actions.open_ssh_picker()`. After choosing a host, choose where to open the connection: the current buffer, a new tab, or a horizontal or vertical split.

### Reconnect and password handling

SSH reconnect and password detection are enabled by default and can be configured under `ssh`.

- With `ssh.auto_reconnect`, the SSH session runs in a loop and prompts you to press Enter to reconnect after it ends.
- With `ssh.password_detection.enabled`, tabnv detects SSH password prompts and caches the entered password for reuse. The default Lua patterns are configurable.
- `:TabnvSshPwdReinject {bufnr}` re-arms detection for an SSH terminal buffer (find its number with `:ls`). This resets the scanned-output limit so the next password prompt can be detected again. The reconnect loop does this automatically before reconnecting through `nvim --server` RPC.

Password detection only tracks SSH terminal buffers when enabled.
