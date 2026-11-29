-- The nvim-treesitter grammars compiled into hdiff, and where each one's sources live
-- under `vendor/`; read by `fetch.lua` and `generate.lua` from the repository root.
-- Rules: docs/spec/architecture.md#technology-direction.

local NVIM_TREESITTER = 'vendor/nvim-treesitter'

local NAMES = {
  'asm',
  'bash',
  'c',
  'c_sharp',
  'cmake',
  'cpp',
  'css',
  'cuda',
  'elixir',
  'erlang',
  'fsharp',
  'gleam',
  'go',
  'haskell',
  'hcl',
  'html',
  'java',
  'javascript',
  'json',
  'kotlin',
  'lua',
  'markdown',
  'objc',
  'ocaml',
  'php',
  'powershell',
  'proto',
  'python',
  'r',
  'ruby',
  'rust',
  'scala',
  'sql',
  'svelte',
  'toml',
  'xml',
  'yaml',
  'zig',
  'zsh',
}

-- Each starter grammar nvim-treesitter carries with a committed parser: its name, its
-- install info and its `vendor/` directory. `note` receives a line for every grammar
-- left to the scanner.
local function sources(note)
  local parsers = dofile(NVIM_TREESITTER .. '/lua/nvim-treesitter/parsers.lua')
  local found = {}
  for _, name in ipairs(NAMES) do
    local parser = parsers[name]
    if not parser then
      note(('grammar %s: not in nvim-treesitter'):format(name))
    elseif parser.install_info.generate then
      note(('grammar %s: commits no generated parser; scanner only'):format(name))
    else
      local install = parser.install_info
      table.insert(found, {
        name = name,
        install = install,
        directory = 'vendor/' .. install.url:match('([^/]+)$'),
      })
    end
  end
  return found
end

return { NVIM_TREESITTER = NVIM_TREESITTER, sources = sources }
