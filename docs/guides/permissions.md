# Permission Callbacks Guide

This guide explains how to use permission callbacks to control which tools Claude can use and under what conditions.

## Overview

Permission callbacks give you fine-grained control over tool execution:

- **Allow** tools automatically based on rules
- **Deny** dangerous operations
- **Prompt** users for approval
- **Modify** tool inputs before execution
- **Update** persistent permission rules

## Basic Setup

```lua
local sdk = require("claude_agent_sdk")

local function permission_callback(tool_name, input, context, callback)
  -- Decide whether to allow the tool
  if tool_name == "Read" then
    callback(sdk.PermissionResultAllow.new())
  else
    callback(sdk.PermissionResultDeny.new({
      message = "Tool not allowed",
    }))
  end
end

sdk.query({
  prompt = "Read the config file",

  options = sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Write", "Bash" },
    can_use_tool = permission_callback,
  }),

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

## Callback Signature

```lua
function permission_callback(tool_name, input, context, callback)
  -- tool_name: string - Name of the tool being used
  -- input: table - Tool input parameters
  -- context: ToolPermissionContext - Additional context
  -- callback: function - Call with PermissionResultAllow or PermissionResultDeny
end
```

## Allowing Tools

### Simple Allow

```lua
callback(sdk.PermissionResultAllow.new())
```

### Allow with Modified Input

```lua
callback(sdk.PermissionResultAllow.new({
  updated_input = {
    file_path = "/safe/path/" .. input.file_path:match("([^/]+)$"),
  },
}))
```

### Allow with Permission Updates

```lua
callback(sdk.PermissionResultAllow.new({
  updated_permissions = {
    sdk.PermissionUpdate.new({
      type = "addRules",
      rules = {
        sdk.PermissionRuleValue.new({
          tool_name = tool_name,
          rule_content = "allow",
        }),
      },
      destination = "session",
    }),
  },
}))
```

## Denying Tools

### Simple Deny

```lua
callback(sdk.PermissionResultDeny.new({
  message = "This operation is not permitted",
}))
```

### Deny and Interrupt

```lua
callback(sdk.PermissionResultDeny.new({
  message = "Operation blocked for security",
  interrupt = true,  -- Stop the conversation
}))
```

## Context Object

The `ToolPermissionContext` contains:

| Field | Type | Description |
|-------|------|-------------|
| `signal` | any | Signal for async operations |
| `suggestions` | table | Permission suggestions from CLI |

## Common Patterns

### Allowlist Pattern

```lua
local allowed = {
  Read = true,
  Glob = true,
  Grep = true,
}

local function allowlist_callback(tool_name, input, context, callback)
  if allowed[tool_name] then
    callback(sdk.PermissionResultAllow.new())
  else
    callback(sdk.PermissionResultDeny.new({
      message = tool_name .. " is not in the allowlist",
    }))
  end
end
```

### Denylist Pattern

```lua
local denied = {
  Bash = true,
  Write = true,
}

local function denylist_callback(tool_name, input, context, callback)
  if denied[tool_name] then
    callback(sdk.PermissionResultDeny.new({
      message = tool_name .. " is blocked",
    }))
  else
    callback(sdk.PermissionResultAllow.new())
  end
end
```

### Path-Based Permissions

```lua
local function path_callback(tool_name, input, context, callback)
  local path = input.file_path or input.path or ""

  -- Block access to sensitive directories
  if path:match("^/etc/") or path:match("^%.%.") then
    callback(sdk.PermissionResultDeny.new({
      message = "Access to this path is not allowed",
    }))
    return
  end

  -- Allow writes only to specific directories
  if tool_name == "Write" then
    if path:match("^/tmp/") or path:match("^/home/user/projects/") then
      callback(sdk.PermissionResultAllow.new())
    else
      callback(sdk.PermissionResultDeny.new({
        message = "Can only write to /tmp or projects directory",
      }))
    end
    return
  end

  callback(sdk.PermissionResultAllow.new())
end
```

### Command Filtering for Bash

```lua
local dangerous_commands = {
  "rm%s+%-rf",
  "sudo",
  "chmod%s+777",
  "dd%s+if=",
  "> /dev/",
}

local function bash_callback(tool_name, input, context, callback)
  if tool_name ~= "Bash" then
    callback(sdk.PermissionResultAllow.new())
    return
  end

  local command = input.command or ""

  for _, pattern in ipairs(dangerous_commands) do
    if command:match(pattern) then
      callback(sdk.PermissionResultDeny.new({
        message = "Dangerous command pattern detected: " .. pattern,
      }))
      return
    end
  end

  callback(sdk.PermissionResultAllow.new())
end
```

## Interactive User Prompts

### Neovim Integration

```lua
local function interactive_callback(tool_name, input, context, callback)
  -- Auto-allow safe tools
  if tool_name == "Read" or tool_name == "Glob" then
    callback(sdk.PermissionResultAllow.new())
    return
  end

  -- Prompt user for other tools
  vim.schedule(function()
    local prompt = string.format(
      "Allow %s?\n\nInput: %s",
      tool_name,
      vim.inspect(input)
    )

    vim.ui.select({ "Allow", "Deny" }, { prompt = prompt }, function(choice)
      if choice == "Allow" then
        callback(sdk.PermissionResultAllow.new())
      else
        callback(sdk.PermissionResultDeny.new({
          message = "User denied the operation",
        }))
      end
    end)
  end)
end
```

### CLI Prompt (Standalone Lua)

```lua
local function cli_prompt_callback(tool_name, input, context, callback)
  io.write(string.format("\nAllow %s? [y/n]: ", tool_name))
  io.flush()

  local answer = io.read("*l")

  if answer and answer:lower() == "y" then
    callback(sdk.PermissionResultAllow.new())
  else
    callback(sdk.PermissionResultDeny.new({
      message = "User denied",
    }))
  end
end
```

## Permission Modes

Set the overall permission mode:

```lua
sdk.ClaudeAgentOptions.new({
  permission_mode = "default",  -- Normal checking
  -- permission_mode = "acceptEdits",  -- Auto-accept edits
  -- permission_mode = "plan",  -- Planning mode
  -- permission_mode = "bypassPermissions",  -- Skip all checks
})
```

The callback is still invoked regardless of mode, allowing you to enforce additional restrictions.

## Combining with Hooks

Permission callbacks work alongside hooks:

```lua
-- Callback for allow/deny decisions
local function permission_callback(tool_name, input, context, callback)
  callback(sdk.PermissionResultAllow.new())
end

-- Hook for logging/modification
local function pre_hook(input, tool_use_id, context, callback)
  print("Tool about to run: " .. input.tool_name)
  callback(sdk.SyncHookJSONOutput.new({ continue_ = true }))
end

sdk.query({
  options = sdk.ClaudeAgentOptions.new({
    can_use_tool = permission_callback,
    hooks = {
      PreToolUse = {
        sdk.HookMatcher.new({ hooks = { pre_hook } }),
      },
    },
  }),
})
```

## Complete Example

```lua
local sdk = require("claude_agent_sdk")

-- Permission state
local session_permissions = {}

local function smart_permission_callback(tool_name, input, context, callback)
  -- Check session cache
  local cache_key = tool_name .. ":" .. (input.file_path or input.command or "default")
  if session_permissions[cache_key] then
    callback(session_permissions[cache_key])
    return
  end

  -- Always allow read-only operations
  if tool_name == "Read" or tool_name == "Glob" or tool_name == "Grep" then
    local result = sdk.PermissionResultAllow.new()
    session_permissions[cache_key] = result
    callback(result)
    return
  end

  -- Block dangerous operations
  if tool_name == "Bash" then
    local command = input.command or ""
    if command:match("rm%s") or command:match("sudo") then
      callback(sdk.PermissionResultDeny.new({
        message = "Dangerous bash command blocked",
        interrupt = false,
      }))
      return
    end
  end

  -- For file modifications, check path
  if tool_name == "Write" or tool_name == "Edit" then
    local path = input.file_path or ""

    -- Allow temp directory
    if path:match("^/tmp/") then
      callback(sdk.PermissionResultAllow.new())
      return
    end

    -- Allow project directory
    local cwd = os.getenv("PWD") or "."
    if path:match("^" .. cwd) then
      callback(sdk.PermissionResultAllow.new())
      return
    end

    -- Deny everything else
    callback(sdk.PermissionResultDeny.new({
      message = "Can only modify files in /tmp or project directory",
    }))
    return
  end

  -- Default: allow
  callback(sdk.PermissionResultAllow.new())
end

sdk.query({
  prompt = [[
    Please do the following:
    1. List files in the current directory
    2. Read the README.md
    3. Create a summary in /tmp/summary.txt
  ]],

  options = sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Write", "Glob", "Bash" },
    can_use_tool = smart_permission_callback,
    max_turns = 10,
  }),

  on_message = function(msg)
    if sdk.is_assistant_message(msg) then
      print(sdk.get_text(msg))
    end
  end,

  on_done = function(result)
    print("\nPermissions granted this session:")
    for key, _ in pairs(session_permissions) do
      print("  - " .. key)
    end
  end,
})
```

## Best Practices

1. **Be specific** - Grant minimum necessary permissions
2. **Cache decisions** - Avoid repeated prompts for the same operation
3. **Log denials** - Help debug unexpected behavior
4. **Use vim.schedule** - For Neovim UI operations in callbacks
5. **Handle all tools** - Always call the callback, even for unexpected tools
6. **Consider context** - Use the context suggestions when available
