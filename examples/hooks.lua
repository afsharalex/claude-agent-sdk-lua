#!/usr/bin/env lua
--- Hooks Example
-- This example demonstrates using hooks to intercept and modify tool execution.
--
-- Run in Neovim:
--   :luafile examples/hooks.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Hooks Example")
print("=================================")
print("")

-- Pre-tool-use hook for logging
local function pre_tool_hook(input, tool_use_id, context, callback)
  print(string.format("\n[PreToolUse] Tool: %s", input.tool_name))

  -- Log the input
  if input.tool_input then
    for k, v in pairs(input.tool_input) do
      print(string.format("  %s: %s", k, tostring(v)))
    end
  end

  -- Allow the tool to proceed
  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
    hookSpecificOutput = sdk.PreToolUseHookSpecificOutput.new({
      permissionDecision = "allow",
    }),
  }))
end

-- Post-tool-use hook for logging
local function post_tool_hook(input, tool_use_id, context, callback)
  print(string.format("\n[PostToolUse] Tool: %s completed", input.tool_name))

  -- Optionally add context for Claude
  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
    hookSpecificOutput = sdk.PostToolUseHookSpecificOutput.new({
      additionalContext = "Tool execution logged.",
    }),
  }))
end

-- User prompt submit hook
local function prompt_hook(input, tool_use_id, context, callback)
  print(string.format("\n[UserPromptSubmit] Prompt: %s", input.prompt:sub(1, 50) .. "..."))

  -- Continue with the prompt
  callback(sdk.SyncHookJSONOutput.new({
    continue_ = true,
  }))
end

-- Run a query with hooks
sdk.query({
  prompt = "Please read the README.md file and summarize it briefly.",

  options = sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Glob" },
    max_turns = 5,

    -- Configure hooks
    hooks = {
      PreToolUse = {
        sdk.HookMatcher.new({
          matcher = nil,  -- Match all tools
          hooks = { pre_tool_hook },
          timeout = 30,
        }),
      },
      PostToolUse = {
        sdk.HookMatcher.new({
          hooks = { post_tool_hook },
        }),
      },
      UserPromptSubmit = {
        sdk.HookMatcher.new({
          hooks = { prompt_hook },
        }),
      },
    },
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
    print("\n=================================")
    print("Hooks example complete!")
  end,
})

-- Run event loop if not in Neovim
if not vim then
  local uv = require("luv")
  uv.run()
end
