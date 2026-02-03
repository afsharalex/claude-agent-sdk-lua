--- One-shot query function for Claude Agent SDK
-- @module claude_agent_sdk.query

local types = require("claude_agent_sdk.types")
local errors = require("claude_agent_sdk.errors")
local transport_module = require("claude_agent_sdk._internal.transport")
local QueryHandler = require("claude_agent_sdk._internal.query_handler")
local message_parser = require("claude_agent_sdk._internal.message_parser")

local M = {}

--- Extract SDK MCP servers from options
-- @param options table ClaudeAgentOptions
-- @return table SDK MCP servers (name -> server)
local function extract_sdk_mcp_servers(options)
  local sdk_servers = {}

  if options.mcp_servers and type(options.mcp_servers) == "table" then
    for name, config in pairs(options.mcp_servers) do
      if type(config) == "table" and config.type == "sdk" then
        sdk_servers[name] = config.instance
      end
    end
  end

  return sdk_servers
end

--- Run a one-shot query
-- This is the simplest way to interact with Claude Code SDK.
--
-- @param opts table Query options
-- @param opts.prompt string The prompt to send
-- @param opts.options ClaudeAgentOptions|nil Configuration options
-- @param opts.transport Transport|nil Custom transport (optional)
-- @param opts.on_message function(message) Callback for each message
-- @param opts.on_error function(err) Callback for errors
-- @param opts.on_done function(result) Callback when complete (result is last ResultMessage)
--
-- @usage
-- local sdk = require("claude_agent_sdk")
-- sdk.query({
--   prompt = "What is 2 + 2?",
--   on_message = function(message)
--     if sdk.is_type(message, "AssistantMessage") then
--       for _, block in ipairs(message.content) do
--         if sdk.is_type(block, "TextBlock") then
--           print(block.text)
--         end
--       end
--     end
--   end,
--   on_done = function(result)
--     print("Done! Cost: $" .. (result.total_cost_usd or 0))
--   end,
-- })
function M.query(opts)
  local prompt = opts.prompt
  local options = opts.options or types.ClaudeAgentOptions.new()
  local custom_transport = opts.transport
  local on_message = opts.on_message or function() end
  local on_error = opts.on_error or function(err)
    if vim and vim.notify then
      vim.notify(tostring(err), vim.log.levels.ERROR)
    else
      io.stderr:write(tostring(err) .. "\n")
    end
  end
  local on_done = opts.on_done or function() end

  -- Validate prompt
  if not prompt or (type(prompt) == "string" and #prompt == 0) then
    on_error(errors.ClaudeSDKError.new("Prompt is required"))
    return
  end

  -- Create transport if not provided
  local transport
  if custom_transport then
    transport = custom_transport
  else
    transport = transport_module.SubprocessCLITransport.new(options)
  end

  -- Extract SDK MCP servers
  local sdk_mcp_servers = extract_sdk_mcp_servers(options)
  local has_sdk_servers = next(sdk_mcp_servers) ~= nil
  local has_hooks = options.hooks ~= nil
  local has_permission_callback = options.can_use_tool ~= nil

  -- Determine if we need streaming mode (bidirectional protocol)
  local is_streaming = has_sdk_servers or has_hooks or has_permission_callback

  -- Create query handler
  local handler = QueryHandler.new({
    transport = transport,
    is_streaming = is_streaming,
    can_use_tool = options.can_use_tool,
    hooks = options.hooks,
    sdk_mcp_servers = sdk_mcp_servers,
    initialize_timeout = 60,
  })

  local result_message = nil
  local finished = false

  -- Set up message handling
  handler:set_message_callback(function(message, err)
    if finished then
      return
    end

    if err then
      on_error(err)
      return
    end

    if message then
      -- Check if this is a result message
      if types.is_type(message, types.ResultMessage) then
        result_message = message
        finished = true

        -- Clean up
        transport:close(function()
          on_done(result_message)
        end)
        return
      end

      on_message(message)
    end
  end)

  -- Handle transport exit
  transport:on_exit(function(code, signal)
    if finished then
      return
    end

    finished = true

    if code ~= 0 then
      local err = errors.ProcessError.new(
        "CLI process exited with non-zero code",
        code,
        signal
      )
      on_error(err)
    end

    if result_message then
      on_done(result_message)
    end
  end)

  -- Handle stderr
  if options.stderr then
    transport:on_stderr(options.stderr)
  elseif options.debug_stderr then
    transport:on_stderr(function(data)
      local output = options.debug_stderr
      if output == true then
        output = io.stderr
      end
      if output and output.write then
        output:write(data)
      end
    end)
  end

  -- Connect and start
  transport:connect(is_streaming, function(err)
    if err then
      on_error(err)
      return
    end

    -- Start receiving messages
    handler:start()

    -- Initialize if streaming
    if is_streaming then
      handler:initialize(function(init_err)
        if init_err then
          on_error(init_err)
          transport:close(function() end)
          return
        end

        -- Send the prompt
        handler:send_message(prompt, function(send_err)
          if send_err then
            on_error(send_err)
          end

          -- End input (close stdin for prompt-only mode)
          transport:end_input(function() end)
        end)
      end)
    else
      -- Non-streaming: just send the prompt
      handler:send_message(prompt, function(send_err)
        if send_err then
          on_error(send_err)
        end

        -- End input
        transport:end_input(function() end)
      end)
    end
  end)
end

--- Run a query and collect all messages (synchronous-style with callback)
-- @param opts table Query options (same as query())
-- @param callback function(messages, result, err) Callback with all messages
function M.query_collect(opts, callback)
  local messages = {}
  local original_on_message = opts.on_message
  local original_on_done = opts.on_done
  local original_on_error = opts.on_error

  opts.on_message = function(message)
    table.insert(messages, message)
    if original_on_message then
      original_on_message(message)
    end
  end

  opts.on_done = function(result)
    if original_on_done then
      original_on_done(result)
    end
    callback(messages, result, nil)
  end

  opts.on_error = function(err)
    if original_on_error then
      original_on_error(err)
    end
    callback(messages, nil, err)
  end

  M.query(opts)
end

return M
