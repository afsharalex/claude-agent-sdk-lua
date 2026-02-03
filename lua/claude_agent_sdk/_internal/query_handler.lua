--- Query handler for Claude Agent SDK
-- Implements bidirectional control protocol with Claude Code CLI
-- @module claude_agent_sdk._internal.query_handler

local types = require("claude_agent_sdk.types")
local errors = require("claude_agent_sdk.errors")
local message_parser = require("claude_agent_sdk._internal.message_parser")

local M = {}
M.__index = M

-- Get random hex bytes for request IDs
local function random_hex(n)
  local chars = "0123456789abcdef"
  local result = {}
  for _ = 1, n * 2 do
    local idx = math.random(1, 16)
    table.insert(result, chars:sub(idx, idx))
  end
  return table.concat(result)
end

-- Initialize random seed
math.randomseed(os.time())

--- Create a new QueryHandler
-- @param opts table Options
-- @param opts.transport Transport The transport to use
-- @param opts.is_streaming boolean Whether in streaming mode
-- @param opts.can_use_tool function|nil Permission callback
-- @param opts.hooks table|nil Hook configuration
-- @param opts.sdk_mcp_servers table|nil SDK MCP servers
-- @param opts.initialize_timeout number Timeout for initialization (default 60)
-- @return QueryHandler
function M.new(opts)
  local self = setmetatable({}, M)

  self.transport = opts.transport
  self.is_streaming = opts.is_streaming or false
  self.can_use_tool = opts.can_use_tool
  self.hooks = opts.hooks
  self.sdk_mcp_servers = opts.sdk_mcp_servers or {}
  self.initialize_timeout = opts.initialize_timeout or 60

  -- Request tracking
  self._request_counter = 0
  self._pending_requests = {}  -- request_id -> {callback, timer}

  -- Hook callbacks (callback_id -> callback function)
  self._hook_callbacks = {}

  -- Message queue for received messages
  self._message_queue = {}
  self._message_callback = nil

  -- State
  self._initialized = false
  self._server_info = nil

  return self
end

--- Generate a unique request ID
-- @return string
function M:_generate_request_id()
  self._request_counter = self._request_counter + 1
  return string.format("req_%d_%s", self._request_counter, random_hex(4))
end

--- Send a control request and wait for response
-- @param request table The request to send
-- @param timeout number|nil Timeout in seconds (default 60)
-- @param callback function(response, err) Callback with response or error
function M:_send_control_request(request, timeout, callback)
  timeout = timeout or 60

  local request_id = self:_generate_request_id()

  local control_msg = {
    type = "control_request",
    request_id = request_id,
    request = request,
  }

  -- Set up timeout timer
  local uv = vim and vim.loop or require("luv")
  local timer = uv.new_timer()
  local responded = false

  self._pending_requests[request_id] = {
    callback = function(response, err)
      if responded then return end
      responded = true
      timer:stop()
      timer:close()
      self._pending_requests[request_id] = nil
      callback(response, err)
    end,
    timer = timer,
  }

  timer:start(timeout * 1000, 0, function()
    if responded then return end
    responded = true
    self._pending_requests[request_id] = nil
    timer:close()

    local err = errors.ClaudeSDKError.new(
      string.format("Control request timed out after %d seconds", timeout)
    )
    if vim and vim.schedule then
      vim.schedule(function()
        callback(nil, err)
      end)
    else
      callback(nil, err)
    end
  end)

  -- Send the request
  local json_str = message_parser.encode(control_msg) .. "\n"
  self.transport:write(json_str, function(err)
    if err and not responded then
      responded = true
      timer:stop()
      timer:close()
      self._pending_requests[request_id] = nil
      callback(nil, err)
    end
  end)
end

--- Handle incoming control response
-- @param response table The control response
function M:_handle_control_response(response)
  local request_id = response.response and response.response.request_id
  if not request_id then
    return
  end

  local pending = self._pending_requests[request_id]
  if not pending then
    return
  end

  local inner = response.response
  if inner.subtype == "success" then
    pending.callback(inner.response, nil)
  elseif inner.subtype == "error" then
    local err = errors.ClaudeSDKError.new(inner.error or "Unknown error")
    pending.callback(nil, err)
  end
end

--- Handle incoming control request from CLI
-- @param request table The control request
function M:_handle_control_request(request)
  local request_id = request.request_id
  local inner = request.request

  local function send_response(response, is_error)
    local control_response = {
      type = "control_response",
      response = is_error and {
        subtype = "error",
        request_id = request_id,
        error = response,
      } or {
        subtype = "success",
        request_id = request_id,
        response = response,
      },
    }

    local json_str = message_parser.encode(control_response) .. "\n"
    self.transport:write(json_str, function() end)
  end

  if inner.subtype == "can_use_tool" then
    self:_handle_permission_request(inner, send_response)
  elseif inner.subtype == "hook_callback" then
    self:_handle_hook_callback(inner, send_response)
  elseif inner.subtype == "mcp_message" then
    self:_handle_mcp_message(inner, send_response)
  else
    send_response("Unknown control request subtype: " .. tostring(inner.subtype), true)
  end
end

--- Handle permission request
-- @param request table The permission request
-- @param send_response function Response sender
function M:_handle_permission_request(request, send_response)
  if not self.can_use_tool then
    -- No permission callback, allow by default
    send_response({ behavior = "allow" }, false)
    return
  end

  -- Build context
  local context = types.ToolPermissionContext.new({
    suggestions = request.permission_suggestions or {},
  })

  -- Call permission callback
  local tool_name = request.tool_name
  local input = request.input or {}

  -- Call the callback (may be sync or async via callback)
  local function handle_result(result)
    if not result then
      send_response({ behavior = "allow" }, false)
      return
    end

    local response = { behavior = result.behavior }

    if result.behavior == "allow" then
      if result.updated_input then
        response.updated_input = result.updated_input
      end
      if result.updated_permissions then
        response.updated_permissions = {}
        for _, update in ipairs(result.updated_permissions) do
          if update.to_dict then
            table.insert(response.updated_permissions, update:to_dict())
          else
            table.insert(response.updated_permissions, update)
          end
        end
      end
    elseif result.behavior == "deny" then
      response.message = result.message or ""
      response.interrupt = result.interrupt or false
    end

    send_response(response, false)
  end

  -- Check if callback accepts a callback parameter (async style)
  local info = debug.getinfo(self.can_use_tool, "u")
  if info.nparams >= 4 then
    -- Async style: can_use_tool(tool_name, input, context, callback)
    self.can_use_tool(tool_name, input, context, handle_result)
  else
    -- Sync style: result = can_use_tool(tool_name, input, context)
    local ok, result = pcall(self.can_use_tool, tool_name, input, context)
    if ok then
      handle_result(result)
    else
      send_response("Permission callback error: " .. tostring(result), true)
    end
  end
end

--- Handle hook callback
-- @param request table The hook callback request
-- @param send_response function Response sender
function M:_handle_hook_callback(request, send_response)
  local callback_id = request.callback_id
  local callback = self._hook_callbacks[callback_id]

  if not callback then
    send_response("Unknown hook callback: " .. tostring(callback_id), true)
    return
  end

  -- Parse hook input
  local hook_input = message_parser.parse_hook_input(request.input)
  local tool_use_id = request.tool_use_id
  local context = types.HookContext.new()

  -- Call the hook callback
  local function handle_result(result)
    if not result then
      result = {}
    end

    -- Convert Lua-safe names to CLI names
    local response = {}
    for k, v in pairs(result) do
      if k == "continue_" then
        response["continue"] = v
      elseif k == "async_" then
        response["async"] = v
      else
        response[k] = v
      end
    end

    send_response(response, false)
  end

  -- Check if callback accepts a callback parameter (async style)
  local info = debug.getinfo(callback, "u")
  if info.nparams >= 4 then
    -- Async style: callback(input, tool_use_id, context, done)
    callback(hook_input, tool_use_id, context, handle_result)
  else
    -- Sync style: result = callback(input, tool_use_id, context)
    local ok, result = pcall(callback, hook_input, tool_use_id, context)
    if ok then
      handle_result(result)
    else
      send_response("Hook callback error: " .. tostring(result), true)
    end
  end
end

--- Handle MCP message for SDK MCP server
-- @param request table The MCP message request
-- @param send_response function Response sender
function M:_handle_mcp_message(request, send_response)
  local server_name = request.server_name
  local message = request.message

  local server = self.sdk_mcp_servers[server_name]
  if not server then
    send_response({
      jsonrpc = "2.0",
      id = message.id,
      error = {
        code = -32601,
        message = "Unknown SDK MCP server: " .. tostring(server_name),
      },
    }, false)
    return
  end

  -- Route JSONRPC message to server
  local method = message.method
  local params = message.params or {}

  if method == "initialize" then
    -- Return server info
    send_response({
      jsonrpc = "2.0",
      id = message.id,
      result = {
        protocolVersion = "2024-11-05",
        serverInfo = {
          name = server.name,
          version = server.version or "1.0.0",
        },
        capabilities = {
          tools = server.tools and #server.tools > 0 and {} or nil,
        },
      },
    }, false)
  elseif method == "tools/list" then
    -- Return tool list
    local tools = {}
    if server.tools then
      for _, tool in ipairs(server.tools) do
        table.insert(tools, {
          name = tool.name,
          description = tool.description,
          inputSchema = tool.input_schema,
        })
      end
    end
    send_response({
      jsonrpc = "2.0",
      id = message.id,
      result = { tools = tools },
    }, false)
  elseif method == "tools/call" then
    -- Call tool
    local tool_name = params.name
    local arguments = params.arguments or {}

    -- Find tool
    local tool = nil
    if server.tools then
      for _, t in ipairs(server.tools) do
        if t.name == tool_name then
          tool = t
          break
        end
      end
    end

    if not tool then
      send_response({
        jsonrpc = "2.0",
        id = message.id,
        error = {
          code = -32601,
          message = "Unknown tool: " .. tostring(tool_name),
        },
      }, false)
      return
    end

    -- Call tool handler
    local function handle_result(result)
      send_response({
        jsonrpc = "2.0",
        id = message.id,
        result = result,
      }, false)
    end

    local function handle_error(err)
      send_response({
        jsonrpc = "2.0",
        id = message.id,
        error = {
          code = -32603,
          message = tostring(err),
        },
      }, false)
    end

    -- Check if handler accepts a callback parameter (async style)
    local info = debug.getinfo(tool.handler, "u")
    if info.nparams >= 2 then
      -- Async style: handler(args, callback)
      tool.handler(arguments, function(result, err)
        if err then
          handle_error(err)
        else
          handle_result(result)
        end
      end)
    else
      -- Sync style: result = handler(args)
      local ok, result = pcall(tool.handler, arguments)
      if ok then
        handle_result(result)
      else
        handle_error(result)
      end
    end
  else
    -- Unknown method
    send_response({
      jsonrpc = "2.0",
      id = message.id,
      error = {
        code = -32601,
        message = "Unknown method: " .. tostring(method),
      },
    }, false)
  end
end

--- Process an incoming message from transport
-- @param data table Parsed JSON message
function M:_process_message(data)
  if not data then
    return
  end

  local msg_type = data.type

  if msg_type == "control_response" then
    self:_handle_control_response(data)
  elseif msg_type == "control_request" then
    self:_handle_control_request(data)
  else
    -- Regular SDK message - parse and queue
    local message = message_parser.parse_message(data)
    if self._message_callback then
      self._message_callback(message, nil)
    else
      table.insert(self._message_queue, message)
    end
  end
end

--- Register hook callbacks for initialization
-- @return table Hooks configuration for CLI
function M:_prepare_hooks()
  if not self.hooks then
    return nil
  end

  local prepared = {}
  local callback_counter = 0

  for event, matchers in pairs(self.hooks) do
    prepared[event] = {}

    for _, matcher in ipairs(matchers) do
      local prepared_matcher = {
        matcher = matcher.matcher,
        timeout = matcher.timeout,
        hooks = {},
      }

      -- Register each hook callback
      if matcher.hooks then
        for _, hook in ipairs(matcher.hooks) do
          local callback_id = "hook_" .. callback_counter
          callback_counter = callback_counter + 1

          self._hook_callbacks[callback_id] = hook
          table.insert(prepared_matcher.hooks, callback_id)
        end
      end

      table.insert(prepared[event], prepared_matcher)
    end
  end

  return prepared
end

--- Initialize the query handler (send initialize control request)
-- @param callback function(err) Callback when initialization completes
function M:initialize(callback)
  callback = callback or function() end

  if self._initialized then
    callback(nil)
    return
  end

  if not self.is_streaming then
    -- Non-streaming mode doesn't need initialization
    self._initialized = true
    callback(nil)
    return
  end

  -- Prepare hooks
  local hooks_config = self:_prepare_hooks()

  local request = {
    subtype = "initialize",
    hooks = hooks_config,
  }

  self:_send_control_request(request, self.initialize_timeout, function(response, err)
    if err then
      callback(err)
      return
    end

    self._initialized = true
    self._server_info = response
    callback(nil)
  end)
end

--- Set message callback for receiving messages
-- @param callback function(message, err) Called for each message
function M:set_message_callback(callback)
  self._message_callback = callback

  -- Drain any queued messages
  while #self._message_queue > 0 do
    local msg = table.remove(self._message_queue, 1)
    callback(msg, nil)
  end
end

--- Send an interrupt request
-- @param callback function(err) Callback when interrupt completes
function M:interrupt(callback)
  callback = callback or function() end

  local request = { subtype = "interrupt" }
  self:_send_control_request(request, 60, function(_, err)
    callback(err)
  end)
end

--- Set permission mode
-- @param mode string The permission mode
-- @param callback function(err) Callback when mode is set
function M:set_permission_mode(mode, callback)
  callback = callback or function() end

  local request = {
    subtype = "set_permission_mode",
    mode = mode,
  }
  self:_send_control_request(request, 60, function(_, err)
    callback(err)
  end)
end

--- Set model
-- @param model string|nil The model to use
-- @param callback function(err) Callback when model is set
function M:set_model(model, callback)
  callback = callback or function() end

  local request = {
    subtype = "set_model",
    model = model,
  }
  self:_send_control_request(request, 60, function(_, err)
    callback(err)
  end)
end

--- Rewind files to a previous message
-- @param user_message_id string The message ID to rewind to
-- @param callback function(err) Callback when rewind completes
function M:rewind_files(user_message_id, callback)
  callback = callback or function() end

  local request = {
    subtype = "rewind_files",
    user_message_id = user_message_id,
  }
  self:_send_control_request(request, 60, function(_, err)
    callback(err)
  end)
end

--- Get MCP status
-- @param callback function(status, err) Callback with MCP status
function M:get_mcp_status(callback)
  local request = { subtype = "get_mcp_status" }
  self:_send_control_request(request, 60, callback)
end

--- Get server info from initialization
-- @return table|nil Server info if initialized
function M:get_server_info()
  return self._server_info
end

--- Send a user message
-- @param message string|table The message to send
-- @param session_id string|nil Session ID (default "default")
-- @param callback function(err) Callback when message is sent
function M:send_message(message, session_id, callback)
  -- Handle optional session_id argument
  if type(session_id) == "function" then
    callback = session_id
    session_id = "default"
  end
  callback = callback or function() end
  session_id = session_id or "default"

  local msg
  if type(message) == "string" then
    -- Format message according to CLI streaming protocol
    msg = {
      type = "user",
      message = {
        role = "user",
        content = message,
      },
      parent_tool_use_id = vim.NIL,  -- JSON null
      session_id = session_id,
    }
  elseif type(message) == "table" then
    -- If it's already a structured message, ensure proper format
    if message.message then
      -- Already has nested message structure
      msg = message
      if not msg.session_id then
        msg.session_id = session_id
      end
      if msg.parent_tool_use_id == nil then
        msg.parent_tool_use_id = vim.NIL
      end
    else
      -- Legacy format - wrap content in message object
      msg = {
        type = message.type or "user",
        message = {
          role = "user",
          content = message.content,
        },
        parent_tool_use_id = message.parent_tool_use_id or vim.NIL,
        session_id = message.session_id or session_id,
      }
    end
  end

  local json_str = message_parser.encode(msg) .. "\n"
  self.transport:write(json_str, callback)
end

--- Start receiving messages from transport
function M:start()
  self.transport:on_message(function(data, err)
    if err then
      if self._message_callback then
        self._message_callback(nil, err)
      end
      return
    end

    if data then
      self:_process_message(data)
    end
  end)
end

return M
