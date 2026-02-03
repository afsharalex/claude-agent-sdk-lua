#!/usr/bin/env lua
--- Permission Callback Example
-- This example demonstrates using permission callbacks to control tool access.
--
-- Run in Neovim:
--   :luafile examples/permission_callback.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Permission Callback Example")
print("==============================================")
print("")

-- Define which tools are allowed without prompting
local auto_allowed_tools = {
  Read = true,
  Glob = true,
  Grep = true,
}

-- Define tools that are always denied
local denied_tools = {
  Bash = true,  -- No bash commands
}

-- Permission callback function
local function permission_callback(tool_name, input, context, callback)
  print(string.format("\n[Permission Request] Tool: %s", tool_name))

  -- Auto-allow safe tools
  if auto_allowed_tools[tool_name] then
    print("  -> Auto-allowed (safe tool)")
    callback(sdk.PermissionResultAllow.new())
    return
  end

  -- Auto-deny dangerous tools
  if denied_tools[tool_name] then
    print("  -> Auto-denied (blocked tool)")
    callback(sdk.PermissionResultDeny.new({
      message = "This tool is not allowed",
    }))
    return
  end

  -- For Write operations, check the path
  if tool_name == "Write" then
    local path = input.file_path or ""
    print(string.format("  Path: %s", path))

    -- Only allow writes to /tmp
    if path:match("^/tmp/") then
      print("  -> Allowed (writing to /tmp)")
      callback(sdk.PermissionResultAllow.new())
    else
      print("  -> Denied (not in /tmp)")
      callback(sdk.PermissionResultDeny.new({
        message = "Can only write to /tmp directory",
      }))
    end
    return
  end

  -- For Edit operations, require user confirmation
  if tool_name == "Edit" then
    local path = input.file_path or ""
    print(string.format("  Path: %s", path))

    -- In a real application, you would prompt the user
    -- For this example, we'll allow edits to specific file types
    if path:match("%.lua$") or path:match("%.txt$") then
      print("  -> Allowed (editable file type)")
      callback(sdk.PermissionResultAllow.new())
    else
      print("  -> Denied (protected file type)")
      callback(sdk.PermissionResultDeny.new({
        message = "Can only edit .lua and .txt files",
      }))
    end
    return
  end

  -- Default: allow other tools
  print("  -> Allowed (default)")
  callback(sdk.PermissionResultAllow.new())
end

-- Run a query with permission callback
sdk.query({
  prompt = [[
    Please do the following:
    1. List the files in the current directory
    2. Read the README.md file if it exists
    3. Try to run 'ls -la' command
    4. Create a file at /tmp/test.txt
  ]],

  options = sdk.ClaudeAgentOptions.new({
    -- Enable multiple tools
    allowed_tools = { "Read", "Write", "Edit", "Glob", "Grep", "Bash" },
    -- Set permission callback
    can_use_tool = permission_callback,
    -- Limit turns
    max_turns = 10,
  }),

  on_message = function(message)
    if sdk.is_assistant_message(message) then
      local text = sdk.get_text(message)
      if #text > 0 then
        print("\nClaude: " .. text)
      end
    end
  end,

  on_error = function(err)
    print("\nError: " .. tostring(err))
  end,

  on_done = function(result)
    print("\n==============================================")
    print(string.format("Complete! Turns: %d, Cost: $%.6f",
      result.num_turns,
      result.total_cost_usd or 0
    ))
  end,
})

-- Run event loop if not in Neovim
if not vim then
  local uv = require("luv")
  uv.run()
end
