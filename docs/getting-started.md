# Getting Started with Claude Agent SDK for Lua

This tutorial walks you through your first interactions with the Claude Agent SDK for Lua. By the end, you'll be able to run queries, use the interactive client, and understand the SDK's core concepts.

## Prerequisites

Before starting, ensure you have:

1. **Claude Code CLI** installed:
   ```bash
   npm install -g @anthropic-ai/claude-code
   ```

2. **Lua runtime** (one of):
   - **Neovim 0.9+** (recommended) - includes all dependencies
   - **Standalone Lua 5.1+** with [luv](https://github.com/luvit/luv) and [lua-cjson](https://github.com/mpx/lua-cjson)

3. **Authentication** - Run `claude` once to authenticate with your Anthropic account

## Installation

### Neovim (lazy.nvim)

```lua
{
  "afsharalex/claude-agent-sdk-lua",
}
```

### Neovim (packer.nvim)

```lua
use "afsharalex/claude-agent-sdk-lua"
```

### LuaRocks

```bash
luarocks install claude-agent-sdk
```

### Manual

```bash
git clone https://github.com/afsharalex/claude-agent-sdk-lua.git
# Add lua/ to your package.path
```

## Step 1: Your First Query

The simplest way to use the SDK is with a one-shot query. Create a file `first_query.lua`:

```lua
-- Add SDK to path if installed manually
package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "What is the capital of France?",

  on_message = function(message)
    -- Check if this is Claude's response
    if sdk.is_assistant_message(message) then
      print("Claude: " .. sdk.get_text(message))
    end
  end,

  on_done = function(result)
    print(string.format("Done! Cost: $%.6f", result.total_cost_usd or 0))
  end,
})

-- Run the event loop (not needed in Neovim)
if not vim then
  require("luv").run()
end
```

Run it:

```bash
# Standalone Lua
lua first_query.lua

# Or in Neovim
:luafile first_query.lua
```

## Step 2: Understanding Messages

The SDK uses a typed message system. Here are the key message types:

| Type | Description | Check Function |
|------|-------------|----------------|
| `AssistantMessage` | Claude's responses | `sdk.is_assistant_message(msg)` |
| `UserMessage` | User inputs | `sdk.is_user_message(msg)` |
| `SystemMessage` | Status updates | `sdk.is_system_message(msg)` |
| `ResultMessage` | Query completion | `sdk.is_result_message(msg)` |

Extract content from messages:

```lua
on_message = function(message)
  if sdk.is_assistant_message(message) then
    -- Get all text content
    local text = sdk.get_text(message)

    -- Get any tool uses
    local tools = sdk.get_tool_uses(message)
    for _, tool in ipairs(tools) do
      print("Used tool: " .. tool.name)
    end
  end
end
```

## Step 3: Configuring Options

Control Claude's behavior with `ClaudeAgentOptions`:

```lua
local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "List the Lua files in this directory",

  options = sdk.ClaudeAgentOptions.new({
    -- Specify which tools Claude can use
    allowed_tools = { "Glob", "Read" },

    -- Set working directory
    cwd = vim and vim.fn.getcwd() or os.getenv("PWD"),

    -- Limit conversation turns
    max_turns = 3,

    -- Permission mode: "default", "acceptEdits", "plan", "bypassPermissions"
    permission_mode = "default",
  }),

  on_message = function(message) end,
  on_done = function(result) end,
})
```

## Step 4: Interactive Client

For multi-turn conversations, use `ClaudeSDKClient`:

```lua
local sdk = require("claude_agent_sdk")

-- Create the client
local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
  allowed_tools = { "Read", "Glob" },
}))

-- Handle incoming messages
client:on_message(function(message)
  if sdk.is_assistant_message(message) then
    print("Claude: " .. sdk.get_text(message))
  elseif sdk.is_result_message(message) then
    print("Turn complete!")
  end
end)

-- Handle errors
client:on_error(function(err)
  print("Error: " .. tostring(err))
end)

-- Connect and start conversation
client:connect("Hello! What files are in this directory?", function(err)
  if err then
    print("Failed to connect: " .. tostring(err))
    return
  end
  print("Connected!")
end)

-- Send follow-up messages
-- client:query("Tell me more about those files", function(err) end)

-- Disconnect when done
-- client:disconnect()
```

## Step 5: Handling Errors

The SDK provides typed errors for different failure scenarios:

```lua
local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "Hello",

  on_error = function(err)
    if sdk.is_error(err, sdk.CLINotFoundError) then
      print("Claude Code CLI not installed!")
      print("Run: npm install -g @anthropic-ai/claude-code")
    elseif sdk.is_error(err, sdk.CLIConnectionError) then
      print("Connection failed: " .. err.message)
    elseif sdk.is_error(err, sdk.ProcessError) then
      print("Process error (code " .. (err.exit_code or "?") .. ")")
    else
      print("Error: " .. tostring(err))
    end
  end,

  on_message = function(message) end,
  on_done = function(result) end,
})
```

## Next Steps

Now that you understand the basics:

1. **[Custom MCP Tools](guides/custom-tools.md)** - Create tools Claude can use
2. **[Streaming Guide](guides/streaming.md)** - Advanced interactive client usage
3. **[Permission Callbacks](guides/permissions.md)** - Control tool execution
4. **[Hooks System](guides/hooks.md)** - Intercept and modify operations
5. **[API Reference](reference.md)** - Complete API documentation

## Quick Reference

```lua
local sdk = require("claude_agent_sdk")

-- One-shot query
sdk.query({
  prompt = "...",
  options = sdk.ClaudeAgentOptions.new({ ... }),
  on_message = function(msg) end,
  on_error = function(err) end,
  on_done = function(result) end,
})

-- Interactive client
local client = sdk.ClaudeSDKClient.new(options)
client:on_message(callback)
client:on_error(callback)
client:connect(prompt, callback)
client:query(prompt, callback)
client:disconnect()

-- Type checking
sdk.is_assistant_message(msg)
sdk.is_result_message(msg)
sdk.get_text(msg)
sdk.get_tool_uses(msg)
```
