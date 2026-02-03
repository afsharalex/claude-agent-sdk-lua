# Claude Agent SDK Examples

This directory contains example code demonstrating various features of the Claude Agent SDK for Lua.

## Examples Overview

| # | Example | Description | Difficulty |
|---|---------|-------------|------------|
| 01 | [Simple Query](01_simple/) | Basic one-shot query | Beginner |
| 02 | [Streaming Client](02_streaming/) | Interactive multi-turn conversations | Beginner |
| 03 | [Custom Tools](03_custom_tools/) | Creating MCP tools | Intermediate |
| 04 | [Permissions](04_permissions/) | Permission callbacks for tool control | Intermediate |
| 05 | [Hooks](05_hooks/) | Hook system for interception | Intermediate |
| 06 | [Error Handling](06_error_handling/) | Robust error handling patterns | Intermediate |
| 07 | [Sessions](07_sessions/) | Session management and resumption | Advanced |
| 08 | [Neovim](08_neovim/) | Neovim-specific integration | Advanced |

## Running Examples

### In Neovim

```vim
:luafile examples/01_simple/main.lua
```

### Standalone Lua

Requires [luv](https://github.com/luvit/luv) and a JSON library:

```bash
lua examples/01_simple/main.lua
```

## Prerequisites

1. **Claude Code CLI** installed and authenticated:
   ```bash
   npm install -g @anthropic-ai/claude-code
   claude  # Authenticate
   ```

2. **Lua environment** (one of):
   - Neovim 0.9+ (recommended)
   - Lua 5.1+ with luv and lua-cjson/dkjson

## Example Structure

Each example follows a consistent structure:

```
XX_example_name/
  main.lua    # Main example code
```

## Quick Start

Start with `01_simple` to understand the basics:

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

## Documentation

For detailed documentation, see:

- [Getting Started Tutorial](../docs/getting-started.md)
- [API Reference](../docs/reference.md)
- [How-To Guides](../docs/guides/)
