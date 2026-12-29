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

T['search diff preserves case with astgrep'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.ts', content = [[Grug;]] },
  })

  helpers.childRunGrugFar(child, {
    engine = 'astgrep',
    prefills = {
      search = 'Grug',
      replacement = 'curly',
      flags = '--preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  local lines = child.lua_get('vim.api.nvim_buf_get_lines(0, 0, -1, false)')
  local text = table.concat(lines, '\n')
  expect.equality(true, text:find('Curly', 1, true) ~= nil)
end

T['replace preserves case with astgrep'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.ts', content = [[Grug;]] },
  })

  helpers.childRunGrugFar(child, {
    engine = 'astgrep',
    prefills = {
      search = 'Grug',
      replacement = 'curly',
      flags = '--preserve-case',
    },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({ 'Curly;' }, vim.fn.readfile('./temp_test_dir/file1.ts'))
end

T['replace preserves case with astgrep interpreter'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.ts', content = [[Grug;]] },
  })

  helpers.childRunGrugFar(child, {
    engine = 'astgrep',
    prefills = {
      search = 'Grug',
      replacement = 'return "curly"',
      flags = '--preserve-case',
    },
    replacementInterpreter = 'lua',
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality({ 'Curly;' }, vim.fn.readfile('./temp_test_dir/file1.ts'))
end

T['replace within buffer range preserves case with astgrep'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.ts', content = 'grug;\nGrug;\nGRUG;\n' },
  })

  helpers.cdTempTestDir(child)
  child.cmd('e file1.ts')
  child.type_keys(10, 'ggjV')
  helpers.childRunGrugFar(child, {
    engine = 'astgrep',
    prefills = {
      search = 'Grug',
      replacement = 'curly',
      flags = '--preserve-case',
    },
    visualSelectionUsage = 'operate-within-range',
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForUIVirtualText(child, 'replace completed!')

  expect.equality(
    { 'grug;', 'Curly;', 'GRUG;', '' },
    child.lua_get("vim.api.nvim_buf_get_lines(vim.fn.bufnr('file1.ts'), 0, -1, false)")
  )
end

return T
