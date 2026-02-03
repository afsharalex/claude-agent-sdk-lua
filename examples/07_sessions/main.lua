#!/usr/bin/env lua
--- Session Management Example
-- This example demonstrates session management, continuation, and forking.
--
-- Run in Neovim:
--   :luafile examples/07_sessions/main.lua
--
-- Run standalone:
--   lua examples/07_sessions/main.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Session Management Example")
print("==============================================")
print("")

-- Simple session manager
local SessionManager = {}
SessionManager.__index = SessionManager

function SessionManager.new()
  local self = setmetatable({}, SessionManager)
  self.sessions = {}
  return self
end

function SessionManager:create(name)
  local session = {
    name = name,
    id = nil,
    messages = {},
    created = os.time(),
  }
  self.sessions[name] = session
  return session
end

function SessionManager:get(name)
  return self.sessions[name]
end

function SessionManager:query(name, prompt, on_complete)
  local session = self:get(name) or self:create(name)

  print(string.format("\n[Session '%s'] Sending: %s", name, prompt:sub(1, 50)))

  local opts = sdk.ClaudeAgentOptions.new({
    max_turns = 3,
    permission_mode = "plan",
  })

  -- Resume if we have an existing session
  if session.id then
    print(string.format("  -> Resuming session: %s", session.id:sub(1, 20) .. "..."))
    opts.resume = session.id
  end

  sdk.query({
    prompt = prompt,
    options = opts,

    on_message = function(message)
      table.insert(session.messages, message)

      if sdk.is_assistant_message(message) then
        local text = sdk.get_text(message)
        if #text > 0 then
          print(string.format("  Claude: %s", text:sub(1, 100)))
        end
      end
    end,

    on_error = function(err)
      print("  Error: " .. tostring(err))
      if on_complete then on_complete(nil, err) end
    end,

    on_done = function(result)
      session.id = result.session_id
      print(string.format("  -> Session ID: %s", session.id:sub(1, 20) .. "..."))
      print(string.format("  -> Messages: %d, Cost: $%.6f",
        #session.messages,
        result.total_cost_usd or 0
      ))
      if on_complete then on_complete(result, nil) end
    end,
  })
end

function SessionManager:fork(source_name, new_name, prompt, on_complete)
  local source = self:get(source_name)
  if not source or not source.id then
    print("Cannot fork: source session not found or has no ID")
    if on_complete then on_complete(nil, "No source session") end
    return
  end

  local forked = self:create(new_name)
  print(string.format("\n[Forking '%s' -> '%s']", source_name, new_name))

  sdk.query({
    prompt = prompt,
    options = sdk.ClaudeAgentOptions.new({
      resume = source.id,
      fork_session = true,
      max_turns = 3,
      permission_mode = "plan",
    }),

    on_message = function(message)
      table.insert(forked.messages, message)

      if sdk.is_assistant_message(message) then
        local text = sdk.get_text(message)
        if #text > 0 then
          print(string.format("  Claude: %s", text:sub(1, 100)))
        end
      end
    end,

    on_error = function(err)
      print("  Fork error: " .. tostring(err))
      if on_complete then on_complete(nil, err) end
    end,

    on_done = function(result)
      forked.id = result.session_id
      print(string.format("  -> Forked session ID: %s", forked.id:sub(1, 20) .. "..."))
      if on_complete then on_complete(result, nil) end
    end,
  })
end

function SessionManager:list()
  print("\n=== Active Sessions ===")
  for name, session in pairs(self.sessions) do
    print(string.format("  %s: %d messages, ID: %s",
      name,
      #session.messages,
      session.id and (session.id:sub(1, 15) .. "...") or "none"
    ))
  end
  print("")
end

-- Create manager instance
local manager = SessionManager.new()

-- Demo: Multi-session conversation
print("Demo: Managing Multiple Sessions")
print("---------------------------------")

-- Chain of operations using callbacks
local function run_demo()
  -- First session: Ask about a topic
  manager:query("math", "What is the Fibonacci sequence? Explain briefly.", function(result1, err1)
    if err1 then return end

    -- Second session: Different topic
    manager:query("code", "What is a binary search tree? One sentence.", function(result2, err2)
      if err2 then return end

      -- Continue first session
      manager:query("math", "What are the first 10 Fibonacci numbers?", function(result3, err3)
        if err3 then return end

        -- Fork the math session
        manager:fork("math", "math-advanced", "Now explain the golden ratio connection.", function(result4, err4)
          -- List all sessions
          manager:list()

          print("\nDemo complete!")
        end)
      end)
    end)
  end)
end

-- Using the interactive client for session-based queries
local function client_session_demo()
  print("\nDemo: Client with Session IDs")
  print("------------------------------")

  local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Glob" },
    max_turns = 2,
  }))

  local sessions_complete = {}

  client:on_message(function(message)
    if sdk.is_assistant_message(message) then
      local text = sdk.get_text(message)
      if #text > 0 then
        print("  " .. text:sub(1, 80))
      end
    elseif sdk.is_result_message(message) then
      local session_id = message.session_id or "unknown"
      sessions_complete[session_id] = true
      print(string.format("  [Session %s complete]", session_id:sub(1, 15)))
    end
  end)

  client:on_error(function(err)
    print("Client error: " .. tostring(err))
  end)

  client:connect(nil, function(err)
    if err then
      print("Connect failed: " .. tostring(err))
      return
    end

    print("Connected!")

    -- Send queries to different session IDs
    client:query("Hello, session A!", "session-a", function(err)
      if err then print("Query A error: " .. tostring(err)) end
    end)

    client:query("Hello, session B!", "session-b", function(err)
      if err then print("Query B error: " .. tostring(err)) end
    end)

    -- Disconnect after 10 seconds
    local uv = vim and vim.loop or require("luv")
    local timer = uv.new_timer()
    timer:start(10000, 0, function()
      timer:close()
      local do_disconnect = function()
        print("\nDisconnecting client...")
        client:disconnect(function()
          print("Client disconnected")
        end)
      end
      if vim and vim.schedule then
        vim.schedule(do_disconnect)
      else
        do_disconnect()
      end
    end)
  end)
end

-- Run the first demo
run_demo()

-- Schedule the client demo after a delay
local uv = vim and vim.loop or require("luv")
local delay_timer = uv.new_timer()
delay_timer:start(20000, 0, function()
  delay_timer:close()
  if vim and vim.schedule then
    vim.schedule(client_session_demo)
  else
    client_session_demo()
  end
end)

-- Run event loop if not in Neovim
if not vim then
  uv.run()
end
