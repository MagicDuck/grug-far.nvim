local M = {}

M.FLAG = '--preserve-case'

---@param ch string
---@param cp integer
---@return boolean
local function isWordContinuation(ch, cp)
  if cp == 0x5F or (cp >= 0x30 and cp <= 0x39) then
    return false
  end
  return vim.fn.match(ch, '\\k') ~= -1
end

---@param str string
---@return string
local function sentenceCase(str)
  local out = {}
  local isFirst = true
  for _, cp in ipairs(vim.fn.str2list(str)) do
    local ch = vim.fn.nr2char(cp)
    local lowerCh = vim.fn.tolower(ch)
    local upperCh = vim.fn.toupper(ch)
    if lowerCh ~= ch or upperCh ~= ch then
      if isFirst then
        isFirst = false
        out[#out + 1] = upperCh
      else
        out[#out + 1] = lowerCh
      end
    else
      out[#out + 1] = ch
    end
  end
  return table.concat(out)
end

---@param str string
---@return string
local function titleCase(str)
  local out = {}
  local atRunStart = true
  for _, cp in ipairs(vim.fn.str2list(str)) do
    local ch = vim.fn.nr2char(cp)
    local lowerCh = vim.fn.tolower(ch)
    local upperCh = vim.fn.toupper(ch)
    if lowerCh ~= ch or upperCh ~= ch then
      if atRunStart then
        atRunStart = false
        out[#out + 1] = upperCh
      else
        out[#out + 1] = lowerCh
      end
    else
      out[#out + 1] = ch
      if not isWordContinuation(ch, cp) then
        atRunStart = true
      end
    end
  end
  return table.concat(out)
end

---@param match string
---@return "lower"|"upper"|"sentence"|"title"|nil
local function classify(match)
  local lowerMatch = vim.fn.tolower(match)
  local upperMatch = vim.fn.toupper(match)
  if lowerMatch == upperMatch then
    return nil
  end
  if match == lowerMatch then
    return 'lower'
  end
  if match == upperMatch then
    return 'upper'
  end
  if match == titleCase(match) then
    return 'title'
  end
  if match == sentenceCase(match) then
    return 'sentence'
  end
  return nil
end

--- applies the case of the match to the replacement
---@param match string
---@param replacement string
---@return string
function M.transform(match, replacement)
  if replacement == '' then
    return replacement
  end
  local caseKind = classify(match)
  if caseKind == 'lower' then
    return vim.fn.tolower(replacement)
  elseif caseKind == 'upper' then
    return vim.fn.toupper(replacement)
  elseif caseKind == 'title' then
    return titleCase(replacement)
  elseif caseKind == 'sentence' then
    return sentenceCase(replacement)
  end
  return replacement
end

---@param inputs grug.far.Inputs
---@return boolean
function M.isEnabled(inputs)
  local flags = inputs.flags or ''
  for flag in flags:gmatch('%S+') do
    if flag == M.FLAG then
      return true
    end
  end
  return false
end

---@param arg string
---@return boolean
function M.isFlag(arg)
  return arg == M.FLAG
end

return M
