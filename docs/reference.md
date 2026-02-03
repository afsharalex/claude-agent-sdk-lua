# API Reference

Complete API documentation for the Claude Agent SDK for Lua.

## Table of Contents

- [Main Functions](#main-functions)
- [ClaudeSDKClient](#claudesdkclient)
- [Types](#types)
  - [Message Types](#message-types)
  - [Content Block Types](#content-block-types)
  - [Permission Types](#permission-types)
  - [Hook Types](#hook-types)
  - [MCP Server Types](#mcp-server-types)
  - [Configuration Types](#configuration-types)
- [Tool Support](#tool-support)
- [Error Types](#error-types)
- [Constants](#constants)
- [Type Checking Functions](#type-checking-functions)

---

## Main Functions

### `sdk.query(opts)`

Run a one-shot query to Claude Code.

**Parameters:**

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `opts.prompt` | `string` | Yes | The prompt to send |
| `opts.options` | `ClaudeAgentOptions` | No | Configuration options |
| `opts.transport` | `Transport` | No | Custom transport implementation |
| `opts.on_message` | `function(message)` | No | Callback for each message |
| `opts.on_error` | `function(err)` | No | Callback for errors |
| `opts.on_done` | `function(result)` | No | Callback when complete |

**Example:**

```lua
sdk.query({
  prompt = "Hello, Claude!",
  options = sdk.ClaudeAgentOptions.new({
    max_turns = 1,
  }),
  on_message = function(msg)
    if sdk.is_assistant_message(msg) then
      print(sdk.get_text(msg))
    end
  end,
  on_done = function(result)
    print("Cost: $" .. (result.total_cost_usd or 0))
  end,
})
```

### `sdk.query_collect(opts, callback)`

Run a query and collect all messages into a table.

**Parameters:**

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `opts` | `table` | Yes | Same options as `query()` |
| `callback` | `function(messages, result, err)` | Yes | Callback with collected messages |

**Example:**

```lua
sdk.query_collect({
  prompt = "Count to 3",
}, function(messages, result, err)
  print("Received " .. #messages .. " messages")
end)
```

---

## ClaudeSDKClient

Interactive client for multi-turn conversations.

### `ClaudeSDKClient.new(options, transport)`

Create a new client instance.

**Parameters:**

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `options` | `ClaudeAgentOptions` | No | Configuration options |
| `transport` | `Transport` | No | Custom transport implementation |

**Returns:** `ClaudeSDKClient`

### Methods

#### `client:connect(prompt, callback)`

Connect to Claude Code CLI and optionally send an initial prompt.

| Parameter | Type | Description |
|-----------|------|-------------|
| `prompt` | `string\|nil` | Initial prompt (optional) |
| `callback` | `function(err)` | Called when connected |

#### `client:query(prompt, session_id, callback)`

Send a follow-up message.

| Parameter | Type | Description |
|-----------|------|-------------|
| `prompt` | `string` | Message to send |
| `session_id` | `string\|nil` | Session ID (default: "default") |
| `callback` | `function(err)` | Called when sent |

#### `client:on_message(callback)`

Set callback for incoming messages.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(message)` | Called for each message |

#### `client:on_error(callback)`

Set callback for errors.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(err)` | Called for errors |

#### `client:on_exit(callback)`

Set callback for process exit.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(code, signal)` | Called when process exits |

#### `client:receive_messages(callback)`

Alternative to `on_message()`/`on_error()` with combined callback.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(message, err)` | Called for messages or errors |

#### `client:receive_response(on_message, on_done)`

Receive a single response (until ResultMessage).

| Parameter | Type | Description |
|-----------|------|-------------|
| `on_message` | `function(message)` | Called for each message |
| `on_done` | `function(result, err)` | Called on ResultMessage |

#### `client:interrupt(callback)`

Interrupt the current operation.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(err)` | Called when complete |

#### `client:set_permission_mode(mode, callback)`

Change the permission mode.

| Parameter | Type | Description |
|-----------|------|-------------|
| `mode` | `string` | Permission mode |
| `callback` | `function(err)` | Called when set |

#### `client:set_model(model, callback)`

Change the model.

| Parameter | Type | Description |
|-----------|------|-------------|
| `model` | `string\|nil` | Model name |
| `callback` | `function(err)` | Called when set |

#### `client:rewind_files(user_message_id, callback)`

Rewind files to a previous message state.

| Parameter | Type | Description |
|-----------|------|-------------|
| `user_message_id` | `string` | Message ID to rewind to |
| `callback` | `function(err)` | Called when complete |

#### `client:get_mcp_status(callback)`

Get MCP server status.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(status, err)` | Called with status |

#### `client:get_server_info()`

Get server info from initialization.

**Returns:** `table|nil`

#### `client:is_connected()`

Check if connected.

**Returns:** `boolean`

#### `client:disconnect(callback)`

Disconnect from Claude Code CLI.

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `function(err)` | Called when disconnected |

#### `client:close(callback)`

Alias for `disconnect()`.

---

## Types

### Message Types

#### `UserMessage`

User input message.

| Field | Type | Description |
|-------|------|-------------|
| `content` | `string\|table` | Message content |
| `uuid` | `string\|nil` | Unique identifier |
| `parent_tool_use_id` | `string\|nil` | Parent tool use ID |
| `tool_use_result` | `table\|nil` | Tool use result data |

#### `AssistantMessage`

Claude's response message.

| Field | Type | Description |
|-------|------|-------------|
| `content` | `table` | List of content blocks |
| `model` | `string` | Model that generated this |
| `parent_tool_use_id` | `string\|nil` | Parent tool use ID |
| `error` | `string\|nil` | Error type if error response |

#### `SystemMessage`

System status message.

| Field | Type | Description |
|-------|------|-------------|
| `subtype` | `string` | Message subtype |
| `data` | `table` | Additional data |

#### `ResultMessage`

Query completion message.

| Field | Type | Description |
|-------|------|-------------|
| `subtype` | `string` | Result subtype |
| `duration_ms` | `number` | Duration in milliseconds |
| `duration_api_ms` | `number` | API duration in milliseconds |
| `is_error` | `boolean` | Whether result is an error |
| `num_turns` | `number` | Number of conversation turns |
| `session_id` | `string` | Session ID |
| `total_cost_usd` | `number\|nil` | Total cost in USD |
| `usage` | `table\|nil` | Token usage information |
| `result` | `string\|nil` | Result content |
| `structured_output` | `any` | Structured output data |

#### `StreamEvent`

Raw API stream event.

| Field | Type | Description |
|-------|------|-------------|
| `uuid` | `string` | Unique identifier |
| `session_id` | `string` | Session ID |
| `event` | `table` | Raw Anthropic API event |
| `parent_tool_use_id` | `string\|nil` | Parent tool use ID |

### Content Block Types

#### `TextBlock`

Text content block.

| Field | Type | Description |
|-------|------|-------------|
| `text` | `string` | Text content |

#### `ThinkingBlock`

Extended thinking content block.

| Field | Type | Description |
|-------|------|-------------|
| `thinking` | `string` | Thinking content |
| `signature` | `string` | Verification signature |

#### `ToolUseBlock`

Tool invocation block.

| Field | Type | Description |
|-------|------|-------------|
| `id` | `string` | Tool use ID |
| `name` | `string` | Tool name |
| `input` | `table` | Tool input parameters |

#### `ToolResultBlock`

Tool result block.

| Field | Type | Description |
|-------|------|-------------|
| `tool_use_id` | `string` | Tool use ID this responds to |
| `content` | `string\|table\|nil` | Result content |
| `is_error` | `boolean\|nil` | Whether this is an error |

### Permission Types

#### `ToolPermissionContext`

Context passed to permission callbacks.

| Field | Type | Description |
|-------|------|-------------|
| `signal` | `any\|nil` | Signal for async operations |
| `suggestions` | `table` | Permission suggestions |

#### `PermissionResultAllow`

Allow a tool operation.

| Field | Type | Description |
|-------|------|-------------|
| `behavior` | `string` | Always "allow" |
| `updated_input` | `table\|nil` | Modified input parameters |
| `updated_permissions` | `table\|nil` | Permission updates |

#### `PermissionResultDeny`

Deny a tool operation.

| Field | Type | Description |
|-------|------|-------------|
| `behavior` | `string` | Always "deny" |
| `message` | `string` | Denial message |
| `interrupt` | `boolean` | Whether to interrupt |

#### `PermissionRuleValue`

Permission rule definition.

| Field | Type | Description |
|-------|------|-------------|
| `tool_name` | `string` | Tool name |
| `rule_content` | `string\|nil` | Rule content |

#### `PermissionUpdate`

Permission update request.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | Update type |
| `rules` | `table\|nil` | Permission rules |
| `behavior` | `string\|nil` | Permission behavior |
| `mode` | `string\|nil` | Permission mode |
| `directories` | `table\|nil` | Directory list |
| `destination` | `string\|nil` | Update destination |

### Hook Types

#### `HookMatcher`

Hook configuration.

| Field | Type | Description |
|-------|------|-------------|
| `matcher` | `string\|nil` | Pattern to match tool names |
| `hooks` | `table` | List of hook callbacks |
| `timeout` | `number\|nil` | Timeout in seconds |

#### `HookContext`

Context passed to hooks.

| Field | Type | Description |
|-------|------|-------------|
| `signal` | `any\|nil` | Signal for async operations |

#### Hook Input Types

| Type | Event | Key Fields |
|------|-------|------------|
| `BaseHookInput` | All | `session_id`, `transcript_path`, `cwd`, `permission_mode` |
| `PreToolUseHookInput` | PreToolUse | `tool_name`, `tool_input` |
| `PostToolUseHookInput` | PostToolUse | `tool_name`, `tool_input`, `tool_response` |
| `PostToolUseFailureHookInput` | PostToolUseFailure | `tool_name`, `tool_input`, `error`, `is_interrupt` |
| `UserPromptSubmitHookInput` | UserPromptSubmit | `prompt` |
| `StopHookInput` | Stop | `stop_hook_active` |
| `SubagentStopHookInput` | SubagentStop | `stop_hook_active` |
| `PreCompactHookInput` | PreCompact | `trigger`, `custom_instructions` |

#### Hook Output Types

##### `SyncHookJSONOutput`

Synchronous hook output.

| Field | Type | Description |
|-------|------|-------------|
| `continue` | `boolean\|nil` | Whether to continue |
| `suppressOutput` | `boolean\|nil` | Suppress output |
| `stopReason` | `string\|nil` | Stop reason |
| `decision` | `string\|nil` | Decision ("block") |
| `systemMessage` | `string\|nil` | System message |
| `reason` | `string\|nil` | Reason for Claude |
| `hookSpecificOutput` | `table\|nil` | Hook-specific output |

##### `AsyncHookJSONOutput`

Asynchronous hook output.

| Field | Type | Description |
|-------|------|-------------|
| `async` | `boolean` | Always true |
| `asyncTimeout` | `number\|nil` | Timeout in ms |

##### Hook-Specific Outputs

| Type | For Event | Key Fields |
|------|-----------|------------|
| `PreToolUseHookSpecificOutput` | PreToolUse | `permissionDecision`, `permissionDecisionReason`, `updatedInput` |
| `PostToolUseHookSpecificOutput` | PostToolUse | `additionalContext` |
| `PostToolUseFailureHookSpecificOutput` | PostToolUseFailure | `additionalContext` |
| `UserPromptSubmitHookSpecificOutput` | UserPromptSubmit | `additionalContext` |

### MCP Server Types

#### `McpStdioServerConfig`

Stdio MCP server configuration.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "stdio" |
| `command` | `string` | Command to run |
| `args` | `table\|nil` | Command arguments |
| `env` | `table\|nil` | Environment variables |

#### `McpSSEServerConfig`

SSE MCP server configuration.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "sse" |
| `url` | `string` | Server URL |
| `headers` | `table\|nil` | HTTP headers |

#### `McpHttpServerConfig`

HTTP MCP server configuration.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "http" |
| `url` | `string` | Server URL |
| `headers` | `table\|nil` | HTTP headers |

#### `McpSdkServerConfig`

In-process SDK MCP server.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "sdk" |
| `name` | `string` | Server name |
| `instance` | `table` | Server instance |

### Configuration Types

#### `ClaudeAgentOptions`

Main configuration class.

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `tools` | `table\|nil` | nil | Tool configuration |
| `allowed_tools` | `table` | `{}` | Allowed tool names |
| `disallowed_tools` | `table` | `{}` | Disallowed tool names |
| `system_prompt` | `string\|table\|nil` | nil | Custom system prompt |
| `mcp_servers` | `table` | `{}` | MCP server configurations |
| `permission_mode` | `string\|nil` | nil | Permission mode |
| `can_use_tool` | `function\|nil` | nil | Permission callback |
| `permission_prompt_tool_name` | `string\|nil` | nil | Tool name for prompts |
| `continue_conversation` | `boolean` | false | Continue existing conversation |
| `resume` | `string\|nil` | nil | Session to resume |
| `fork_session` | `boolean` | false | Fork session |
| `max_turns` | `number\|nil` | nil | Maximum turns |
| `max_budget_usd` | `number\|nil` | nil | Maximum budget |
| `max_buffer_size` | `number\|nil` | nil | Maximum buffer size |
| `model` | `string\|nil` | nil | Model to use |
| `fallback_model` | `string\|nil` | nil | Fallback model |
| `betas` | `table` | `{}` | Beta features |
| `cwd` | `string\|nil` | nil | Working directory |
| `cli_path` | `string\|nil` | nil | CLI executable path |
| `settings` | `table\|nil` | nil | Additional settings |
| `add_dirs` | `table` | `{}` | Additional directories |
| `env` | `table` | `{}` | Environment variables |
| `extra_args` | `table` | `{}` | Extra CLI arguments |
| `debug_stderr` | `any\|nil` | nil | Debug stderr output |
| `stderr` | `function\|nil` | nil | Stderr callback |
| `hooks` | `table\|nil` | nil | Hook configurations |
| `user` | `string\|nil` | nil | User identifier |
| `include_partial_messages` | `boolean` | false | Include partial messages |
| `agents` | `table\|nil` | nil | Agent definitions |
| `setting_sources` | `table\|nil` | nil | Setting sources |
| `sandbox` | `table\|nil` | nil | Sandbox settings |
| `plugins` | `table` | `{}` | Plugin configurations |
| `max_thinking_tokens` | `number\|nil` | nil | Max thinking tokens |
| `output_format` | `string\|nil` | nil | Output format |
| `enable_file_checkpointing` | `boolean` | false | Enable checkpointing |

#### `AgentDefinition`

Custom agent definition.

| Field | Type | Description |
|-------|------|-------------|
| `description` | `string` | Agent description |
| `prompt` | `string` | Agent prompt |
| `tools` | `table\|nil` | Allowed tools |
| `model` | `string\|nil` | Model (sonnet, opus, haiku, inherit) |

#### `SandboxSettings`

Sandbox configuration.

| Field | Type | Description |
|-------|------|-------------|
| `enabled` | `boolean\|nil` | Enable sandbox |
| `autoAllowBashIfSandboxed` | `boolean\|nil` | Auto-allow bash |
| `excludedCommands` | `table\|nil` | Excluded commands |
| `allowUnsandboxedCommands` | `boolean\|nil` | Allow unsandboxed |
| `network` | `SandboxNetworkConfig\|nil` | Network config |
| `ignoreViolations` | `SandboxIgnoreViolations\|nil` | Ignored violations |
| `enableWeakerNestedSandbox` | `boolean\|nil` | Weaker nested sandbox |

#### `SystemPromptPreset`

System prompt preset.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "preset" |
| `preset` | `string` | Preset name (e.g., "claude_code") |
| `append` | `string\|nil` | Text to append |

#### `ToolsPreset`

Tools preset.

| Field | Type | Description |
|-------|------|-------------|
| `type` | `string` | "preset" |
| `preset` | `string` | Preset name |

---

## Tool Support

### `sdk.tool(name, description, input_schema)`

Create a tool decorator.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string` | Tool name |
| `description` | `string` | Tool description |
| `input_schema` | `table\|nil` | Input JSON Schema or simple type map |

**Returns:** `function(handler) -> SdkMcpTool`

**Example:**

```lua
local add = sdk.tool("add", "Add two numbers", {
  a = "number",
  b = "number",
})(function(args, callback)
  callback(sdk.text_content(tostring(args.a + args.b)))
end)
```

### `sdk.create_tool(name, description, input_schema, handler)`

Create a tool directly.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string` | Tool name |
| `description` | `string` | Tool description |
| `input_schema` | `table\|nil` | Input schema |
| `handler` | `function(args, callback)` | Tool handler |

**Returns:** `SdkMcpTool`

### `sdk.create_sdk_mcp_server(name, version, tools)`

Create an SDK MCP server configuration.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string` | Server name |
| `version` | `string\|table` | Server version or tools array |
| `tools` | `table\|nil` | List of SdkMcpTool |

**Returns:** `McpSdkServerConfig`

**Example:**

```lua
local server = sdk.create_sdk_mcp_server("calc", "1.0.0", { add, multiply })

-- Use in options
sdk.query({
  options = sdk.ClaudeAgentOptions.new({
    mcp_servers = { calc = server },
    allowed_tools = { "mcp__calc__add", "mcp__calc__multiply" },
  }),
})
```

### Response Helpers

#### `sdk.text_content(text)`

Create a text tool response.

```lua
callback(sdk.text_content("Result: 42"))
```

#### `sdk.error_content(message)`

Create an error tool response.

```lua
callback(sdk.error_content("Invalid input"))
```

#### `sdk.image_content(data, mime_type)`

Create an image tool response.

```lua
callback(sdk.image_content(base64_data, "image/png"))
```

### SdkMcpTool

Tool definition class.

| Field | Type | Description |
|-------|------|-------------|
| `name` | `string` | Tool name |
| `description` | `string` | Tool description |
| `input_schema` | `table` | JSON Schema for input |
| `handler` | `function` | Handler function |

### SdkMcpServer

MCP server class.

| Method | Description |
|--------|-------------|
| `SdkMcpServer.new(opts)` | Create server |
| `server:add_tool(tool)` | Add a tool |
| `server:get_tool(name)` | Get tool by name |

---

## Error Types

### `ClaudeSDKError`

Base error class.

| Field | Type | Description |
|-------|------|-------------|
| `message` | `string` | Error message |
| `name` | `string` | Error type name |

### `CLIConnectionError`

Connection failure. Inherits from `ClaudeSDKError`.

### `CLINotFoundError`

CLI executable not found. Inherits from `CLIConnectionError`.

| Field | Type | Description |
|-------|------|-------------|
| `cli_path` | `string\|nil` | Searched path |

### `ProcessError`

Process execution error. Inherits from `ClaudeSDKError`.

| Field | Type | Description |
|-------|------|-------------|
| `exit_code` | `number\|nil` | Exit code |
| `stderr` | `string\|nil` | Stderr output |

### `CLIJSONDecodeError`

JSON parsing error. Inherits from `ClaudeSDKError`.

| Field | Type | Description |
|-------|------|-------------|
| `line` | `string` | Failed line |
| `original_error` | `any` | Original error |

### `MessageParseError`

Message parsing error. Inherits from `ClaudeSDKError`.

| Field | Type | Description |
|-------|------|-------------|
| `data` | `table\|nil` | Failed data |

### `sdk.is_error(obj, error_class)`

Check if object is an error instance.

```lua
if sdk.is_error(err, sdk.CLINotFoundError) then
  print("CLI not found!")
end
```

---

## Constants

### Permission Modes

```lua
sdk.PermissionMode = {
  default = "default",
  acceptEdits = "acceptEdits",
  plan = "plan",
  bypassPermissions = "bypassPermissions",
}
```

### Permission Behaviors

```lua
sdk.PermissionBehavior = {
  allow = "allow",
  deny = "deny",
  ask = "ask",
}
```

### Permission Update Destinations

```lua
sdk.PermissionUpdateDestination = {
  userSettings = "userSettings",
  projectSettings = "projectSettings",
  localSettings = "localSettings",
  session = "session",
}
```

### Hook Events

```lua
sdk.HookEvent = {
  PreToolUse = "PreToolUse",
  PostToolUse = "PostToolUse",
  PostToolUseFailure = "PostToolUseFailure",
  UserPromptSubmit = "UserPromptSubmit",
  Stop = "Stop",
  SubagentStop = "SubagentStop",
  PreCompact = "PreCompact",
}
```

### Setting Sources

```lua
sdk.SettingSource = {
  user = "user",
  project = "project",
  ["local"] = "local",
}
```

### SDK Beta Features

```lua
sdk.SdkBeta = {
  CONTEXT_1M = "context-1m-2025-08-07",
}
```

### Assistant Message Errors

```lua
sdk.AssistantMessageError = {
  authentication_failed = "authentication_failed",
  billing_error = "billing_error",
  rate_limit = "rate_limit",
  invalid_request = "invalid_request",
  server_error = "server_error",
  unknown = "unknown",
}
```

---

## Type Checking Functions

### Generic

| Function | Description |
|----------|-------------|
| `sdk.is_type(value, type_name)` | Check if value has specific type |

### Message Checking

| Function | Description |
|----------|-------------|
| `sdk.is_user_message(msg)` | Check for UserMessage |
| `sdk.is_assistant_message(msg)` | Check for AssistantMessage |
| `sdk.is_system_message(msg)` | Check for SystemMessage |
| `sdk.is_result_message(msg)` | Check for ResultMessage |
| `sdk.is_stream_event(msg)` | Check for StreamEvent |

### Content Block Checking

| Function | Description |
|----------|-------------|
| `sdk.is_text_block(block)` | Check for TextBlock |
| `sdk.is_thinking_block(block)` | Check for ThinkingBlock |
| `sdk.is_tool_use_block(block)` | Check for ToolUseBlock |
| `sdk.is_tool_result_block(block)` | Check for ToolResultBlock |

### Content Extraction

| Function | Description |
|----------|-------------|
| `sdk.get_text(msg)` | Extract all text from AssistantMessage |
| `sdk.get_thinking(msg)` | Extract thinking from AssistantMessage |
| `sdk.get_tool_uses(msg)` | Get all ToolUseBlocks from AssistantMessage |

---

## Version

```lua
sdk.VERSION     -- e.g., "0.1.0"
sdk.__version__ -- alias for VERSION
```
