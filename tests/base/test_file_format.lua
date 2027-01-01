local MiniTest = require('mini.test')
local helpers = require('grug-far.test.helpers')
local utils = require('grug-far.utils')
local keymaps = helpers.getKeymaps()
local expect = MiniTest.expect

---@type NeovimChild
local child = MiniTest.new_child_neovim()

local function utf16le(text)
  return '\255\254' .. vim.iconv(text, 'utf-8', 'utf-16le')
end

local function utf16be(text)
  return '\254\255' .. vim.iconv(text, 'utf-8', 'utf-16be')
end

--- contents with %s in the place of the match
local formats = {
  ['no newline at end of file'] = { 'the %s walks\nthe %s swims' },
  ['no newline at end of dos file'] = { 'the %s walks\r\nthe %s swims' },
  ['utf-8 byte order mark'] = { '\239\187\191%s walks\nthe %s swims\n' },
  ['utf-16le'] = { '%s walks 🦴\r\nthe %s swims\r\n', utf16le },
  ['utf-16be'] = { '%s walks 🦴\r\nthe %s swims\r\n', utf16be },
}

local actions = {
  ['replace'] = {
    key = keymaps.replace.n,
    done = 'replace completed!',
    options = { prefills = { search = 'grug', replacement = 'curly' } },
  },
  ['replace with lua'] = {
    key = keymaps.replace.n,
    done = 'replace completed!',
    options = {
      prefills = { search = 'grug', replacement = 'return "curly"' },
      replacementInterpreter = 'lua',
    },
  },
  ['sync all'] = {
    key = keymaps.syncLocations.n,
    done = 'sync completed!',
    options = { prefills = { search = 'grug', replacement = 'curly' } },
  },
}

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      helpers.initChildNeovim(child)
    end,
    -- Stop once all test cases are finished
    post_once = child.stop,
  },
})

for action_name, action in vim.spairs(actions) do
  for format_name, format in vim.spairs(formats) do
    T[action_name .. ' keeps ' .. format_name] = function()
      local template, encode = format[1], format[2] or function(text)
        return text
      end

      helpers.writeTestFiles({})
      local path = './temp_test_dir/file1.txt'
      local file = assert(io.open(path, 'wb'))
      file:write(encode((template:gsub('%%s', 'grug'))))
      file:close()

      helpers.childRunGrugFar(child, action.options)
      helpers.childWaitForFinishedStatus(child)
      child.type_keys('<esc>' .. action.key)
      helpers.childWaitForUIVirtualText(child, action.done)

      file = assert(io.open(path, 'rb'))
      local contents = file:read('*a')
      file:close()
      expect.equality(contents, encode((template:gsub('%%s', 'curly'))))
    end
  end
end

T['does not decode incomplete utf-16'] = function()
  expect.equality(utils.decode_file_contents('\255\254g\0r'), nil)
  expect.equality(utils.decode_file_contents('\255\254g\0\0\216\n\0'), nil)
  expect.equality(utils.decode_file_contents('\254\255\0g\220\0'), nil)
end

return T
