# Error Handling Guide

This guide covers error handling patterns and best practices for the Claude Agent SDK.

## Error Types

The SDK provides typed errors for different failure scenarios:

| Error Class | Description |
|-------------|-------------|
| `ClaudeSDKError` | Base error class |
| `CLIConnectionError` | Connection failures |
| `CLINotFoundError` | CLI executable not found |
| `ProcessError` | Process execution errors |
| `CLIJSONDecodeError` | JSON parsing errors |
| `MessageParseError` | Message parsing errors |

## Checking Error Types

Use `sdk.is_error()` to check error types:

```lua
local sdk = require("claude_agent_sdk")

local function handle_error(err)
  if sdk.is_error(err, sdk.CLINotFoundError) then
    print("Claude Code CLI not found!")
    print("Install with: npm install -g @anthropic-ai/claude-code")
  elseif sdk.is_error(err, sdk.CLIConnectionError) then
    print("Connection error: " .. err.message)
  elseif sdk.is_error(err, sdk.ProcessError) then
    print("Process failed with code: " .. (err.exit_code or "?"))
    if err.stderr then
      print("Stderr: " .. err.stderr)
    end
  elseif sdk.is_error(err, sdk.CLIJSONDecodeError) then
    print("JSON decode error: " .. err.message)
    print("Line: " .. (err.line or "?"))
  elseif sdk.is_error(err, sdk.MessageParseError) then
    print("Message parse error: " .. err.message)
  else
    print("Unknown error: " .. tostring(err))
  end
end
```

## Error Handling in Queries

### Basic Error Handling

```lua
sdk.query({
  prompt = "Hello",

  on_error = function(err)
    handle_error(err)
  end,

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

### With Recovery

```lua
local function query_with_retry(prompt, retries)
  retries = retries or 3

  local function attempt(n)
    sdk.query({
      prompt = prompt,

      on_error = function(err)
        if n < retries then
          print("Attempt " .. n .. " failed, retrying...")
          -- Wait before retry
          local uv = vim and vim.loop or require("luv")
          local timer = uv.new_timer()
          timer:start(1000 * n, 0, function()
            timer:close()
            attempt(n + 1)
          end)
        else
          print("All retries failed: " .. tostring(err))
        end
      end,

      on_message = function(msg)
        if sdk.is_assistant_message(msg) then
          print(sdk.get_text(msg))
        end
      end,

      on_done = function(result)
        print("Success!")
      end,
    })
  end

  attempt(1)
end
```

## Error Handling with Client

### Setup Error Handlers

```lua
local client = sdk.ClaudeSDKClient.new()

client:on_error(function(err)
  if sdk.is_error(err, sdk.ProcessError) then
    if err.exit_code == 1 then
      print("CLI error - check authentication")
    else
      print("Process exited: " .. tostring(err.exit_code))
    end
  else
    print("Error: " .. tostring(err))
  end
end)

client:on_exit(function(code, signal)
  if code ~= 0 then
    print("Unexpected exit: code=" .. tostring(code) .. ", signal=" .. tostring(signal))
  end
end)
```

### Connection Errors

```lua
client:connect(nil, function(err)
  if err then
    if sdk.is_error(err, sdk.CLINotFoundError) then
      -- Handle missing CLI
      vim.notify("Please install Claude Code CLI", vim.log.levels.ERROR)
    elseif sdk.is_error(err, sdk.CLIConnectionError) then
      -- Handle connection failure
      vim.notify("Failed to connect: " .. err.message, vim.log.levels.ERROR)
    else
      vim.notify("Connection error: " .. tostring(err), vim.log.levels.ERROR)
    end
    return
  end

  print("Connected successfully!")
end)
```

## Assistant Message Errors

Claude may return error responses:

```lua
client:on_message(function(msg)
  if sdk.is_assistant_message(msg) then
    if msg.error then
      -- Handle API-level errors
      if msg.error == sdk.AssistantMessageError.rate_limit then
        print("Rate limited - wait before retrying")
      elseif msg.error == sdk.AssistantMessageError.authentication_failed then
        print("Authentication failed - re-authenticate")
      elseif msg.error == sdk.AssistantMessageError.billing_error then
        print("Billing error - check account")
      elseif msg.error == sdk.AssistantMessageError.server_error then
        print("Server error - try again later")
      else
        print("API error: " .. msg.error)
      end
    else
      print(sdk.get_text(msg))
    end
  end
end)
```

## Result Message Errors

Check `ResultMessage` for overall errors:

```lua
on_done = function(result)
  if result.is_error then
    print("Query ended with error")
    if result.result then
      print("Details: " .. result.result)
    end
  else
    print("Query completed successfully")
    print("Turns: " .. result.num_turns)
    print("Cost: $" .. (result.total_cost_usd or 0))
  end
end
```

## Graceful Degradation

### Fallback Model

```lua
sdk.query({
  prompt = "Complex task",

  options = sdk.ClaudeAgentOptions.new({
    model = "claude-3-opus-20240229",
    fallback_model = "claude-3-sonnet-20240229",
  }),

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

### Budget Limits

```lua
sdk.query({
  prompt = "Analyze this codebase",

  options = sdk.ClaudeAgentOptions.new({
    max_budget_usd = 1.00,  -- Stop if exceeds $1
    max_turns = 10,          -- Limit conversation turns
  }),

  on_error = function(err)
    -- May be called if budget exceeded
    print("Budget or turn limit reached")
  end,

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

## Error Recovery Patterns

### Reconnection

```lua
local function create_resilient_client()
  local client
  local reconnecting = false

  local function connect()
    client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
      allowed_tools = { "Read", "Glob" },
    }))

    client:on_exit(function(code, signal)
      if code ~= 0 and not reconnecting then
        print("Connection lost, reconnecting...")
        reconnecting = true

        local uv = vim and vim.loop or require("luv")
        local timer = uv.new_timer()
        timer:start(2000, 0, function()
          timer:close()
          reconnecting = false
          connect()
        end)
      end
    end)

    client:connect(nil, function(err)
      if err then
        print("Connect failed: " .. tostring(err))
      else
        print("Connected!")
      end
    end)
  end

  connect()

  return {
    query = function(prompt, callback)
      if client and client:is_connected() then
        client:query(prompt, callback)
      else
        callback("Not connected")
      end
    end,
    disconnect = function()
      reconnecting = true  -- Prevent auto-reconnect
      if client then
        client:disconnect()
      end
    end,
  }
end
```

### Interrupt on Error

```lua
local client = sdk.ClaudeSDKClient.new()

client:on_error(function(err)
  if sdk.is_error(err, sdk.ProcessError) then
    print("Critical error, interrupting...")
    client:interrupt(function()
      client:disconnect()
    end)
  end
end)
```

## Logging Errors

```lua
local function create_error_logger(log_file)
  local file = io.open(log_file, "a")

  return function(err)
    local entry = string.format(
      "[%s] %s: %s\n",
      os.date("%Y-%m-%d %H:%M:%S"),
      err.name or "UnknownError",
      err.message or tostring(err)
    )

    if file then
      file:write(entry)
      file:flush()
    end

    -- Also print to console
    print(entry)
  end
end

local log_error = create_error_logger("/tmp/claude-sdk.log")

sdk.query({
  prompt = "Hello",
  on_error = log_error,
  on_message = function() end,
  on_done = function() end,
})
```

## Complete Example

```lua
local sdk = require("claude_agent_sdk")

-- Error handler factory
local function create_error_handler(context)
  return function(err)
    local msg = string.format("[%s] ", context)

    if sdk.is_error(err, sdk.CLINotFoundError) then
      msg = msg .. "CLI not found. Install: npm install -g @anthropic-ai/claude-code"
    elseif sdk.is_error(err, sdk.CLIConnectionError) then
      msg = msg .. "Connection failed: " .. err.message
    elseif sdk.is_error(err, sdk.ProcessError) then
      msg = msg .. string.format("Process error (code %s)", err.exit_code or "?")
      if err.stderr then
        msg = msg .. "\n" .. err.stderr
      end
    elseif sdk.is_error(err, sdk.CLIJSONDecodeError) then
      msg = msg .. "JSON decode error at: " .. (err.line or "unknown line")
    elseif sdk.is_error(err, sdk.MessageParseError) then
      msg = msg .. "Message parse error: " .. err.message
    else
      msg = msg .. "Unknown error: " .. tostring(err)
    end

    -- In Neovim, use vim.notify
    if vim and vim.notify then
      vim.notify(msg, vim.log.levels.ERROR)
    else
      io.stderr:write(msg .. "\n")
    end
  end
end

-- Robust query function
local function robust_query(prompt, options, callbacks)
  options = options or {}
  callbacks = callbacks or {}

  local retries = options.retries or 0
  local attempt = 0

  local function try_query()
    attempt = attempt + 1

    sdk.query({
      prompt = prompt,

      options = sdk.ClaudeAgentOptions.new({
        max_turns = options.max_turns or 5,
        max_budget_usd = options.max_budget,
        allowed_tools = options.tools,
      }),

      on_error = function(err)
        -- Retry on transient errors
        if attempt <= retries and sdk.is_error(err, sdk.CLIConnectionError) then
          local uv = vim and vim.loop or require("luv")
          local timer = uv.new_timer()
          timer:start(1000 * attempt, 0, function()
            timer:close()
            if vim and vim.schedule then
              vim.schedule(try_query)
            else
              try_query()
            end
          end)
          return
        end

        -- Report final error
        create_error_handler("Query")(err)
        if callbacks.on_error then
          callbacks.on_error(err)
        end
      end,

      on_message = function(msg)
        if sdk.is_assistant_message(msg) then
          if msg.error then
            create_error_handler("API")({ message = msg.error })
          elseif callbacks.on_text then
            callbacks.on_text(sdk.get_text(msg))
          end
        end
      end,

      on_done = function(result)
        if result.is_error then
          create_error_handler("Result")({ message = result.result or "Unknown" })
        end
        if callbacks.on_done then
          callbacks.on_done(result)
        end
      end,
    })
  end

  try_query()
end

-- Usage
robust_query(
  "List the files in the current directory",
  {
    retries = 2,
    max_turns = 3,
    tools = { "Glob" },
  },
  {
    on_text = function(text) print(text) end,
    on_done = function(result) print("Done!") end,
    on_error = function(err) print("Failed after retries") end,
  }
)

-- Run event loop
if not vim then
  require("luv").run()
end
```

## Best Practices

1. **Always set error handlers** - Don't let errors go unhandled
2. **Check error types** - Handle different errors appropriately
3. **Log errors** - Keep records for debugging
4. **Use retries wisely** - Only retry transient failures
5. **Set timeouts and limits** - Prevent runaway operations
6. **Clean up on error** - Close connections, free resources
7. **Provide user feedback** - Tell users what went wrong
