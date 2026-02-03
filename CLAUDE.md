# Claude Agent SDK for Lua

## Project Overview

A Lua port of the Claude Agent SDK, optimized for Neovim integration while maintaining compatibility with standalone Lua environments. This SDK enables Lua applications to interact with Claude Code CLI.

## Project Structure

```
claude-agent-sdk-lua/
├── lua/claude_agent_sdk/
│   ├── init.lua              # Main module entry point, exports all public APIs
│   ├── types.lua             # Type definitions (messages, content blocks, options)
│   ├── errors.lua            # Error classes (ClaudeSDKError, CLIConnectionError, etc.)
│   ├── query.lua             # One-shot query function
│   ├── client.lua            # Interactive ClaudeSDKClient
│   ├── tool.lua              # MCP tool creation utilities
│   ├── version.lua           # Version constant
│   └── _internal/
│       ├── init.lua          # Internal utilities
│       ├── message_parser.lua # JSON message parsing
│       ├── query_handler.lua  # Query execution logic
│       └── transport/
│           ├── init.lua      # Transport base class
│           └── subprocess.lua # SubprocessCLITransport implementation
├── spec/unit/                # Unit tests (busted framework)
├── examples/                 # Numbered usage examples (01_simple, 02_streaming, etc.)
├── docs/
│   ├── getting-started.md    # Tutorial for beginners
│   ├── reference.md          # Complete API reference
│   ├── parity.md             # Python SDK comparison
│   └── guides/               # How-to guides
│       ├── streaming.md      # Interactive client usage
│       ├── custom-tools.md   # MCP tool creation
│       ├── hooks.md          # Hook system usage
│       ├── permissions.md    # Permission callbacks
│       ├── sessions.md       # Session management
│       └── error-handling.md # Error handling patterns
├── README.md                 # Project overview and quick start
├── ARCHITECTURE.md           # Design decisions and internals
└── CONTRIBUTING.md           # Development guide
```

## Development

### Testing

Run unit tests with busted:
```bash
busted spec/unit/
```

### Dependencies

**Neovim**: Uses built-in `vim.loop` (libuv) and `vim.json`

**Standalone Lua**:
- luv (async I/O)
- lua-cjson or dkjson (JSON)

### Code Patterns

- Types use metatables with `__type` field for runtime type checking
- `is_type(value, type_name)` checks the `__type` metatable field
- Callbacks follow Node.js-style `callback(result, err)` pattern
- Async operations use libuv through `vim.loop` or luv

### Key APIs

- `sdk.query(opts)` - One-shot query with callbacks
- `sdk.ClaudeSDKClient.new(options)` - Interactive client
- `sdk.tool(name, desc, schema)` - Create MCP tools
- `sdk.create_sdk_mcp_server(name, version, tools)` - Bundle tools into MCP server

## Runtime Detection

The SDK auto-detects the runtime environment:
- Neovim: Uses `vim.loop`, `vim.json`
- Standalone: Uses `luv`, `cjson`/`dkjson`

## Documentation

- **[docs/getting-started.md](docs/getting-started.md)** - Start here for tutorials
- **[docs/reference.md](docs/reference.md)** - Complete API documentation
- **[docs/guides/](docs/guides/)** - How-to guides for specific features
- **[ARCHITECTURE.md](ARCHITECTURE.md)** - Internal design and decisions
- **[CONTRIBUTING.md](CONTRIBUTING.md)** - Development workflow
