--- Change the current tab's directory using a configured command and Neovim's built-in UI.

local M = {}

function M.setup(config)
  M.config = config
end

local function choose_directory(scope, on_choice)
  local ok, result = pcall(function()
    local command = M.config.directory_picker.command(scope)
    return vim.system(command, { text = true }):wait()
  end)
  if not ok then
    vim.notify(
      'tabnv: failed to run the directory command: ' .. tostring(result),
      vim.log.levels.ERROR
    )
    return
  end

  local root = vim.fs.normalize(scope.path)
  local directories, seen = { root }, { [root] = true }
  for raw_path in (result.stdout or ''):gmatch('([^%z]+)') do
    local path = vim.fs.normalize(raw_path)
    if not seen[path] then
      directories[#directories + 1] = path
      seen[path] = true
    end
  end

  if scope.prioritize_git then
    local repositories, others = {}, {}
    for _, path in ipairs(directories) do
      local list = vim.uv.fs_stat(vim.fs.joinpath(path, '.git')) and repositories or others
      table.insert(list, path)
    end
    directories = vim.list_extend(repositories, others)
  end

  vim.ui.select(directories, {
    prompt = 'Change directory',
    format_item = function(path)
      return vim.fn.fnamemodify(path, ':~')
    end,
  }, function(path)
    if path then
      vim.cmd('tcd ' .. vim.fn.fnameescape(path))
      if on_choice then on_choice(path) end
    end
  end)
end

--- Choose a search root, then change the current tab's working directory.
---@param scope 'cwd'|tabnv.DirectoryPickerScope? Search scope. Use `'cwd'` to skip root selection, or pass a scope table directly.
---@param on_choice fun(path: string)? Called after a directory is selected.
function M.open(scope, on_choice)
  local home = vim.fs.normalize(vim.uv.os_homedir() or vim.fn.expand('~'))
  local cwd = vim.fs.normalize(vim.fn.getcwd())
  local root = vim.fs.normalize(vim.fn.fnamemodify('/', ':p'))
  local cwd_scope = {
    label = 'CWD (' .. vim.fn.fnamemodify(cwd, ':~') .. ')',
    path = cwd,
  }
  local scopes = {
    { label = 'Home (~)', path = home, max_depth = 4, prioritize_git = true },
  }
  if cwd ~= home and cwd ~= root then
    scopes[#scopes + 1] = cwd_scope
  end
  if root ~= home then
    scopes[#scopes + 1] = {
      label = 'Root (' .. vim.fn.fnamemodify(root, ':~') .. ')',
      path = root,
      max_depth = 4,
      prioritize_git = true,
    }
  end

  if scope == 'cwd' then
    choose_directory(cwd_scope, on_choice)
    return
  end
  if scope ~= nil then
    if type(scope) ~= 'table' or type(scope.path) ~= 'string' then
      vim.notify('tabnv: scope must be "cwd" or a directory-picker scope table', vim.log.levels.ERROR)
      return
    end
    choose_directory(scope, on_choice)
    return
  end

  vim.ui.select(scopes, {
    prompt = 'Search directories under',
    format_item = function(scope)
      return scope.label
    end,
  }, function(scope)
    if scope then
      choose_directory(scope, on_choice)
    end
  end)
end

return M
