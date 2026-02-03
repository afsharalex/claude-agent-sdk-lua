# Python SDK Feature Parity

This document tracks feature parity between the Lua SDK and the official Python Claude Code SDK.

## Status Legend

| Symbol | Meaning |
|--------|---------|
| :white_check_mark: | Fully implemented |
| :warning: | Partially implemented |
| :x: | Not implemented |
| :grey_question: | Not applicable to Lua |

## Core Functions

| Feature | Python | Lua | Notes |
|---------|--------|-----|-------|
| `query()` | :white_check_mark: | :white_check_mark: | One-shot query |
| `ClaudeSDKClient` | :white_check_mark: | :white_check_mark: | Interactive client |
| Async/await support | :white_check_mark: | :grey_question: | Lua uses callbacks |
| Context manager | :white_check_mark: | :grey_question: | Lua uses explicit `connect()`/`disconnect()` |

## Message Types

| Type | Python | Lua | Notes |
|------|--------|-----|-------|
| `UserMessage` | :white_check_mark: | :white_check_mark: | |
| `AssistantMessage` | :white_check_mark: | :white_check_mark: | |
| `SystemMessage` | :white_check_mark: | :white_check_mark: | |
| `ResultMessage` | :white_check_mark: | :white_check_mark: | |
| `StreamEvent` | :white_check_mark: | :white_check_mark: | |

## Content Blocks

| Type | Python | Lua | Notes |
|------|--------|-----|-------|
| `TextBlock` | :white_check_mark: | :white_check_mark: | |
| `ThinkingBlock` | :white_check_mark: | :white_check_mark: | Extended thinking |
| `ToolUseBlock` | :white_check_mark: | :white_check_mark: | |
| `ToolResultBlock` | :white_check_mark: | :white_check_mark: | |

## Configuration Options

| Option | Python | Lua | Notes |
|--------|--------|-----|-------|
| `allowed_tools` | :white_check_mark: | :white_check_mark: | |
| `disallowed_tools` | :white_check_mark: | :white_check_mark: | |
| `system_prompt` | :white_check_mark: | :white_check_mark: | |
| `mcp_servers` | :white_check_mark: | :white_check_mark: | All types supported |
| `permission_mode` | :white_check_mark: | :white_check_mark: | |
| `can_use_tool` | :white_check_mark: | :white_check_mark: | Permission callback |
| `max_turns` | :white_check_mark: | :white_check_mark: | |
| `max_budget_usd` | :white_check_mark: | :white_check_mark: | |
| `model` | :white_check_mark: | :white_check_mark: | |
| `fallback_model` | :white_check_mark: | :white_check_mark: | |
| `cwd` | :white_check_mark: | :white_check_mark: | |
| `hooks` | :white_check_mark: | :white_check_mark: | |
| `continue_conversation` | :white_check_mark: | :white_check_mark: | |
| `resume` | :white_check_mark: | :white_check_mark: | |
| `fork_session` | :white_check_mark: | :white_check_mark: | |
| `betas` | :white_check_mark: | :white_check_mark: | |
| `agents` | :white_check_mark: | :white_check_mark: | Custom agents |
| `sandbox` | :white_check_mark: | :white_check_mark: | |
| `plugins` | :white_check_mark: | :white_check_mark: | |
| `max_thinking_tokens` | :white_check_mark: | :white_check_mark: | |
| `output_format` | :white_check_mark: | :white_check_mark: | |

## MCP Server Types

| Type | Python | Lua | Notes |
|------|--------|-----|-------|
| Stdio | :white_check_mark: | :white_check_mark: | External process |
| SSE | :white_check_mark: | :white_check_mark: | Server-sent events |
| HTTP | :white_check_mark: | :white_check_mark: | HTTP transport |
| SDK (in-process) | :white_check_mark: | :white_check_mark: | Lua tool handlers |

## Tool Support

| Feature | Python | Lua | Notes |
|---------|--------|-----|-------|
| `@tool` decorator | :white_check_mark: | :white_check_mark: | `sdk.tool()` |
| `create_tool()` | :white_check_mark: | :white_check_mark: | |
| `create_sdk_mcp_server()` | :white_check_mark: | :white_check_mark: | |
| Input schema validation | :white_check_mark: | :warning: | Basic conversion |
| `text_content()` helper | :white_check_mark: | :white_check_mark: | |
| `error_content()` helper | :white_check_mark: | :white_check_mark: | |
| `image_content()` helper | :white_check_mark: | :white_check_mark: | |

## Hooks

| Hook | Python | Lua | Notes |
|------|--------|-----|-------|
| `PreToolUse` | :white_check_mark: | :white_check_mark: | |
| `PostToolUse` | :white_check_mark: | :white_check_mark: | |
| `PostToolUseFailure` | :white_check_mark: | :white_check_mark: | |
| `UserPromptSubmit` | :white_check_mark: | :white_check_mark: | |
| `Stop` | :white_check_mark: | :white_check_mark: | |
| `SubagentStop` | :white_check_mark: | :white_check_mark: | |
| `PreCompact` | :white_check_mark: | :white_check_mark: | |

## Permission System

| Feature | Python | Lua | Notes |
|---------|--------|-----|-------|
| Permission callback | :white_check_mark: | :white_check_mark: | |
| `PermissionResultAllow` | :white_check_mark: | :white_check_mark: | |
| `PermissionResultDeny` | :white_check_mark: | :white_check_mark: | |
| `updated_input` | :white_check_mark: | :white_check_mark: | Modify tool input |
| `updated_permissions` | :white_check_mark: | :white_check_mark: | Update rules |
| Permission modes | :white_check_mark: | :white_check_mark: | All 4 modes |

## Client Methods

| Method | Python | Lua | Notes |
|--------|--------|-----|-------|
| `connect()` | :white_check_mark: | :white_check_mark: | |
| `query()` | :white_check_mark: | :white_check_mark: | |
| `disconnect()` | :white_check_mark: | :white_check_mark: | |
| `interrupt()` | :white_check_mark: | :white_check_mark: | |
| `set_permission_mode()` | :white_check_mark: | :white_check_mark: | |
| `set_model()` | :white_check_mark: | :white_check_mark: | |
| `rewind_files()` | :white_check_mark: | :white_check_mark: | |
| `get_mcp_status()` | :white_check_mark: | :white_check_mark: | |
| `get_server_info()` | :white_check_mark: | :white_check_mark: | |
| `is_connected()` | :white_check_mark: | :white_check_mark: | |

## Error Types

| Error | Python | Lua | Notes |
|-------|--------|-----|-------|
| `ClaudeSDKError` | :white_check_mark: | :white_check_mark: | Base error |
| `CLIConnectionError` | :white_check_mark: | :white_check_mark: | |
| `CLINotFoundError` | :white_check_mark: | :white_check_mark: | |
| `ProcessError` | :white_check_mark: | :white_check_mark: | |
| `CLIJSONDecodeError` | :white_check_mark: | :white_check_mark: | |
| `MessageParseError` | :white_check_mark: | :white_check_mark: | |

## Type Checking

| Feature | Python | Lua | Notes |
|---------|--------|-----|-------|
| `isinstance()` | :white_check_mark: | :white_check_mark: | `sdk.is_type()` |
| Type hints | :white_check_mark: | :grey_question: | Lua uses metatables |
| Dataclasses | :white_check_mark: | :white_check_mark: | Custom class system |

## API Differences

### Async Model

**Python:**
```python
async for message in query("Hello"):
    print(message)
```

**Lua:**
```lua
sdk.query({
  prompt = "Hello",
  on_message = function(msg)
    print(msg)
  end,
})
```

### Context Management

**Python:**
```python
async with ClaudeSDKClient() as client:
    await client.query("Hello")
```

**Lua:**
```lua
local client = sdk.ClaudeSDKClient.new()
client:connect(nil, function()
  client:query("Hello", function()
    client:disconnect()
  end)
end)
```

### Type Checking

**Python:**
```python
if isinstance(msg, AssistantMessage):
    print(msg.content)
```

**Lua:**
```lua
if sdk.is_assistant_message(msg) then
    print(sdk.get_text(msg))
end
```

## Known Limitations

1. **No async/await** - Lua uses callback-based async
2. **No static type checking** - Runtime type checking only
3. **JSON schema validation** - Basic, not full JSON Schema support
4. **Coroutine support** - Planned but not implemented

## Version Compatibility

| Python SDK | Lua SDK | Notes |
|------------|---------|-------|
| 0.x | 0.1.x | Initial parity |

## Reporting Parity Issues

If you find a feature missing or behaving differently:

1. Check this document first
2. Open an issue with:
   - Python SDK behavior
   - Expected Lua behavior
   - Use case description
