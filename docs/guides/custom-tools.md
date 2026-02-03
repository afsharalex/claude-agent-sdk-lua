# Custom MCP Tools Guide

This guide explains how to create custom tools that Claude can use during conversations using the Model Context Protocol (MCP).

## Overview

MCP tools let you extend Claude's capabilities by providing custom functions that run in your Lua process. Claude can invoke these tools to perform operations like calculations, API calls, or system interactions.

## Creating a Simple Tool

### Using the tool() Decorator

```lua
local sdk = require("claude_agent_sdk")

-- Create a tool using the decorator pattern
local greet = sdk.tool(
  "greet",                    -- Tool name
  "Greet a person by name",   -- Description
  { name = "string" }         -- Input schema
)(function(args, callback)
  -- Handler function
  callback(sdk.text_content("Hello, " .. args.name .. "!"))
end)
```

### Using create_tool()

```lua
local greet = sdk.create_tool(
  "greet",
  "Greet a person by name",
  { name = "string" },
  function(args, callback)
    callback(sdk.text_content("Hello, " .. args.name .. "!"))
  end
)
```

## Input Schemas

### Simple Type Map

The SDK converts simple type maps to JSON Schema:

```lua
{
  name = "string",      -- string type
  count = "number",     -- number type
  enabled = "boolean",  -- boolean type
  items = "array",      -- array type
  config = "table",     -- object type
}
```

### JSON Schema

For complex schemas, use JSON Schema directly:

```lua
{
  type = "object",
  properties = {
    name = { type = "string", minLength = 1 },
    age = { type = "integer", minimum = 0 },
    tags = {
      type = "array",
      items = { type = "string" }
    },
  },
  required = { "name" },
}
```

### Array Types

Shorthand for arrays:

```lua
{
  names = { "string" },  -- array of strings
  numbers = { "number" }, -- array of numbers
}
```

### Optional Parameters

Prefix with underscore for optional (convention):

```lua
{
  required_param = "string",
  _optional_param = "string",  -- Won't be in 'required' array
}
```

## Response Helpers

### Text Response

```lua
callback(sdk.text_content("Operation completed successfully"))
```

### Error Response

```lua
callback(sdk.error_content("Invalid input: missing required field"))
```

### Image Response

```lua
local base64_data = -- ... base64-encoded image
callback(sdk.image_content(base64_data, "image/png"))
```

### Custom Response

```lua
callback({
  content = {
    { type = "text", text = "First part" },
    { type = "text", text = "Second part" },
  },
})
```

## Creating an MCP Server

Bundle tools into a server:

```lua
local sdk = require("claude_agent_sdk")

-- Create tools
local add = sdk.tool("add", "Add two numbers", {
  a = "number",
  b = "number",
})(function(args, callback)
  callback(sdk.text_content(tostring(args.a + args.b)))
end)

local multiply = sdk.tool("multiply", "Multiply two numbers", {
  a = "number",
  b = "number",
})(function(args, callback)
  callback(sdk.text_content(tostring(args.a * args.b)))
end)

-- Create server
local calculator = sdk.create_sdk_mcp_server("calculator", "1.0.0", {
  add,
  multiply,
})

-- Or without version (defaults to "1.0.0")
local calculator = sdk.create_sdk_mcp_server("calculator", { add, multiply })
```

## Using Tools in Queries

```lua
sdk.query({
  prompt = "Calculate 15 + 27",

  options = sdk.ClaudeAgentOptions.new({
    -- Register the MCP server
    mcp_servers = {
      calculator = calculator,
    },
    -- Allow the tools (format: mcp__<server>__<tool>)
    allowed_tools = {
      "mcp__calculator__add",
      "mcp__calculator__multiply",
    },
  }),

  on_message = function(message)
    if sdk.is_assistant_message(message) then
      print(sdk.get_text(message))
    end
  end,

  on_done = function(result)
    print("Done!")
  end,
})
```

## Async Tool Handlers

For operations that take time:

```lua
local fetch_url = sdk.tool("fetch_url", "Fetch content from a URL", {
  url = "string",
})(function(args, callback)
  -- Use luv for async HTTP (simplified example)
  local http = require("socket.http")

  -- In real code, make this async
  local body, code = http.request(args.url)

  if code == 200 then
    callback(sdk.text_content(body))
  else
    callback(sdk.error_content("Failed to fetch: " .. tostring(code)))
  end
end)
```

## Tool with Side Effects

```lua
local write_file = sdk.tool("write_note", "Write a note to a file", {
  filename = "string",
  content = "string",
})(function(args, callback)
  local file = io.open("/tmp/notes/" .. args.filename, "w")
  if file then
    file:write(args.content)
    file:close()
    callback(sdk.text_content("Note saved to " .. args.filename))
  else
    callback(sdk.error_content("Failed to write file"))
  end
end)
```

## Complete Example: Weather Tool

```lua
local sdk = require("claude_agent_sdk")

-- Mock weather data (in real app, call an API)
local weather_data = {
  ["New York"] = { temp = 72, condition = "Sunny" },
  ["London"] = { temp = 58, condition = "Cloudy" },
  ["Tokyo"] = { temp = 68, condition = "Partly Cloudy" },
}

local get_weather = sdk.tool(
  "get_weather",
  "Get current weather for a city",
  {
    city = {
      type = "string",
      description = "City name",
    },
    units = {
      type = "string",
      enum = { "fahrenheit", "celsius" },
      description = "Temperature units (default: fahrenheit)",
    },
  }
)(function(args, callback)
  local city = args.city
  local units = args.units or "fahrenheit"

  local data = weather_data[city]
  if not data then
    callback(sdk.error_content("Unknown city: " .. city))
    return
  end

  local temp = data.temp
  if units == "celsius" then
    temp = math.floor((temp - 32) * 5 / 9)
  end

  callback(sdk.text_content(string.format(
    "%s: %d°%s, %s",
    city,
    temp,
    units == "celsius" and "C" or "F",
    data.condition
  )))
end)

local weather_server = sdk.create_sdk_mcp_server("weather", { get_weather })

-- Use it
sdk.query({
  prompt = "What's the weather in Tokyo in celsius?",
  options = sdk.ClaudeAgentOptions.new({
    mcp_servers = { weather = weather_server },
    allowed_tools = { "mcp__weather__get_weather" },
  }),
  on_message = function(msg)
    if sdk.is_assistant_message(msg) then
      print(sdk.get_text(msg))
    end
  end,
  on_done = function() end,
})
```

## Server Management

### Adding Tools Dynamically

```lua
local server = sdk.SdkMcpServer.new({
  name = "dynamic",
  version = "1.0.0",
})

-- Add tools later
server:add_tool(sdk.create_tool("tool1", "...", {}, handler1))
server:add_tool(sdk.create_tool("tool2", "...", {}, handler2))

-- Create config from server
local config = sdk.McpSdkServerConfig.new({
  type = "sdk",
  name = "dynamic",
  instance = server,
})
```

### Getting Tools

```lua
local tool = server:get_tool("tool1")
if tool then
  print("Found: " .. tool.name)
end
```

## External MCP Servers

Connect to external MCP servers (stdio, HTTP, SSE):

```lua
-- Stdio server
local stdio_server = sdk.McpStdioServerConfig.new({
  command = "npx",
  args = { "-y", "@modelcontextprotocol/server-filesystem", "/tmp" },
})

-- HTTP server
local http_server = sdk.McpHttpServerConfig.new({
  url = "http://localhost:3000/mcp",
  headers = { ["Authorization"] = "Bearer token" },
})

-- Use in options
sdk.query({
  options = sdk.ClaudeAgentOptions.new({
    mcp_servers = {
      filesystem = stdio_server,
      api = http_server,
    },
    allowed_tools = { "mcp__filesystem__*", "mcp__api__*" },
  }),
  -- ...
})
```

## Best Practices

1. **Clear descriptions** - Help Claude understand when to use each tool
2. **Validate input** - Check arguments before processing
3. **Handle errors gracefully** - Use `error_content()` for failures
4. **Keep tools focused** - Each tool should do one thing well
5. **Use async for I/O** - Don't block the event loop
6. **Document schemas** - Add descriptions to schema properties
