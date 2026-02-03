--- Transport layer for Claude Agent SDK
-- @module claude_agent_sdk._internal.transport

local M = {}

--- Abstract Transport interface
-- Implementations must provide all methods
-- @table Transport
M.Transport = {}
M.Transport.__index = M.Transport

--- Create a new Transport (abstract, should not be called directly)
function M.Transport.new()
  local self = setmetatable({}, M.Transport)
  self._ready = false
  return self
end

--- Connect to the transport
-- @param callback function(err) Callback called when connected
function M.Transport:connect(callback)
  error("Transport:connect() must be implemented by subclass")
end

--- Write data to the transport
-- @param data string Data to write (should be JSON + newline)
-- @param callback function(err) Callback called when write completes
function M.Transport:write(data, callback)
  error("Transport:write() must be implemented by subclass")
end

--- End input (close stdin while keeping stdout open)
-- @param callback function(err) Callback called when input is ended
function M.Transport:end_input(callback)
  error("Transport:end_input() must be implemented by subclass")
end

--- Close the transport
-- @param callback function(err) Callback called when closed
function M.Transport:close(callback)
  error("Transport:close() must be implemented by subclass")
end

--- Check if transport is ready
-- @return boolean
function M.Transport:is_ready()
  return self._ready
end

--- Set callback for receiving messages
-- @param callback function(message, err) Called for each message received
function M.Transport:on_message(callback)
  error("Transport:on_message() must be implemented by subclass")
end

--- Set callback for stderr output
-- @param callback function(data) Called for each stderr chunk
function M.Transport:on_stderr(callback)
  error("Transport:on_stderr() must be implemented by subclass")
end

--- Set callback for process exit
-- @param callback function(code, signal) Called when process exits
function M.Transport:on_exit(callback)
  error("Transport:on_exit() must be implemented by subclass")
end

-- Export subprocess transport
M.SubprocessCLITransport = require("claude_agent_sdk._internal.transport.subprocess")

return M
