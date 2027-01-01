local MiniTest = require('mini.test')
local expect = MiniTest.expect
local helpers = require('grug-far.test.helpers')
local keymaps = helpers.getKeymaps()

---@type NeovimChild
local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      helpers.initChildNeovim(child)
    end,
    post_once = child.stop,
  },
})

local function writeCaseFiles()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[
hello world
Hello World
HELLO WORLD
Hello world
hELLo wOrld
]],
    },
  })
end

T['search diff transforms replacement based on match case'] = function()
  writeCaseFiles()

  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'hello world',
      replacement = 'hi everyone',
      flags = '--ignore-case --preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  local lines = child.lua_get('vim.api.nvim_buf_get_lines(0, 0, -1, false)')
  local text = table.concat(lines, '\n')
  expect.equality(true, text:find('hi everyone', 1, true) ~= nil)
  expect.equality(true, text:find('Hi Everyone', 1, true) ~= nil)
  expect.equality(true, text:find('HI EVERYONE', 1, true) ~= nil)
  expect.equality(true, text:find('Hi everyone', 1, true) ~= nil)
end

T['replace transforms replacement based on match case and keeps capture expansion'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[
hello world
Hello World
HELLO WORLD
Hello world
hELLo wOrld
]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = {
      search = '(\\w+) world',
      replacement = '$1 earth',
      flags = '--ignore-case --preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({
    'hello earth',
    'Hello Earth',
    'HELLO EARTH',
    'Hello earth',
    'hELLo earth',
    '',
  }, vim.fn.readfile('./temp_test_dir/file1.txt'))
end

T['replace works with replacement interpreter and preserve case'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[
grug walks
Grug walks
GRUG WALKS
]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'grug walks',
      replacement = 'return "hi everyone"',
      flags = '--ignore-case --preserve-case',
    },
    replacementInterpreter = 'lua',
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({
    'hi everyone',
    'Hi everyone',
    'HI EVERYONE',
    '',
  }, vim.fn.readfile('./temp_test_dir/file1.txt'))
end

T['search and replace work with vimscript interpreter and preserve case'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[
grug walks
Grug walks
GRUG WALKS
]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'grug walks',
      replacement = 'return "hi everyone"',
      flags = '--ignore-case --preserve-case',
    },
    replacementInterpreter = 'vimscript',
  })
  helpers.childWaitForFinishedStatus(child)

  local lines = child.lua_get('vim.api.nvim_buf_get_lines(0, 0, -1, false)')
  local text = table.concat(lines, '\n')
  expect.equality(true, text:find('Hi everyone', 1, true) ~= nil)
  expect.equality(true, text:find('HI EVERYONE', 1, true) ~= nil)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({
    'hi everyone',
    'Hi everyone',
    'HI EVERYONE',
    '',
  }, vim.fn.readfile('./temp_test_dir/file1.txt'))
end

T['sync preserves case'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[
hello world
Hello World
HELLO WORLD
Hello world
hELLo wOrld
]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'hello world',
      replacement = 'hi everyone',
      flags = '--ignore-case --preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.syncLocations.n)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')

  local expected = {
    'hi everyone',
    'Hi Everyone',
    'HI EVERYONE',
    'Hi everyone',
    'hi everyone',
    '',
  }
  helpers.childWaitForCondition(child, function()
    local ok, lines = pcall(vim.fn.readfile, './temp_test_dir/file1.txt')
    return ok and vim.deep_equal(expected, lines), lines
  end)
  expect.equality(expected, vim.fn.readfile('./temp_test_dir/file1.txt'))
end

T['replace within buffer range preserves case'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = 'grug walks\nGrug Walks\nGRUG WALKS\n',
    },
  })

  helpers.cdTempTestDir(child)
  child.cmd('e file1.txt')
  child.type_keys(10, 'ggjV')
  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'Grug Walks',
      replacement = 'hi everyone',
      flags = '--preserve-case',
    },
    visualSelectionUsage = 'operate-within-range',
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality(
    { 'grug walks', 'Hi Everyone', 'GRUG WALKS', '' },
    child.lua_get("vim.api.nvim_buf_get_lines(vim.fn.bufnr('file1.txt'), 0, -1, false)")
  )
end

T['replace preserves case for vietnamese text'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = 'cá cơm\nCá cơm\nCá Cơm\nCÁ CƠM\ncÁ cƠm\n',
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = {
      search = 'cá cơm',
      replacement = 'nuớc mắm',
      flags = '-i --preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({
    'nuớc mắm',
    'Nuớc mắm',
    'Nuớc Mắm',
    'NUỚC MẮM',
    'nuớc mắm',
    '',
  }, vim.fn.readfile('./temp_test_dir/file1.txt'))
end

return T
