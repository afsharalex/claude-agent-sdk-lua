--- MCP Tool support for Claude Agent SDK
-- Provides tool() decorator and SDK MCP server creation
-- @module claude_agent_sdk.tool

local types = require("claude_agent_sdk.types")

local M = {}

--- SDK MCP Tool definition
-- @table SdkMcpTool
-- @field name string Tool name
-- @field description string Tool description
-- @field input_schema table JSON Schema for input
-- @field handler function Tool handler function
M.SdkMcpTool = {}
M.SdkMcpTool.__index = M.SdkMcpTool
M.SdkMcpTool.__type = "SdkMcpTool"

--- Create a new SdkMcpTool
-- @param opts table Tool options
-- @param opts.name string Tool name
-- @param opts.description string Tool description
-- @param opts.input_schema table|type Input schema (JSON Schema or simple type map)
-- @param opts.handler function Tool handler
-- @return SdkMcpTool
function M.SdkMcpTool.new(opts)
  local self = setmetatable({}, M.SdkMcpTool)
  self.name = opts.name
  self.description = opts.description
  self.input_schema = M.convert_to_json_schema(opts.input_schema)
  self.handler = opts.handler
  return self
end

--- Convert simple type hints to JSON Schema
-- @param schema table|nil Simple type map or JSON Schema
-- @return table JSON Schema
function M.convert_to_json_schema(schema)
  if not schema then
    return { type = "object", properties = {} }
  end

  -- Check if already a JSON Schema
  if schema.type or schema.properties or schema.items then
    return schema
  end

  -- Convert simple type map to JSON Schema
  local properties = {}
  local required = {}

  for name, type_hint in pairs(schema) do
    local prop_schema = M.convert_type_hint(type_hint)
    properties[name] = prop_schema

    -- Assume all properties are required unless marked optional
    if not name:match("^_") then  -- Convention: _prefix for optional
      table.insert(required, name)
    end
  end

  return {
    type = "object",
    properties = properties,
    required = #required > 0 and required or nil,
  }
end

--- Convert a single type hint to JSON Schema property
-- @param hint any Type hint (string, table, or Lua type name)
-- @return table JSON Schema property
function M.convert_type_hint(hint)
  if type(hint) == "string" then
    -- String type names
    local type_map = {
      string = { type = "string" },
      number = { type = "number" },
      integer = { type = "integer" },
      boolean = { type = "boolean" },
      table = { type = "object" },
      array = { type = "array" },
      any = {},
      float = { type = "number" },
      int = { type = "integer" },
      bool = { type = "boolean" },
    }

    return type_map[hint] or { type = hint }
  elseif type(hint) == "table" then
    -- Table could be a nested schema or array definition
    if hint.type then
      -- Already a schema
      return hint
    elseif hint[1] then
      -- Array type: {"string"} means array of strings
      return {
        type = "array",
        items = M.convert_type_hint(hint[1]),
      }
    else
      -- Nested object
      return M.convert_to_json_schema(hint)
    end
  else
    return { type = "string" }
  end
end

--- Create a tool decorator (returns a function that wraps the handler)
-- @param name string Tool name
-- @param description string Tool description
-- @param input_schema table|nil Input schema
-- @return function Decorator function that takes a handler and returns SdkMcpTool
--
-- @usage
-- local add = tool("add", "Add two numbers", { a = "number", b = "number" })(
--   function(args, callback)
--     callback({ content = {{ type = "text", text = tostring(args.a + args.b) }}})
--   end
-- )
function M.tool(name, description, input_schema)
  return function(handler)
    return M.SdkMcpTool.new({
      name = name,
      description = description,
      input_schema = input_schema,
      handler = handler,
    })
  end
end

--- SDK MCP Server
-- In-process MCP server for tools that run in the SDK process
-- @table SdkMcpServer
M.SdkMcpServer = {}
M.SdkMcpServer.__index = M.SdkMcpServer
M.SdkMcpServer.__type = "SdkMcpServer"

--- Create a new SdkMcpServer
-- @param opts table Server options
-- @param opts.name string Server name
-- @param opts.version string Server version (default "1.0.0")
-- @param opts.tools table|nil List of SdkMcpTool
-- @return SdkMcpServer
function M.SdkMcpServer.new(opts)
  local self = setmetatable({}, M.SdkMcpServer)
  self.name = opts.name
  self.version = opts.version or "1.0.0"
  self.tools = opts.tools or {}
  return self
end

--- Add a tool to the server
-- @param tool SdkMcpTool The tool to add
function M.SdkMcpServer:add_tool(tool)
  table.insert(self.tools, tool)
end

--- Get tool by name
-- @param name string Tool name
-- @return SdkMcpTool|nil
function M.SdkMcpServer:get_tool(name)
  for _, tool in ipairs(self.tools) do
    if tool.name == name then
      return tool
    end
  end
  return nil
end

--- Create an SDK MCP server configuration
-- Returns a McpSdkServerConfig that can be used in ClaudeAgentOptions.mcp_servers
-- @param name string Server name
-- @param version string|nil Server version (default "1.0.0")
-- @param tools table|nil List of SdkMcpTool
-- @return McpSdkServerConfig
--
-- @usage
-- local calc = create_sdk_mcp_server("calc", "1.0.0", { add_tool, multiply_tool })
-- local options = ClaudeAgentOptions.new({
--   mcp_servers = { calc = calc },
--   allowed_tools = { "mcp__calc__add", "mcp__calc__multiply" },
-- })
function M.create_sdk_mcp_server(name, version, tools)
  -- Handle case where version is actually tools (2-arg form)
  if type(version) == "table" then
    tools = version
    version = "1.0.0"
  end

  local server = M.SdkMcpServer.new({
    name = name,
    version = version or "1.0.0",
    tools = tools or {},
  })

  return types.McpSdkServerConfig.new({
    type = "sdk",
    name = name,
    instance = server,
  })
end

--- Convenience function to create a tool with sync handler
-- @param name string Tool name
-- @param description string Tool description
-- @param input_schema table|nil Input schema
-- @param handler function Sync handler: function(args) -> result
-- @return SdkMcpTool
function M.create_tool(name, description, input_schema, handler)
  return M.SdkMcpTool.new({
    name = name,
    description = description,
    input_schema = input_schema,
    handler = handler,
  })
end

--- Create a text content response (helper for tool handlers)
-- @param text string The text content
-- @return table Tool result content
function M.text_content(text)
  return {
    content = {
      { type = "text", text = text },
    },
  }
end

--- Create an error content response (helper for tool handlers)
-- @param message string The error message
-- @return table Tool result content with isError flag
function M.error_content(message)
  return {
    content = {
      { type = "text", text = message },
    },
    isError = true,
  }
end

--- Create an image content response (helper for tool handlers)
-- @param data string Base64-encoded image data
-- @param mime_type string MIME type (e.g., "image/png")
-- @return table Tool result content
function M.image_content(data, mime_type)
  return {
    content = {
      {
        type = "image",
        data = data,
        mimeType = mime_type,
      },
    },
  }
end

return M
