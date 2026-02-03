# Streaming and Interactive Client Guide

This guide covers advanced usage of `ClaudeSDKClient` for interactive, multi-turn conversations.

## Overview

The `ClaudeSDKClient` provides bidirectional communication with Claude Code, enabling:

- Multi-turn conversations with context preservation
- Real-time message streaming
- Session control (interrupt, permission changes)
- MCP server integration

## Basic Setup

```lua
local sdk = require("claude_agent_sdk")

local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
  allowed_tools = { "Read", "Write", "Glob" },
  cwd = vim and vim.fn.getcwd() or os.getenv("PWD"),
}))
```

## Handling Messages

### Separate Handlers

```lua
-- Message handler
client:on_message(function(message)
  if sdk.is_assistant_message(message) then
    print("Claude: " .. sdk.get_text(message))
  elseif sdk.is_result_message(message) then
    print("Turn complete!")
  elseif sdk.is_system_message(message) then
    print("[System: " .. message.subtype .. "]")
  end
end)

-- Error handler
client:on_error(function(err)
  print("Error: " .. tostring(err))
end)

-- Exit handler
client:on_exit(function(code, signal)
  print("Process exited: " .. tostring(code))
end)
```

### Combined Handler

```lua
client:receive_messages(function(message, err)
  if err then
    print("Error: " .. tostring(err))
    return
  end
  -- Handle message
end)
```

### Single Response Handler

For scenarios where you expect one response per query:

```lua
client:receive_response(
  function(message)
    -- Called for each message
    if sdk.is_assistant_message(message) then
      print(sdk.get_text(message))
    end
  end,
  function(result, err)
    -- Called once when ResultMessage received
    if err then
      print("Error: " .. tostring(err))
    else
      print("Done!")
    end
  end
)
```

## Connection Lifecycle

### Connecting

```lua
-- Connect without initial prompt
client:connect(nil, function(err)
  if err then
    print("Connection failed: " .. tostring(err))
    return
  end
  print("Connected!")
end)

-- Connect with initial prompt
client:connect("Hello, Claude!", function(err)
  if not err then
    print("Connected and sent greeting!")
  end
end)
```

### Checking Connection State

```lua
if client:is_connected() then
  -- Safe to send queries
end
```

### Sending Follow-up Messages

```lua
client:query("What files are in the src/ directory?", function(err)
  if err then
    print("Failed to send: " .. tostring(err))
  end
end)
```

### Disconnecting

```lua
client:disconnect(function(err)
  print("Disconnected!")
end)

-- Alias
client:close(function(err) end)
```

## Session Management

### Using Session IDs

Session IDs allow multiple concurrent conversations:

```lua
-- Default session
client:query("Hello", "default", function(err) end)

-- Named session
client:query("Start a new task", "task-1", function(err) end)
client:query("Continue the task", "task-1", function(err) end)
```

### Server Information

After connection, retrieve server info:

```lua
client:connect(nil, function(err)
  if not err then
    local info = client:get_server_info()
    if info then
      print("Server version: " .. (info.version or "unknown"))
    end
  end
end)
```

### MCP Status

Check MCP server status:

```lua
client:get_mcp_status(function(status, err)
  if status then
    for name, server_status in pairs(status) do
      print(name .. ": " .. server_status.state)
    end
  end
end)
```

## Control Operations

### Interrupting

Stop the current operation:

```lua
client:interrupt(function(err)
  if err then
    print("Interrupt failed: " .. tostring(err))
  else
    print("Operation interrupted")
  end
end)
```

### Changing Permission Mode

```lua
client:set_permission_mode("acceptEdits", function(err)
  if not err then
    print("Now accepting edits automatically")
  end
end)

-- Available modes:
-- "default" - Normal permission checking
-- "acceptEdits" - Auto-accept edits
-- "plan" - Planning mode
-- "bypassPermissions" - Skip all permission checks
```

### Changing Model

```lua
client:set_model("claude-3-5-sonnet-20241022", function(err)
  if not err then
    print("Model changed")
  end
end)
```

### Rewinding Files

Revert file changes to a previous state:

```lua
client:rewind_files("user-message-uuid-here", function(err)
  if not err then
    print("Files rewound to previous state")
  end
end)
```

## Real-World Example

A complete interactive assistant:

```lua
local sdk = require("claude_agent_sdk")

local function create_assistant()
  local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Write", "Glob", "Grep" },
    cwd = vim and vim.fn.getcwd() or os.getenv("PWD"),
    max_turns = 10,
  }))

  local pending_response = false

  client:on_message(function(message)
    if sdk.is_assistant_message(message) then
      local text = sdk.get_text(message)
      if #text > 0 then
        print("\nAssistant: " .. text)
      end

      -- Show tool usage
      for _, tool in ipairs(sdk.get_tool_uses(message)) do
        print("  [Using " .. tool.name .. "]")
      end
    elseif sdk.is_result_message(message) then
      pending_response = false
      print(string.format("\n[Turn complete - Cost: $%.6f]",
        message.total_cost_usd or 0))
    end
  end)

  client:on_error(function(err)
    pending_response = false
    print("\nError: " .. tostring(err))
  end)

  return {
    start = function(callback)
      client:connect(nil, function(err)
        if err then
          callback(err)
        else
          callback(nil)
        end
      end)
    end,

    ask = function(prompt, callback)
      if not client:is_connected() then
        callback("Not connected")
        return
      end
      if pending_response then
        callback("Waiting for previous response")
        return
      end

      pending_response = true
      print("\nYou: " .. prompt)
      client:query(prompt, callback)
    end,

    stop = function(callback)
      client:disconnect(callback)
    end,

    interrupt = function(callback)
      client:interrupt(callback)
    end,
  }
end

-- Usage
local assistant = create_assistant()

assistant.start(function(err)
  if err then
    print("Failed to start: " .. tostring(err))
    return
  end

  assistant.ask("List the Lua files in this project", function(err)
    if err then print("Error: " .. tostring(err)) end
  end)
end)

-- Run event loop if not in Neovim
if not vim then
  require("luv").run()
end
```

## Neovim Integration Tips

### Using vim.schedule

When callbacks may modify Neovim state:

```lua
client:on_message(function(message)
  vim.schedule(function()
    -- Safe to modify buffers, windows, etc.
    if sdk.is_assistant_message(message) then
      local text = sdk.get_text(message)
      vim.api.nvim_echo({{ text, "Normal" }}, true, {})
    end
  end)
end)
```

### Async/Await with Plenary

If using plenary.nvim:

```lua
local async = require("plenary.async")

local function query_async(client, prompt)
  return async.wrap(function(callback)
    client:query(prompt, function(err)
      callback(err)
    end)
  end, 1)()
end

-- In an async context
async.run(function()
  local err = query_async(client, "Hello!")
  if err then
    print("Error: " .. tostring(err))
  end
end)
```

## Error Handling

```lua
client:on_error(function(err)
  if sdk.is_error(err, sdk.CLIConnectionError) then
    print("Connection lost - attempting reconnect...")
    -- Implement reconnection logic
  elseif sdk.is_error(err, sdk.ProcessError) then
    print("Process error: " .. (err.stderr or err.message))
  else
    print("Unexpected error: " .. tostring(err))
  end
end)
```

## Best Practices

1. **Always handle errors** - Set up `on_error` callback before connecting
2. **Check connection state** - Use `is_connected()` before sending queries
3. **Clean up properly** - Call `disconnect()` when done
4. **Use vim.schedule** - In Neovim, wrap UI updates in `vim.schedule`
5. **Handle ResultMessage** - This signals completion of a conversation turn
