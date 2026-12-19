local MiniTest = require('mini.test')
local helpers = require('grug-far.test.helpers')
local keymaps = helpers.getKeymaps()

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

T['can sync all'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ grug walks ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.syncLocations.n)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childExpectScreenshot(child)
  helpers.childExpectBufLines(child)

  child.type_keys('<esc>cc', 'curly')
  helpers.childWaitForScreenshotText(child, 'curly talks')
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
end

T['can sync all with changes ignoring deleted lines'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
      and grug flies
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys(10, '<esc>7G', 'dddd', 'j')
  child.type_keys(10, 'A', ' a deep depth indeed!')
  child.type_keys(10, '<esc>11G', 'dddd')
  child.type_keys(10, '$bi', 'believes he ')

  child.type_keys('<esc>' .. keymaps.syncLocations.n)

  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childExpectScreenshot(child)

  child.type_keys(10, '<esc>1G', 'cc', 'curly')
  helpers.childWaitForScreenshotText(child, '3 matches in 2 files')
  helpers.childWaitForScreenshotText(child, 'a deep depth indeed')
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
  helpers.childExpectBufLines(child)
end

T['is prevented when multiline search'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', flags = '--multiline' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys(10, '<esc>7G', 'dd')
  child.type_keys(10, 'A', ' a deep depth indeed!')

  child.type_keys('<esc>' .. keymaps.syncLocations.n)

  helpers.childWaitForUIVirtualText(child, 'sync disabled')
  helpers.childExpectScreenshot(child)
end

T['can sync individual line'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys(10, '<esc>8G', 'A', ' a deep depth indeed!')
  helpers.childExpectScreenshot(child)

  child.type_keys('<esc>' .. keymaps.syncLine.n)

  helpers.childWaitForFinishedStatus(child)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childExpectScreenshot(child)

  child.type_keys('<esc>' .. keymaps.refresh.n)
  helpers.childWaitForScreenshotNotContainingText(child, 'sync completed')
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
  helpers.childExpectBufLines(child)
end

T['can sync all within buffer range'] = function()
  helpers.writeTestFiles({
    {
      filename = 'file1.txt',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
      and grug flies
      but grug is confused
    ]],
    },
  })

  helpers.cdTempTestDir(child)
  child.cmd('e file1.txt')
  child.type_keys(10, 'ggjwwvjj$')
  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
    visualSelectionUsage = 'operate-within-range',
  })
  helpers.childWaitForFinishedStatus(child)

  child.cmd('set number')
  child.type_keys(10, '<esc>7G', 'dddd', 'j')
  child.type_keys(10, 'A', ' a deep depth indeed!')

  child.type_keys('<esc>' .. keymaps.syncLocations.n)

  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childExpectScreenshot(child)

  child.type_keys(10, '<esc>1G', 'cc', 'curly')
  helpers.childWaitForScreenshotText(child, '2 matches in 1 files')
  helpers.childWaitForScreenshotText(child, 'a deep depth indeed')
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
  helpers.childExpectBufLines(child)
end

T['can sync file around line'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>8G0')
  child.type_keys(10, '<esc>' .. keymaps.syncFile.n)

  helpers.childWaitForScreenshotText(child, 'sync completed!')
  child.cmd('vsp | e file1.txt')
  helpers.childExpectScreenshot(child)
end

T['can sync file around line in second result file'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>13G0zz')
  child.type_keys(10, '<esc>' .. keymaps.syncFile.n)

  helpers.childWaitForScreenshotText(child, 'sync completed!')
  child.cmd('vsp | e file2.doc')
  helpers.childExpectScreenshot(child)
end

T['can sync next'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>8G0')
  child.type_keys(10, '<esc>' .. keymaps.syncNext.n)

  helpers.childWaitForScreenshotText(child, 'sync completed!')
  child.cmd('vsp | e file1.txt')
  helpers.childExpectScreenshot(child)
end

T['can sync prev'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ 
       grug walks
       then grug swims
      ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.childRunGrugFar(child, {
    prefills = { search = 'grug', replacement = 'curly' },
  })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>9G0')
  child.type_keys(10, '<esc>' .. keymaps.syncPrev.n)

  helpers.childWaitForScreenshotText(child, 'sync completed!')
  child.cmd('vsp | e file1.txt')
  helpers.childExpectScreenshot(child)
end

T['can run hooks.on_before_edit_file while applying sync all'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ grug walks ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.cdTempTestDir(child)
  child.lua([[GrugFar.open({
    prefills = { search = 'grug', replacement = 'curly' },
    hooks = {
      on_before_edit_file = function(on_finish, file)
        return require('grug-far').spawn_cmd_async({
          cmd_path = 'cat',
          args = { file.path },
          on_finish = on_finish,
        })
      end,
    }
  })]])
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.syncLocations.n)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childExpectScreenshot(child)
  helpers.childExpectBufLines(child)

  child.type_keys('<esc>cc', 'curly')
  helpers.childWaitForScreenshotText(child, 'curly talks')
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
end

T['can run failed hooks.on_before_edit_file while applying sync all'] = function()
  helpers.writeTestFiles({
    { filename = 'file1.txt', content = [[ grug walks ]] },
    {
      filename = 'file2.doc',
      content = [[ 
      grug talks and grug drinks
      then grug thinks
    ]],
    },
  })

  helpers.cdTempTestDir(child)
  child.lua([[GrugFar.open({
    prefills = { search = 'grug', replacement = 'curly' },
    hooks = {
      on_before_edit_file = function(on_finish, file)
        return require('grug-far').spawn_cmd_async({
          cmd_path = 'NON_EXISTENT_COMMAND',
          args = { file.path },
          on_finish = on_finish,
        })
      end,
    }
  })]])
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>' .. keymaps.replace.n)
  helpers.childWaitForFinishedStatus(child)
  helpers.childExpectScreenshot(child)
end

T['sync keeps a whole-line edit but skips a removed result'] = function()
  helpers.writeTestFiles({
    { filename = 'source.txt', content = 'match one\nmatch two\nmatch three' },
  })
  helpers.childRunGrugFar(child, { prefills = { search = 'match' } })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>', '/^match two<cr>', 'cc', 'rewritten', '<esc>')
  child.type_keys('jdd', keymaps.syncLocations.n)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childWaitForFinishedStatus(child)
  MiniTest.expect.equality(
    child.fn.readfile('source.txt'),
    { 'match one', 'rewritten', 'match three' }
  )
end

T['can sync a whole-line change on the last result'] = function()
  helpers.writeTestFiles({
    { filename = 'source.txt', content = 'match one\nmatch two' },
  })
  helpers.childRunGrugFar(child, { prefills = { search = 'match' } })
  helpers.childWaitForFinishedStatus(child)

  child.type_keys('<esc>', '/^match two<cr>', 'cc', 'short', '<esc>', keymaps.syncLine.n)
  helpers.childWaitForUIVirtualText(child, 'sync completed!')
  helpers.childWaitForFinishedStatus(child)
  MiniTest.expect.equality(child.fn.readfile('source.txt'), { 'match one', 'short' })
end

return T
