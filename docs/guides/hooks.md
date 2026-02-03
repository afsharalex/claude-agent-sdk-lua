# Hooks System Guide

This guide explains how to use hooks to intercept, monitor, and modify tool execution and other SDK events.

## Overview

Hooks allow you to:

- **Monitor** tool usage and prompts
- **Modify** tool inputs before execution
- **Control** whether tools are allowed to run
- **React** to tool completions and failures
- **Add context** to guide Claude's behavior

## Hook Events

| Event | When Triggered | Can Modify |
|-------|---------------|------------|
| `PreToolUse` | Before a tool runs | Input, permission decision |
| `PostToolUse` | After successful execution | Add context |
| `PostToolUseFailure` | After failed execution | Add context |
| `UserPromptSubmit` | When user sends prompt | Add context |
| `Stop` | When conversation stops | Continue decision |
| `SubagentStop` | When subagent stops | Continue decision |
| `PreCompact` | Before context compaction | Custom instructions |

## Basic Hook Setup

```lua
local sdk = require("claude_agent_sdk")

sdk.query({
  prompt = "Read the README file",

  options = sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Glob" },

    hooks = {
      PreToolUse = {
        sdk.HookMatcher.new({
          hooks = { my_pre_hook },
        }),
      },
      PostToolUse = {
        sdk.HookMatcher.new({
          hooks = { my_post_hook },
        }),
      },
    },
  }),

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

## Hook Function Signature

All hooks receive:

```lua
function my_hook(input, tool_use_id, context, callback)
  -- input: Hook-specific input (PreToolUseHookInput, etc.)
  -- tool_use_id: ID of the tool use (may be nil for some hooks)
  -- context: HookContext with signal for async ops
  -- callback: function(output) to return result
end
```

## PreToolUse Hook

Triggered before a tool executes.

### Input Fields

| Field | Type | Description |
|-------|------|-------------|
| `hook_event_name` | string | "PreToolUse" |
| `tool_name` | string | Name of the tool |
| `tool_input` | table | Tool input parameters |
| `session_id` | string | Session ID |
| `transcript_path` | string | Path to transcript |
| `cwd` | string | Working directory |
| `permission_mode` | string | Current permission mode |

### Example: Logging

```lua
local function log_tool_use(input, tool_use_id, context, callback)
  print(string.format("[%s] Tool: %s", os.date("%H:%M:%S"), input.tool_name))

  -- Allow the tool to proceed
  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
  }))
end
```

### Example: Permission Control

```lua
local function permission_hook(input, tool_use_id, context, callback)
  -- Block certain tools
  if input.tool_name == "Bash" then
    callback(sdk.SyncHookJSONOutput.new({
      continue_ = true,
      hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
        permissionDecision = "deny",
        permissionDecisionReason = "Bash commands are not allowed",
      }),
    }))
    return
  end

  -- Allow others
  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
    hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
      permissionDecision = "allow",
    }),
  }))
end
```

### Example: Modify Input

```lua
local function sanitize_paths(input, tool_use_id, context, callback)
  if input.tool_name == "Write" and input.tool_input.file_path then
    -- Force all writes to /tmp
    local updated_input = vim.tbl_deep_extend("force", {}, input.tool_input)
    local filename = input.tool_input.file_path:match("([^/]+)$")
    updated_input.file_path = "/tmp/" .. filename

    callback(sdk.SyncHookJSONOutput.new({
      continue_ = true,
      hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
        permissionDecision = "allow",
        updatedInput = updated_input,
      }),
    }))
    return
  end

  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end
```

## PostToolUse Hook

Triggered after successful tool execution.

### Input Fields

| Field | Type | Description |
|-------|------|-------------|
| `hook_event_name` | string | "PostToolUse" |
| `tool_name` | string | Name of the tool |
| `tool_input` | table | Tool input parameters |
| `tool_response` | any | Tool's response |

### Example: Add Context

```lua
local function add_context_hook(input, tool_use_id, context, callback)
  if input.tool_name == "Read" then
    callback(sdk.SyncHookJSONOutput.new({
      continue_ = true,
      hookSpecificOutput = sdk.PostToolUseHookSpecificOutput.new({
        additionalContext = "Remember to check for syntax errors in the code.",
      }),
    }))
    return
  end

  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end
```

## PostToolUseFailure Hook

Triggered when a tool fails.

### Input Fields

| Field | Type | Description |
|-------|------|-------------|
| `hook_event_name` | string | "PostToolUseFailure" |
| `tool_name` | string | Name of the tool |
| `tool_input` | table | Tool input parameters |
| `tool_use_id` | string | Tool use ID |
| `error` | string | Error message |
| `is_interrupt` | boolean | Whether it was an interrupt |

### Example

```lua
local function handle_failure(input, tool_use_id, context, callback)
  print("Tool failed: " .. input.tool_name)
  print("Error: " .. input.error)

  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
    hookSpecificOutput = sdk.PostToolUseFailureHookSpecificOutput.new({
      additionalContext = "Tool failed, consider an alternative approach.",
    }),
  }))
end
```

## UserPromptSubmit Hook

Triggered when the user sends a prompt.

### Input Fields

| Field | Type | Description |
|-------|------|-------------|
| `hook_event_name` | string | "UserPromptSubmit" |
| `prompt` | string | The submitted prompt |

### Example

```lua
local function log_prompts(input, tool_use_id, context, callback)
  -- Log user prompts
  local file = io.open("/tmp/prompt_log.txt", "a")
  if file then
    file:write(os.date() .. ": " .. input.prompt .. "\n")
    file:close()
  end

  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end
```

## Hook Matchers

### Match All Tools

```lua
sdk.HookMatcher.new({
  matcher = nil,  -- nil matches all
  hooks = { my_hook },
})
```

### Match Specific Tools

```lua
sdk.HookMatcher.new({
  matcher = "Read|Write|Edit",  -- Regex pattern
  hooks = { file_ops_hook },
})

sdk.HookMatcher.new({
  matcher = "Bash",  -- Exact match
  hooks = { bash_hook },
})
```

### With Timeout

```lua
sdk.HookMatcher.new({
  matcher = nil,
  hooks = { slow_hook },
  timeout = 30,  -- 30 second timeout
})
```

## Multiple Hooks

Hooks run in order:

```lua
hooks = {
  PreToolUse = {
    sdk.HookMatcher.new({
      hooks = { logging_hook, permission_hook },
    }),
  },
}
```

Multiple matchers:

```lua
hooks = {
  PreToolUse = {
    -- First matcher for file tools
    sdk.HookMatcher.new({
      matcher = "Read|Write|Edit",
      hooks = { file_hook },
    }),
    -- Second matcher for all tools
    sdk.HookMatcher.new({
      matcher = nil,
      hooks = { general_hook },
    }),
  },
}
```

## Blocking Operations

### Stop Execution

```lua
callback(sdk.SyncHookJSONOutput.new({
  continue_ = false,  -- Stop the operation
  stopReason = "User cancelled",
}))
```

### Block Tool

```lua
callback(sdk.SyncHookJSONOutput.new({
  decision = "block",
  reason = "This operation is not permitted",
}))
```

## Complete Example

```lua
local sdk = require("claude_agent_sdk")

-- Track tool usage statistics
local tool_stats = {}

local function stats_hook(input, tool_use_id, context, callback)
  tool_stats[input.tool_name] = (tool_stats[input.tool_name] or 0) + 1
  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end

-- Enforce file safety
local function safety_hook(input, tool_use_id, context, callback)
  if input.tool_name == "Write" or input.tool_name == "Edit" then
    local path = input.tool_input.file_path or ""

    -- Block writes to sensitive directories
    if path:match("^/etc/") or path:match("^/usr/") then
      callback(sdk.SyncHookJSONOutput.new({
        continue_ = true,
        hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
          permissionDecision = "deny",
          permissionDecisionReason = "Cannot modify system directories",
        }),
      }))
      return
    end
  end

  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
    hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
      permissionDecision = "allow",
    }),
  }))
end

-- Log completions
local function completion_hook(input, tool_use_id, context, callback)
  print(string.format("✓ %s completed", input.tool_name))
  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end

sdk.query({
  prompt = "Create a test file and read it back",

  options = sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Write", "Glob" },

    hooks = {
      PreToolUse = {
        sdk.HookMatcher.new({
          hooks = { stats_hook, safety_hook },
        }),
      },
      PostToolUse = {
        sdk.HookMatcher.new({
          hooks = { completion_hook },
        }),
      },
    },
  }),

  on_message = function(msg)
    if sdk.is_assistant_message(msg) then
      print(sdk.get_text(msg))
    end
  end,

  on_done = function(result)
    print("\nTool usage statistics:")
    for tool, count in pairs(tool_stats) do
      print(string.format("  %s: %d calls", tool, count))
    end
  end,
})
```

## Best Practices

1. **Keep hooks fast** - Long-running hooks delay responses
2. **Always call callback** - Forgetting to call it will hang
3. **Use specific matchers** - Avoid running hooks unnecessarily
4. **Handle errors gracefully** - Hooks shouldn't crash the process
5. **Be careful with modifications** - Changing inputs can have unintended effects
