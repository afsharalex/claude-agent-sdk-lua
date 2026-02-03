#!/usr/bin/env lua
--- Streaming Client Example
-- This example demonstrates using ClaudeSDKClient for interactive conversations.
--
-- Run in Neovim:
--   :luafile examples/streaming_client.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Interactive Client Example")
print("=============================================")
print("")

-- Create a client with custom options
local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
  -- Allow read operations only
  allowed_tools = { "Read", "Glob", "Grep" },
  -- Set working directory
  cwd = vim and vim.fn.getcwd() or os.getenv("PWD"),
  -- Debug mode
  debug_stderr = true,
}))

-- Track conversation state
local turn_count = 0
local messages_received = 0

-- Set up message handler
client:on_message(function(message)
  messages_received = messages_received + 1

  if sdk.is_assistant_message(message) then
    local text = sdk.get_text(message)
    if #text > 0 then
      print("")
      print("Claude: " .. text)
    end

    -- Show tool uses
    for _, tool in ipairs(sdk.get_tool_uses(message)) do
      print(string.format("  -> Using tool: %s", tool.name))
    end
  elseif sdk.is_result_message(message) then
    turn_count = turn_count + 1
    print("")
    print(string.format("[Turn %d complete, %d messages, cost: $%.6f]",
      turn_count,
      messages_received,
      message.total_cost_usd or 0
    ))
    messages_received = 0
  elseif sdk.is_system_message(message) then
    print(string.format("[System: %s]", message.subtype))
  end
end)

-- Set up error handler
client:on_error(function(err)
  print("Error: " .. tostring(err))
end)

-- Set up exit handler
client:on_exit(function(code, signal)
  print(string.format("[Process exited: code=%s, signal=%s]", tostring(code), tostring(signal)))
end)

-- Connect and start conversation
print("Connecting to Claude...")
client:connect("Hello! Can you list the Lua files in the current directory?", function(err)
  if err then
    print("Failed to connect: " .. tostring(err))
    return
  end

  print("Connected!")

  -- After some time, send a follow-up
  local uv = vim and vim.loop or require("luv")
  local timer = uv.new_timer()
  timer:start(10000, 0, function()  -- Wait 10 seconds
    timer:close()

    -- Schedule in vim context if available
    local function do_followup()
      if client:is_connected() then
        print("")
        print("User: Now tell me about the contents of init.lua")
        client:query("Now tell me about the contents of init.lua", function(query_err)
          if query_err then
            print("Query error: " .. tostring(query_err))
          end
        end)
      end
    end

    if vim and vim.schedule then
      vim.schedule(do_followup)
    else
      do_followup()
    end
  end)

  -- Disconnect after 30 seconds
  local disconnect_timer = uv.new_timer()
  disconnect_timer:start(30000, 0, function()
    disconnect_timer:close()

    local function do_disconnect()
      print("")
      print("Disconnecting...")
      client:disconnect(function()
        print("Disconnected!")
      end)
    end

    if vim and vim.schedule then
      vim.schedule(do_disconnect)
    else
      do_disconnect()
    end
  end)
end)

-- Run event loop if not in Neovim
if not vim then
  local uv = require("luv")
  uv.run()
end
