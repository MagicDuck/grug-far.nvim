local utils = require('grug-far.utils')
local uv = vim.uv

--- fetch with ripgrep
---@param params {
--- cmd_path: string,
--- args?: string[],
--- on_fetch_chunk?: fun(data: string),
--- on_stdout_chunk?: fun(data: string),
--- on_finish: fun(status: grug.far.Status, errorMessage: string?),
--- stdin?: uv.uv_pipe_t,
--- fixChunkLineTruncation?: boolean,
--- isSuccess: (fun(code: integer, errorMessage: string): boolean)? }
---@return fun()? abort, string[]? effectiveArgs
local function fetchCommandOutput(params)
  local args = params.args
  local finished = false
  local errorMessage = ''

  local lastLine = ''
  local on_fetch_chunk = params.on_stdout_chunk or params.on_fetch_chunk
  local on_finish = function(...)
    if on_fetch_chunk and #lastLine > 0 then
      on_fetch_chunk(lastLine)
      lastLine = ''
    end
    params.on_finish(...)
  end
  local fixChunkLineTruncation = not (params.fixChunkLineTruncation == false)

  if not args then
    on_finish(nil, nil)
    return nil, args
  end

  local stdin = params.stdin
  local stdout = on_fetch_chunk and uv.new_pipe() or nil
  local stderr = uv.new_pipe()
  local hadStdout = false

  local handle
  local exit_code
  -- note: process can exit before we have read all its output, so we need to wait for:
  -- process exit, end of stderr and end of stdout (when we read it)
  local num_pending = stdout and 3 or 2
  local function on_part_done()
    num_pending = num_pending - 1
    if finished or num_pending > 0 then
      return
    end

    utils.closeHandle(stdin)
    utils.closeHandle(stdout)
    utils.closeHandle(stderr)
    utils.closeHandle(handle)

    vim.schedule(function()
      finished = true
      local isSuccess = params.isSuccess and params.isSuccess(exit_code, errorMessage)
        -- note: when we had stdout, we report errors with a message as warnings (status = success) since
        -- for example ripgrep can generate errors only for a particular file (like permission denied)
        -- but everything else succeeded
        or (exit_code == 0 or (hadStdout and errorMessage and #errorMessage > 0))
      on_finish(isSuccess and 'success' or 'error', errorMessage)
    end)
  end

  handle = uv.spawn(params.cmd_path, {
    stdio = { stdin, stdout, stderr },
    cwd = vim.fn.getcwd(),
    args = args,
  }, function(
    code -- ,signal
  )
    exit_code = code
    on_part_done()
  end)

  if handle == nil then
    finished = true
    utils.closeHandle(stdin)
    utils.closeHandle(stdout)
    utils.closeHandle(stderr)
    utils.closeHandle(handle)
    vim.schedule(function()
      on_finish('error', 'Failed to spawn command: ' .. params.cmd_path)
    end)
    return nil, args
  end

  local on_abort = function()
    if finished then
      return
    end

    finished = true
    utils.closeHandle(stdin)
    utils.closeHandle(stdout)
    utils.closeHandle(stderr)
    utils.closeHandle(handle)
    if handle then
      handle:kill(vim.uv.constants.SIGTERM)
    end

    vim.schedule(function()
      on_finish(nil, nil)
    end)
  end

  if stdout and on_fetch_chunk then
    ---@cast stdout -uv.uv_pipe_t
    ---@cast stdout +uv.uv_stream_t
    uv.read_start(
      stdout,
      vim.schedule_wrap(function(err, data)
        if finished then
          return
        end

        if err then
          errorMessage = errorMessage .. '\nerror reading from command stdout!'
          return on_part_done()
        end
        if fixChunkLineTruncation then
          if data then
            hadStdout = true

            -- large outputs can cause the last line to be truncated
            -- save it and prepend to next chunk
            local chunkData = lastLine .. data
            chunkData, lastLine = utils.splitLastLine(chunkData)
            if #chunkData > 0 then
              on_fetch_chunk(chunkData)
            end
          else
            on_fetch_chunk(lastLine)
            lastLine = ''
          end
        else
          if data then
            hadStdout = true
            on_fetch_chunk(data)
          end
        end
        if not data then
          on_part_done()
        end
      end)
    )
  end

  ---@cast stderr -uv.uv_pipe_t
  ---@cast stderr -?
  ---@cast stderr +uv.uv_stream_t
  uv.read_start(
    stderr,
    vim.schedule_wrap(function(err, data)
      if finished then
        return
      end

      if err then
        errorMessage = errorMessage .. '\nerror reading from command stderr!'
        return on_part_done()
      end

      if data then
        errorMessage = errorMessage .. data
      else
        on_part_done()
      end
    end)
  )

  return on_abort, args
end

return fetchCommandOutput
