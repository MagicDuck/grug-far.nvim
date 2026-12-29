local MiniTest = require('mini.test')
local helpers = require('grug-far.test.helpers')
local expect = MiniTest.expect

---@type NeovimChild
local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      helpers.initChildNeovim(child)
    end,
    -- Stop once all test cases are finished
    post_once = child.stop,
  },
})

-- stands in for ripgrep, prints last line only after the process itself has exited
local fake_rg_script = [[
if [ "$1" = --version ]; then echo "ripgrep 15.1.0"; exit; fi
(sleep 0.2; echo "last line") &
echo "first line"
]]

T['gets all output when command exits before it is read'] = function()
  local result = child.lua(
    [[
      local result = { output = '' }
      require('grug-far.engine.fetchCommandOutput')({
        cmd_path = 'sh',
        args = { '-c', ... },
        on_fetch_chunk = function(data)
          result.output = result.output .. data
        end,
        on_finish = function(status)
          result.status = status
        end,
      })
      vim.wait(5000, function()
        return result.status ~= nil
      end)
      return result
    ]],
    { fake_rg_script }
  )

  expect.equality(result, { status = 'success', output = 'first line\nlast line\n' })
end

T['gets all replaced file content when ripgrep exits before it is read'] = function()
  helpers.writeTestFiles({ { filename = 'fake_rg', content = '#!/bin/sh\n' .. fake_rg_script } })
  vim.fn.setfperm('./temp_test_dir/fake_rg', 'rwxr-xr-x')
  helpers.cdTempTestDir(child)

  local result = child.lua([[
    local opts = require('grug-far.opts')
    local result = {}
    require('grug-far.engine.ripgrep.fetchReplacedFileContent')({
      inputs = { search = 'grug', replacement = 'curly', filesFilter = '', flags = '', paths = '' },
      options = opts.with_defaults(
        { engines = { ripgrep = { path = './fake_rg' } } },
        opts.defaultOptions
      ),
      file = 'file1.txt',
      on_finish = function(status, _, content)
        result = { status = status, content = content }
      end,
    })
    vim.wait(5000, function()
      return result.status ~= nil
    end)
    return result
  ]])

  expect.equality(result, { status = 'success', content = 'first line\nlast line\n' })
end

return T
