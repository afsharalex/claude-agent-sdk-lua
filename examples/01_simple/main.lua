#!/usr/bin/env lua
--- Quick Start Example for Claude Agent SDK
-- This example demonstrates basic usage of the SDK.
--
-- Run in Neovim:
--   :luafile examples/quick_start.lua
--
-- Run standalone (requires luv and cjson):
--   lua examples/quick_start.lua

-- Add the SDK to package path
package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK v" .. sdk.VERSION)
print("===============================")
print("")

-- Simple one-shot query
sdk.query({
  prompt = "What is 2 + 2? Please answer in one sentence.",

  options = sdk.ClaudeAgentOptions.new({
    -- Limit to 1 turn for a simple answer
    max_turns = 1,
    -- Use plan mode for safer execution
    permission_mode = "plan",
  }),

  on_message = function(message)
    if sdk.is_assistant_message(message) then
      -- Extract and print text content
      local text = sdk.get_text(message)
      if #text > 0 then
        print("Claude: " .. text)
      end

      -- Show any tool uses
      local tool_uses = sdk.get_tool_uses(message)
      for _, tool in ipairs(tool_uses) do
        print(string.format("  [Tool: %s]", tool.name))
      end
    elseif sdk.is_system_message(message) then
      print(string.format("[System: %s]", message.subtype))
    end
  end,

  on_error = function(err)
    print("Error: " .. tostring(err))
  end,

  on_done = function(result)
    print("")
    print("===============================")
    print(string.format("Done! Turns: %d, Cost: $%.6f",
      result.num_turns,
      result.total_cost_usd or 0
    ))
  end,
})

-- Note: In Neovim, the event loop is already running.
-- In standalone Lua with luv, you need to run the event loop:
if not vim then
  local uv = require("luv")
  uv.run()
end
