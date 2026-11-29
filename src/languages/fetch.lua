-- Fetches each starter grammar's sources as a shallow submodule under `vendor/`, pinned at
-- nvim-treesitter's revision, for `generate.lua` and Cargo to read. Run by a maintainer
-- from the repository root before `generate.lua`:
--
--   nvim --clean --headless -l src/languages/fetch.lua
--
-- It prints a report of every submodule it added or moved.
-- Rules: docs/spec/architecture.md#technology-direction.

local starter = dofile('src/languages/starter.lua')

local report = {}

local function note(line)
  table.insert(report, line)
end

local function run(command)
  local result = vim.system(command, { text = true }):wait()
  if result.code ~= 0 then
    error(table.concat(command, ' ') .. ' failed:\n' .. result.stderr)
  end
  return vim.trim(result.stdout)
end

-- Moves the submodule at `directory` to `revision`, adding it first when it is missing;
-- either way only single commits are fetched, never the history.
local function pin_submodule(url, directory, revision)
  if vim.uv.fs_stat(directory .. '/.git') == nil then
    run({ 'git', 'submodule', 'add', '--depth', '1', url, directory })
    run({
      'git',
      'config',
      '-f',
      '.gitmodules',
      'submodule.' .. directory .. '.shallow',
      'true',
    })
    note(('added submodule %s'):format(directory))
  end

  local current = run({ 'git', '-C', directory, 'rev-parse', 'HEAD' })
  run({ 'git', '-C', directory, 'fetch', '--quiet', '--depth', '1', 'origin', revision })
  local pinned = run({ 'git', '-C', directory, 'rev-parse', 'FETCH_HEAD^{commit}' })
  if current ~= pinned then
    run({ 'git', '-C', directory, 'checkout', '--quiet', pinned })
    note(('moved %s from %s to %s'):format(directory, current:sub(1, 7), pinned:sub(1, 7)))
  end
end

local function main()
  for _, source in ipairs(starter.sources(note)) do
    pin_submodule(source.install.url, source.directory, source.install.revision)
  end
  print(table.concat(report, '\n'))
end

main()
