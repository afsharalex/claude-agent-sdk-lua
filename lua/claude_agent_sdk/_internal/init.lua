--- Internal modules for Claude Agent SDK
-- @module claude_agent_sdk._internal

local M = {}

-- Lazy load internal modules
local modules = {}

local function lazy_require(name)
  if not modules[name] then
    modules[name] = require("claude_agent_sdk._internal." .. name)
  end
  return modules[name]
end

--- Get the message parser module
function M.get_message_parser()
  return lazy_require("message_parser")
end

--- Get the query handler module
function M.get_query_handler()
  return lazy_require("query_handler")
end

--- Get the transport module
function M.get_transport()
  return lazy_require("transport")
end

return M
