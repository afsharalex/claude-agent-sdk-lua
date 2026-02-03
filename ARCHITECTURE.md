# Architecture

This document describes the design decisions and internal architecture of the Claude Agent SDK for Lua.

## Overview

The SDK provides a Lua interface to the Claude Code CLI, enabling Lua applications (particularly Neovim plugins) to interact with Claude through a bidirectional protocol.

## Module Structure

```
lua/claude_agent_sdk/
├── init.lua              # Public API exports
├── version.lua           # Version constant
├── types.lua             # Type definitions
├── errors.lua            # Error classes
├── query.lua             # One-shot query function
├── client.lua            # Interactive ClaudeSDKClient
├── tool.lua              # MCP tool utilities
└── _internal/
    ├── init.lua          # Internal utilities
    ├── message_parser.lua # JSON message parsing
    ├── query_handler.lua  # Query execution logic
    └── transport/
        ├── init.lua      # Transport base class
        └── subprocess.lua # SubprocessCLITransport
```

## Key Design Decisions

### 1. Runtime Abstraction

The SDK supports both Neovim and standalone Lua environments by abstracting runtime-specific APIs:

```lua
-- Runtime detection
local function get_runtime()
  if vim then
    return {
      uv = vim.loop,
      json_encode = vim.json.encode,
      json_decode = vim.json.decode,
    }
  else
    return {
      uv = require("luv"),
      json_encode = require("cjson").encode,
      json_decode = require("cjson").decode,
    }
  end
end
```

**Rationale:** Neovim includes libuv bindings and JSON support, while standalone Lua requires external dependencies.

### 2. Type System with Metatables

Types are implemented using metatables with a `__type` field:

```lua
local function create_class(name, defaults)
  local class = {}
  class.__index = class
  class.__type = name

  function class.new(opts)
    local self = setmetatable({}, class)
    -- Apply defaults and options
    return self
  end

  return class
end

-- Usage
local TextBlock = create_class("TextBlock", {})
local block = TextBlock.new({ text = "Hello" })
```

**Rationale:** This enables runtime type checking without a compile-time type system:

```lua
function is_type(value, type_name)
  local mt = getmetatable(value)
  return mt and mt.__type == type_name
end
```

### 3. Callback-Based Async Model

All async operations use Node.js-style callbacks:

```lua
function callback(result, err)
  -- err is nil on success
  -- result is nil on error
end
```

**Rationale:**
- Matches libuv's callback model
- Works with Neovim's event loop
- Allows easy composition with `vim.schedule`

### 4. Transport Abstraction

The transport layer abstracts CLI communication:

```
┌─────────────────────────────────────┐
│           Application               │
├─────────────────────────────────────┤
│  query.lua / client.lua             │
├─────────────────────────────────────┤
│        QueryHandler                 │
├─────────────────────────────────────┤
│         Transport                   │  ← Abstract interface
├─────────────────────────────────────┤
│    SubprocessCLITransport           │  ← Concrete implementation
├─────────────────────────────────────┤
│         libuv (vim.loop)            │
└─────────────────────────────────────┘
```

**Rationale:** Enables testing with mock transports and potential future transport types.

### 5. Bidirectional Protocol

The SDK supports both:

1. **Simple mode:** Send prompt, receive messages, done
2. **Streaming mode:** Bidirectional communication for:
   - Permission callbacks
   - Hook invocations
   - SDK MCP tool calls

```
┌─────────┐                      ┌─────────┐
│   SDK   │                      │   CLI   │
└────┬────┘                      └────┬────┘
     │                                │
     │───── initialize ──────────────>│
     │<────  initialized ─────────────│
     │                                │
     │───── user message ────────────>│
     │<──── assistant message ────────│
     │<──── tool_permission_request ──│
     │───── tool_permission_response ─>│
     │<──── result ───────────────────│
     │                                │
```

### 6. In-Process MCP Tools

SDK MCP tools run in the Lua process:

```lua
local tool = sdk.tool("add", "Add numbers", schema)(function(args, callback)
  callback(sdk.text_content(tostring(args.a + args.b)))
end)
```

**How it works:**

1. CLI requests tool execution via control protocol
2. SDK invokes the Lua handler
3. Handler calls callback with result
4. SDK sends result back to CLI

**Rationale:** Enables rich integration without external processes.

## Data Flow

### One-Shot Query

```
sdk.query() → SubprocessCLITransport → CLI subprocess
     ↑              ↓
     └──── QueryHandler ←──── message_parser
```

1. `query()` creates transport and handler
2. Transport spawns CLI process
3. Handler sends prompt
4. Transport receives stdout lines
5. Parser converts JSON to typed messages
6. Messages delivered via callbacks
7. On ResultMessage, connection closes

### Interactive Client

```
ClaudeSDKClient.new() → SubprocessCLITransport → CLI subprocess
       ↑    ↓                    ↓
       │    └── QueryHandler ←──────┘
       │              ↓
       └────── Callbacks ←────┘
```

1. Client creates transport (not connected)
2. `connect()` spawns CLI with `--sdk-mode`
3. Handler performs initialization handshake
4. Multiple queries can be sent
5. Messages delivered continuously
6. `disconnect()` terminates CLI

## Error Handling

Errors are categorized by type:

```
ClaudeSDKError (base)
├── CLIConnectionError
│   └── CLINotFoundError
├── ProcessError
├── CLIJSONDecodeError
└── MessageParseError
```

**Check with:**
```lua
if sdk.is_error(err, sdk.CLINotFoundError) then
  -- Handle missing CLI
end
```

## Thread Safety

The SDK is **single-threaded** by design:

- All callbacks run on the main thread
- In Neovim, use `vim.schedule()` for UI operations
- libuv handles async I/O internally

## Memory Management

- Lua's garbage collector handles memory
- Transport cleanup happens in `close()` callback
- Process handles are closed via libuv

## Future Considerations

1. **WebSocket transport** for remote CLI instances
2. **Coroutine-based API** for async/await style
3. **Connection pooling** for multiple concurrent queries
4. **Caching layer** for repeated queries
