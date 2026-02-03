# Claude Agent SDK for Lua

A Lua port of the Claude Agent SDK, optimized for **Neovim** integration while maintaining compatibility with standalone Lua environments.

## Features

- **One-shot queries** - Simple API for quick interactions
- **Interactive client** - Multi-turn conversations with context preservation
- **MCP tools** - Create custom in-process tools
- **Permission callbacks** - Fine-grained control over tool execution
- **Hooks system** - Intercept and modify operations
- **Full type system** - Comprehensive type definitions

## Quick Start

### Installation

**Neovim (lazy.nvim):**
```lua
{ "afsharalex/claude-agent-sdk-lua" }
```

**LuaRocks:**
```bash
luarocks install claude-agent-sdk
```

### Prerequisites

```bash
npm install -g @anthropic-ai/claude-code
```

### Basic Usage

```lua
local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "What is 2 + 2?",
  on_message = function(msg)
    if sdk.is_assistant_message(msg) then
      print(sdk.get_text(msg))
    end
  end,
  on_done = function(result)
    print("Done!")
  end,
})
```

### Interactive Client

```lua
local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
  allowed_tools = { "Read", "Glob" },
}))

client:on_message(function(msg)
  if sdk.is_assistant_message(msg) then
    print(sdk.get_text(msg))
  end
end)

client:connect("Hello!", function(err)
  if not err then
    client:query("What files are here?", function() end)
  end
end)
```

## Documentation

| Document | Description |
|----------|-------------|
| [Getting Started](docs/getting-started.md) | Step-by-step tutorial |
| [API Reference](docs/reference.md) | Complete API documentation |
| [Examples](examples/) | Working code examples |

### How-To Guides

- [Streaming & Interactive Client](docs/guides/streaming.md)
- [Custom MCP Tools](docs/guides/custom-tools.md)
- [Permission Callbacks](docs/guides/permissions.md)
- [Hooks System](docs/guides/hooks.md)
- [Session Management](docs/guides/sessions.md)
- [Error Handling](docs/guides/error-handling.md)

### Additional Resources

- [Architecture](ARCHITECTURE.md) - Design decisions
- [Contributing](CONTRIBUTING.md) - Development guide
- [Python SDK Parity](docs/parity.md) - Feature comparison

## Examples

| Example | Description |
|---------|-------------|
| [01_simple](examples/01_simple/) | Basic one-shot query |
| [02_streaming](examples/02_streaming/) | Interactive client |
| [03_custom_tools](examples/03_custom_tools/) | MCP tool creation |
| [04_permissions](examples/04_permissions/) | Permission control |
| [05_hooks](examples/05_hooks/) | Hook system |
| [06_error_handling](examples/06_error_handling/) | Error patterns |
| [07_sessions](examples/07_sessions/) | Session management |
| [08_neovim](examples/08_neovim/) | Neovim integration |

## Requirements

**Neovim:** 0.9+ (uses built-in `vim.loop` and `vim.json`)

**Standalone Lua:** 5.1+ with [luv](https://github.com/luvit/luv) and [lua-cjson](https://github.com/mpx/lua-cjson)

## Testing

```bash
busted spec/unit/
```

## License

MIT License - see [LICENSE](LICENSE) for details.

## Credits

Based on the [Claude Code SDK](https://docs.anthropic.com/en/docs/claude-code/sdk) by Anthropic.
