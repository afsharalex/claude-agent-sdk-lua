--- Error types for Claude Agent SDK
-- @module claude_agent_sdk.errors

local M = {}

--- Base error class for all SDK errors
-- @table ClaudeSDKError
-- @field message string The error message
-- @field name string The error type name
M.ClaudeSDKError = {}
M.ClaudeSDKError.__index = M.ClaudeSDKError

--- Create a new ClaudeSDKError
-- @param message string The error message
-- @return ClaudeSDKError
function M.ClaudeSDKError.new(message)
  local self = setmetatable({}, M.ClaudeSDKError)
  self.message = message or "Claude SDK Error"
  self.name = "ClaudeSDKError"
  return self
end

function M.ClaudeSDKError:__tostring()
  return string.format("%s: %s", self.name, self.message)
end

--- Check if an object is an instance of a specific error type
-- @param obj any The object to check
-- @param error_class table The error class to check against
-- @return boolean
function M.is_error(obj, error_class)
  if type(obj) ~= "table" then
    return false
  end
  local mt = getmetatable(obj)
  while mt do
    if mt == error_class then
      return true
    end
    mt = getmetatable(mt)
  end
  return false
end

--- CLI connection error
-- @table CLIConnectionError
M.CLIConnectionError = setmetatable({}, { __index = M.ClaudeSDKError })
M.CLIConnectionError.__index = M.CLIConnectionError

--- Create a new CLIConnectionError
-- @param message string The error message
-- @return CLIConnectionError
function M.CLIConnectionError.new(message)
  local self = setmetatable({}, M.CLIConnectionError)
  self.message = message or "CLI connection error"
  self.name = "CLIConnectionError"
  return self
end

function M.CLIConnectionError:__tostring()
  return string.format("%s: %s", self.name, self.message)
end

--- CLI not found error (subclass of CLIConnectionError)
-- @table CLINotFoundError
-- @field cli_path string|nil The path that was searched
M.CLINotFoundError = setmetatable({}, { __index = M.CLIConnectionError })
M.CLINotFoundError.__index = M.CLINotFoundError

--- Create a new CLINotFoundError
-- @param message string|nil The error message (defaults to standard message)
-- @param cli_path string|nil The path that was searched
-- @return CLINotFoundError
function M.CLINotFoundError.new(message, cli_path)
  local self = setmetatable({}, M.CLINotFoundError)
  self.cli_path = cli_path
  if cli_path then
    self.message = message or string.format("Claude Code not found at %s", cli_path)
  else
    self.message = message or "Claude Code not found. Please install it with: npm install -g @anthropic-ai/claude-code"
  end
  self.name = "CLINotFoundError"
  return self
end

function M.CLINotFoundError:__tostring()
  return string.format("%s: %s", self.name, self.message)
end

--- Process error for non-zero exit codes
-- @table ProcessError
-- @field exit_code number|nil The process exit code
-- @field stderr string|nil The stderr output
M.ProcessError = setmetatable({}, { __index = M.ClaudeSDKError })
M.ProcessError.__index = M.ProcessError

--- Create a new ProcessError
-- @param message string The error message
-- @param exit_code number|nil The process exit code
-- @param stderr string|nil The stderr output
-- @return ProcessError
function M.ProcessError.new(message, exit_code, stderr)
  local self = setmetatable({}, M.ProcessError)
  self.message = message or "Process error"
  self.exit_code = exit_code
  self.stderr = stderr
  self.name = "ProcessError"
  return self
end

function M.ProcessError:__tostring()
  local parts = { string.format("%s: %s", self.name, self.message) }
  if self.exit_code then
    table.insert(parts, string.format(" (exit code: %d)", self.exit_code))
  end
  if self.stderr and #self.stderr > 0 then
    table.insert(parts, string.format("\nstderr: %s", self.stderr))
  end
  return table.concat(parts)
end

--- JSON decode error from CLI output
-- @table CLIJSONDecodeError
-- @field line string The line that failed to parse
-- @field original_error any The original error
M.CLIJSONDecodeError = setmetatable({}, { __index = M.ClaudeSDKError })
M.CLIJSONDecodeError.__index = M.CLIJSONDecodeError

--- Create a new CLIJSONDecodeError
-- @param line string The line that failed to parse
-- @param original_error any The original error
-- @return CLIJSONDecodeError
function M.CLIJSONDecodeError.new(line, original_error)
  local self = setmetatable({}, M.CLIJSONDecodeError)
  self.line = line
  self.original_error = original_error
  self.message = string.format("Failed to decode JSON: %s", tostring(original_error))
  self.name = "CLIJSONDecodeError"
  return self
end

function M.CLIJSONDecodeError:__tostring()
  return string.format("%s: %s\nLine: %s", self.name, self.message, self.line)
end

--- Message parse error
-- @table MessageParseError
-- @field data table|nil The data that failed to parse
M.MessageParseError = setmetatable({}, { __index = M.ClaudeSDKError })
M.MessageParseError.__index = M.MessageParseError

--- Create a new MessageParseError
-- @param message string The error message
-- @param data table|nil The data that failed to parse
-- @return MessageParseError
function M.MessageParseError.new(message, data)
  local self = setmetatable({}, M.MessageParseError)
  self.message = message or "Failed to parse message"
  self.data = data
  self.name = "MessageParseError"
  return self
end

function M.MessageParseError:__tostring()
  local result = string.format("%s: %s", self.name, self.message)
  if self.data then
    -- Use vim.inspect if available, otherwise basic serialization
    local inspect = vim and vim.inspect or function(t)
      return tostring(t)
    end
    result = result .. "\nData: " .. inspect(self.data)
  end
  return result
end

return M
