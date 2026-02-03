--- Claude SDK Client for interactive conversations
-- @module claude_agent_sdk.client

local types = require("claude_agent_sdk.types")
local errors = require("claude_agent_sdk.errors")
local transport_module = require("claude_agent_sdk._internal.transport")
local QueryHandler = require("claude_agent_sdk._internal.query_handler")
local message_parser = require("claude_agent_sdk._internal.message_parser")

local M = {}
M.__index = M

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

--- Create a new ClaudeSDKClient
-- @param options ClaudeAgentOptions|nil Configuration options
-- @param transport Transport|nil Custom transport (optional)
-- @return ClaudeSDKClient
function M.new(options, transport)
  local self = setmetatable({}, M)

  self.options = options or types.ClaudeAgentOptions.new()
  self._custom_transport = transport
  self._transport = nil
  self._handler = nil
  self._connected = false
  self._closed = false

  -- Callbacks
  self._on_message_callback = nil
  self._on_error_callback = nil
  self._on_exit_callback = nil

  return self
end

--- Connect to Claude Code CLI
-- @param prompt string|nil Optional initial prompt
-- @param callback function(err) Callback when connected
function M:connect(prompt, callback)
  callback = callback or function() end

  if self._connected then
    callback(nil)
    return
  end

  if self._closed then
    callback(errors.ClaudeSDKError.new("Client has been closed"))
    return
  end

  -- Create transport if not provided
  if self._custom_transport then
    self._transport = self._custom_transport
  else
    self._transport = transport_module.SubprocessCLITransport.new(self.options)
  end

  -- Extract SDK MCP servers
  local sdk_mcp_servers = extract_sdk_mcp_servers(self.options)
  local has_sdk_servers = next(sdk_mcp_servers) ~= nil
  local has_hooks = self.options.hooks ~= nil
  local has_permission_callback = self.options.can_use_tool ~= nil

  -- Client always uses streaming mode for bidirectional communication
  local is_streaming = true

  -- Create query handler
  self._handler = QueryHandler.new({
    transport = self._transport,
    is_streaming = is_streaming,
    can_use_tool = self.options.can_use_tool,
    hooks = self.options.hooks,
    sdk_mcp_servers = sdk_mcp_servers,
    initialize_timeout = 60,
  })

  -- Set up message handling
  self._handler:set_message_callback(function(message, err)
    if err then
      if self._on_error_callback then
        self._on_error_callback(err)
      end
      return
    end

    if message and self._on_message_callback then
      self._on_message_callback(message)
    end
  end)

  -- Handle transport exit
  self._transport:on_exit(function(code, signal)
    self._connected = false

    if self._on_exit_callback then
      self._on_exit_callback(code, signal)
    end

    if code ~= 0 and self._on_error_callback then
      local err = errors.ProcessError.new(
        "CLI process exited with non-zero code",
        code,
        signal
      )
      self._on_error_callback(err)
    end
  end)

  -- Handle stderr
  if self.options.stderr then
    self._transport:on_stderr(self.options.stderr)
  elseif self.options.debug_stderr then
    self._transport:on_stderr(function(data)
      local output = self.options.debug_stderr
      if output == true then
        output = io.stderr
      end
      if output and output.write then
        output:write(data)
      end
    end)
  end

  -- Connect to transport
  self._transport:connect(is_streaming, function(err)
    if err then
      callback(err)
      return
    end

    -- Start receiving messages
    self._handler:start()

    -- Initialize
    self._handler:initialize(function(init_err)
      if init_err then
        callback(init_err)
        return
      end

      self._connected = true

      -- Send initial prompt if provided
      if prompt then
        self._handler:send_message(prompt, function(send_err)
          callback(send_err)
        end)
      else
        callback(nil)
      end
    end)
  end)
end

--- Set callback for receiving messages
-- @param callback function(message) Called for each message
function M:on_message(callback)
  self._on_message_callback = callback
end

--- Set callback for errors
-- @param callback function(err) Called for errors
function M:on_error(callback)
  self._on_error_callback = callback
end

--- Set callback for process exit
-- @param callback function(code, signal) Called when process exits
function M:on_exit(callback)
  self._on_exit_callback = callback
end

--- Receive messages with callback
-- This is an alternative to on_message() that uses a single callback for all events.
-- @param callback function(message, err) Called for each message or error
function M:receive_messages(callback)
  self._on_message_callback = function(message)
    callback(message, nil)
  end
  self._on_error_callback = function(err)
    callback(nil, err)
  end
end

--- Receive a single response (convenience method for single-turn queries)
-- Calls on_message for each message and on_done when a ResultMessage is received.
-- @param on_message function(message) Called for each message
-- @param on_done function(result, err) Called when ResultMessage is received or on error
function M:receive_response(on_message, on_done)
  local result_received = false
  self:receive_messages(function(message, err)
    if result_received then return end
    if err then
      result_received = true
      on_done(nil, err)
      return
    end
    on_message(message)
    -- Check if message is a ResultMessage (either by metatable or by type field)
    local is_result = types.is_type(message, types.ResultMessage)
      or (type(message) == "table" and message.type == "result")
    if is_result then
      result_received = true
      on_done(message, nil)
    end
  end)
end

--- Send a query (follow-up message)
-- @param prompt string The message to send
-- @param session_id string|nil Session ID (default "default")
-- @param callback function(err) Callback when message is sent
function M:query(prompt, session_id, callback)
  if type(session_id) == "function" then
    callback = session_id
    session_id = "default"
  end
  callback = callback or function() end
  session_id = session_id or "default"

  if not self._connected then
    callback(errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  -- Build message with session ID if not default
  local message
  if session_id == "default" then
    message = prompt
  else
    message = {
      type = "user",
      content = prompt,
      session_id = session_id,
    }
  end

  self._handler:send_message(message, callback)
end

--- Interrupt the current operation
-- @param callback function(err) Callback when interrupt completes
function M:interrupt(callback)
  callback = callback or function() end

  if not self._connected then
    callback(errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  self._handler:interrupt(callback)
end

--- Set permission mode
-- @param mode string The permission mode (default, acceptEdits, plan, bypassPermissions)
-- @param callback function(err) Callback when mode is set
function M:set_permission_mode(mode, callback)
  callback = callback or function() end

  if not self._connected then
    callback(errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  self._handler:set_permission_mode(mode, callback)
end

--- Set model
-- @param model string|nil The model to use
-- @param callback function(err) Callback when model is set
function M:set_model(model, callback)
  callback = callback or function() end

  if not self._connected then
    callback(errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  self._handler:set_model(model, callback)
end

--- Rewind files to a previous message
-- @param user_message_id string The message ID to rewind to
-- @param callback function(err) Callback when rewind completes
function M:rewind_files(user_message_id, callback)
  callback = callback or function() end

  if not self._connected then
    callback(errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  self._handler:rewind_files(user_message_id, callback)
end

--- Get MCP status
-- @param callback function(status, err) Callback with MCP status
function M:get_mcp_status(callback)
  if not self._connected then
    callback(nil, errors.ClaudeSDKError.new("Client not connected"))
    return
  end

  self._handler:get_mcp_status(callback)
end

--- Get server info from initialization
-- @return table|nil Server info if initialized
function M:get_server_info()
  if self._handler then
    return self._handler:get_server_info()
  end
  return nil
end

--- Check if connected
-- @return boolean
function M:is_connected()
  return self._connected
end

--- Disconnect from Claude Code CLI
-- @param callback function(err) Callback when disconnected
function M:disconnect(callback)
  callback = callback or function() end

  if not self._connected then
    callback(nil)
    return
  end

  self._connected = false
  self._closed = true

  if self._transport then
    self._transport:close(callback)
  else
    callback(nil)
  end
end

-- Alias for disconnect
M.close = M.disconnect

return M
