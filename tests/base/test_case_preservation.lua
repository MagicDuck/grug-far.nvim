local MiniTest = require('mini.test')
local expect = MiniTest.expect
local casePreservation = require('grug-far.casePreservation')

local function utf8(codepoints)
  return table.concat(vim.tbl_map(vim.fn.nr2char, codepoints))
end

describe('casePreservation.transform', function()
  local transform = casePreservation.transform

  it('lowercases replacement when match is all lowercase', function()
    expect.equality('hi everyone', transform('hello world', 'hi everyone'))
    expect.equality('hi everyone', transform('hello world', 'HI EVERYONE'))
  end)

  it('uppercases replacement when match is all uppercase', function()
    expect.equality('HI EVERYONE', transform('HELLO WORLD', 'hi everyone'))
    expect.equality('HI EVERYONE', transform('HELLO WORLD', 'Hi Everyone'))
  end)

  it('sentence-cases replacement when match is sentence case', function()
    expect.equality('Hi everyone', transform('Hello world', 'hi everyone'))
    expect.equality('Hi everyone', transform('Hello world', 'HI EVERYONE'))
    expect.equality('Hi', transform('Hello', 'hi'))
  end)

  it('title-cases replacement when match is title case', function()
    expect.equality('Hi Everyone', transform('Hello World', 'hi everyone'))
    expect.equality('Hi_World Foo2Bar', transform('Hello_World Foo2Bar', 'hi_world foo2bar'))
    expect.equality('HELLO, WORLD', transform('HELLO, WORLD', 'hello, world'))
    expect.equality('Hi Everyone', transform('Hello, World!', 'hi everyone'))
  end)

  it('leaves replacement unchanged when match case is mixed', function()
    expect.equality('hi everyone', transform('hELLo wOrld', 'hi everyone'))
    expect.equality('hi everyone', transform('Hello WORLD', 'hi everyone'))
    expect.equality('hi everyone', transform('HELLO World', 'hi everyone'))
    expect.equality('hi everyone', transform('hello World', 'hi everyone'))
  end)

  it('leaves replacement unchanged when match has no letters', function()
    expect.equality('hi everyone', transform('123 456', 'hi everyone'))
    expect.equality('hi everyone', transform('', 'hi everyone'))
  end)

  it('handles replacements without letters or empty replacements', function()
    expect.equality('123-456', transform('HELLO', '123-456'))
    expect.equality('', transform('HELLO', ''))
  end)

  it('handles non-ascii letters', function()
    expect.equality('héllo', transform('hello', 'héllo'))
    expect.equality('HÉLLO', transform('HELLO', 'héllo'))
  end)

  it('handles vietnamese letters', function()
    expect.equality('nuớc mắm', transform('cá cơm', 'nuớc mắm'))
    expect.equality('Nuớc mắm', transform('Cá cơm', 'nuớc mắm'))
    expect.equality('Nuớc Mắm', transform('Cá Cơm', 'nuớc mắm'))
    expect.equality('NUỚC MẮM', transform('CÁ CƠM', 'nuớc mắm'))
    expect.equality('nuớc mắm', transform('cÁ cƠm', 'nuớc mắm'))
  end)

  it('handles decomposed combining marks in vietnamese letters', function()
    local match = utf8({ 67, 97, 769, 32, 67, 111, 779, 109 })
    local replacement = utf8({ 110, 117, 779, 417, 769, 99, 32, 109, 259, 769, 109 })
    local expected = utf8({ 78, 117, 779, 417, 769, 99, 32, 77, 259, 769, 109 })
    expect.equality(expected, transform(match, replacement))
  end)

  it('handles other unicode scripts', function()
    expect.equality('привет', transform('привет', 'ПРИВЕТ'))
    expect.equality('ПРИВЕТ', transform('ПРИВЕТ', 'привет'))
    expect.equality('Привет', transform('Привет', 'привет'))
    expect.equality('αβγ', transform('αβγ', 'ΑΒΓ'))
    expect.equality('ΑΒΓ', transform('ΑΒΓ', 'αβγ'))
    expect.equality('Αβγ', transform('Αβγ', 'αβγ'))
  end)

  it('keeps all unicode combining marks inside word runs', function()
    local mark = vim.fn.nr2char(0x0483)
    expect.equality('A' .. mark .. 'b', transform('Hello World', 'a' .. mark .. 'b'))
  end)
end)

describe('casePreservation.wrap_eval_fn', function()
  local wrap = casePreservation.wrap_eval_fn

  it('returns nil when there is no eval function and preserve case is disabled', function()
    expect.equality(nil, wrap(nil, false, 1))
  end)

  it('composes an eval function with case preservation', function()
    local eval_fn = function(match)
      expect.equality('HELLO', match)
      return 'hi there'
    end
    local wrapped = wrap(eval_fn, true, 1)
    expect.equality('HI THERE', wrapped('HELLO', 'raw'))
  end)

  it('uses the trailing raw replacement when there is no eval function', function()
    local wrapped1 = wrap(nil, true, 1)
    expect.equality('HI THERE', wrapped1('HELLO', 'hi there'))
    local wrapped2 = wrap(nil, true, 2)
    expect.equality('HI THERE', wrapped2('HELLO', {}, 'hi there'))
  end)

  it('does not transform when preserve case is disabled', function()
    local eval_fn = function(...)
      expect.equality(2, select('#', ...))
      expect.equality('match', select(1, ...))
      expect.equality({ x = 'y' }, select(2, ...))
      return 'raw'
    end
    local wrapped = wrap(eval_fn, false, 2)
    expect.equality('raw', wrapped('match', { x = 'y' }, 'extra'))
  end)

  it('propagates errors without transforming', function()
    local wrapped = wrap(function()
      return nil, 'eval failed'
    end, true, 1)
    local replacement, err = wrapped('HELLO', 'raw')
    expect.equality(nil, replacement)
    expect.equality('eval failed', err)
  end)

  it('leaves a nil replacement as nil', function()
    local wrapped = wrap(nil, true, 1)
    expect.equality(nil, wrapped('HELLO', nil))
  end)
end)

describe('casePreservation.isEnabled', function()
  local isEnabled = casePreservation.isEnabled

  it('is true when flag is present among other flags', function()
    expect.equality(true, isEnabled({ flags = '--ignore-case --preserve-case --multiline' }))
    expect.equality(true, isEnabled({ flags = '--preserve-case' }))
  end)

  it('is false when flag is absent or only a substring', function()
    expect.equality(false, isEnabled({ flags = '' }))
    expect.equality(false, isEnabled({ flags = '--ignore-case' }))
    expect.equality(false, isEnabled({ flags = '--no-preserve-case' }))
    expect.equality(false, isEnabled({ flags = '--preserve-case-extra' }))
  end)
end)
