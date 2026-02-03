# Claude Agent SDK for Lua

A Lua port of the Claude Agent SDK, optimized for **Neovim** integration while maintaining compatibility with standalone Lua environments.

## Features

- **One-shot queries** - Simple fire-and-forget API for quick interactions
- **Interactive client** - Bidirectional conversation support with context preservation
- **MCP tools** - Create custom in-process tools using the Model Context Protocol
- **Permission callbacks** - Fine-grained control over tool execution
- **Hooks system** - Intercept and modify tool execution at various stages
- **Full type system** - Comprehensive type definitions for all SDK structures

## Requirements

### Neovim (Recommended)

- Neovim 0.9+ (uses built-in `vim.loop` and `vim.json`)
- Claude Code CLI installed (`npm install -g @anthropic-ai/claude-code`)

### Standalone Lua

- Lua 5.1+ or LuaJIT
- [luv](https://github.com/luvit/luv) for async I/O
- [lua-cjson](https://github.com/mpx/lua-cjson) or [dkjson](https://github.com/LuaDist/dkjson) for JSON
- Claude Code CLI installed

## Installation

### For Neovim (lazy.nvim)

```lua
{
  "afsharalex/claude-agent-sdk-lua",
  config = function()
    -- SDK is ready to use
  end,
}
```

### For Neovim (packer.nvim)

```lua
use "afsharalex/claude-agent-sdk-lua"
```

### Via LuaRocks

```bash
luarocks install claude-agent-sdk
```

### Manual Installation

Clone the repository and add it to your Lua path:

```bash
git clone https://github.com/afsharalex/claude-agent-sdk-lua.git
```

## Quick Start

### One-shot Query

```lua
local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "What is 2 + 2?",
  on_message = function(message)
    if sdk.is_assistant_message(message) then
      print("Claude: " .. sdk.get_text(message))
    end
  end,
  on_done = function(result)
    print("Cost: $" .. (result.total_cost_usd or 0))
  end,
})
```

### Interactive Client

```lua
local sdk = require("claude_agent_sdk")

local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
  allowed_tools = { "Read", "Write" },
  cwd = vim.fn.getcwd(),
}))

client:connect(nil, function(err)
  if err then
    print("Error: " .. tostring(err))
    return
  end

  client:query("Create a hello.txt file", function() end)
end)

client:receive_messages(function(message, err)
  if sdk.is_assistant_message(message) then
    print(sdk.get_text(message))
  elseif sdk.is_result_message(message) then
    client:disconnect()
  end
end)
```

### Custom MCP Tools

```lua
local sdk = require("claude_agent_sdk")

-- Create a calculator tool
local add = sdk.tool("add", "Add two numbers", {
  a = "number",
  b = "number",
})(function(args, callback)
  callback(sdk.text_content(tostring(args.a + args.b)))
end)

-- Create an MCP server
local calculator = sdk.create_sdk_mcp_server("calc", "1.0.0", { add })

-- Use in a query
sdk.query({
  prompt = "What is 15 + 27?",
  options = sdk.ClaudeAgentOptions.new({
    mcp_servers = { calc = calculator },
    allowed_tools = { "mcp__calc__add" },
  }),
  on_message = function(message) end,
  on_done = function(result) end,
})
```

### Permission Callbacks

```lua
local sdk = require("claude_agent_sdk")

local function permission_callback(tool_name, input, context, callback)
  -- Allow read operations
  if tool_name == "Read" or tool_name == "Glob" then
    callback(sdk.PermissionResultAllow.new())
    return
  end

  -- Deny dangerous operations
  if tool_name == "Bash" then
    callback(sdk.PermissionResultDeny.new({
      message = "Bash commands not allowed",
    }))
    return
  end

  -- Prompt user for other tools (in Neovim)
  vim.ui.select({ "Allow", "Deny" }, {
    prompt = "Allow " .. tool_name .. "?",
  }, function(choice)
    if choice == "Allow" then
      callback(sdk.PermissionResultAllow.new())
    else
      callback(sdk.PermissionResultDeny.new({ message = "User denied" }))
    end
  end)
end

sdk.query({
  prompt = "Read the README and summarize it",
  options = sdk.ClaudeAgentOptions.new({
    can_use_tool = permission_callback,
    allowed_tools = { "Read", "Glob", "Bash" },
  }),
  on_message = function(message) end,
  on_done = function(result) end,
})
```

## API Reference

### Main Functions

- `sdk.query(opts)` - Run a one-shot query
- `sdk.ClaudeSDKClient.new(options, transport)` - Create an interactive client

### Type Checking

- `sdk.is_type(value, type_name)` - Check if value is of a specific type
- `sdk.is_assistant_message(msg)` - Check for AssistantMessage
- `sdk.is_result_message(msg)` - Check for ResultMessage
- `sdk.get_text(msg)` - Extract text from AssistantMessage
- `sdk.get_tool_uses(msg)` - Get tool uses from AssistantMessage

### Tool Support

- `sdk.tool(name, description, schema)` - Create a tool decorator
- `sdk.create_sdk_mcp_server(name, version, tools)` - Create an MCP server
- `sdk.text_content(text)` - Create text tool response
- `sdk.error_content(message)` - Create error tool response

### Types

All types from the Python SDK are available:

- **Messages**: `UserMessage`, `AssistantMessage`, `SystemMessage`, `ResultMessage`, `StreamEvent`
- **Content Blocks**: `TextBlock`, `ThinkingBlock`, `ToolUseBlock`, `ToolResultBlock`
- **Permissions**: `PermissionResultAllow`, `PermissionResultDeny`, `ToolPermissionContext`
- **Hooks**: `HookMatcher`, `HookContext`, various hook input/output types
- **Options**: `ClaudeAgentOptions`, `McpSdkServerConfig`, etc.

### Errors

- `ClaudeSDKError` - Base error class
- `CLIConnectionError` - Connection failures
- `CLINotFoundError` - CLI executable not found
- `ProcessError` - Process execution errors
- `CLIJSONDecodeError` - JSON parsing errors
- `MessageParseError` - Message parsing errors

## Examples

See the `examples/` directory for more detailed examples:

- `quick_start.lua` - Basic query usage
- `streaming_client.lua` - Interactive client with multiple turns
- `mcp_tools.lua` - Custom MCP tool creation
- `permission_callback.lua` - Permission control
- `hooks.lua` - Hook system usage

## Testing

Run tests with [busted](https://lunarmodules.github.io/busted/):

```bash
busted spec/unit/
```

## License

MIT License - see LICENSE file for details.

## Credits

Based on the [Claude Code SDK](https://docs.anthropic.com/en/docs/claude-code/sdk) by Anthropic.
