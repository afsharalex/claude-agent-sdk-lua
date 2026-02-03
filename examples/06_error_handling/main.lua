#!/usr/bin/env lua
--- Error Handling Example
-- This example demonstrates robust error handling patterns with the SDK.
--
-- Run in Neovim:
--   :luafile examples/06_error_handling/main.lua
--
-- Run standalone:
--   lua examples/06_error_handling/main.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Error Handling Example")
print("==========================================")
print("")

-- Error handler that identifies error types
local function handle_error(context, err)
  local msg = string.format("[%s] ", context)

  if sdk.is_error(err, sdk.CLINotFoundError) then
    msg = msg .. "CLI not found!"
    msg = msg .. "\nInstall with: npm install -g @anthropic-ai/claude-code"
    if err.cli_path then
      msg = msg .. "\nSearched path: " .. err.cli_path
    end
  elseif sdk.is_error(err, sdk.CLIConnectionError) then
    msg = msg .. "Connection error: " .. (err.message or "unknown")
  elseif sdk.is_error(err, sdk.ProcessError) then
    msg = msg .. "Process error"
    if err.exit_code then
      msg = msg .. " (code " .. tostring(err.exit_code) .. ")"
    end
    if err.stderr and #err.stderr > 0 then
      msg = msg .. "\nStderr: " .. err.stderr:sub(1, 200)
    end
  elseif sdk.is_error(err, sdk.CLIJSONDecodeError) then
    msg = msg .. "JSON decode error: " .. (err.message or "unknown")
    if err.line then
      msg = msg .. "\nFailed line: " .. err.line:sub(1, 100)
    end
  elseif sdk.is_error(err, sdk.MessageParseError) then
    msg = msg .. "Message parse error: " .. (err.message or "unknown")
  else
    msg = msg .. "Unknown error: " .. tostring(err)
  end

  print(msg)
  print("")
end

-- Query with retry logic
local function query_with_retry(prompt, max_retries)
  max_retries = max_retries or 2
  local attempt = 0

  local function try_query()
    attempt = attempt + 1
    print(string.format("Attempt %d of %d...", attempt, max_retries + 1))

    sdk.query({
      prompt = prompt,

      options = sdk.ClaudeAgentOptions.new({
        max_turns = 1,
        permission_mode = "plan",
      }),

      on_error = function(err)
        handle_error("Query", err)

        -- Retry on connection errors
        if attempt <= max_retries and sdk.is_error(err, sdk.CLIConnectionError) then
          print("Retrying in " .. attempt .. " seconds...")
          local uv = vim and vim.loop or require("luv")
          local timer = uv.new_timer()
          timer:start(attempt * 1000, 0, function()
            timer:close()
            if vim and vim.schedule then
              vim.schedule(try_query)
            else
              try_query()
            end
          end)
        else
          print("Query failed after " .. attempt .. " attempts")
        end
      end,

      on_message = function(message)
        if sdk.is_assistant_message(message) then
          -- Check for API-level errors
          if message.error then
            print("[API Error] " .. message.error)

            if message.error == sdk.AssistantMessageError.rate_limit then
              print("  -> Rate limited, wait before retrying")
            elseif message.error == sdk.AssistantMessageError.authentication_failed then
              print("  -> Run 'claude' to re-authenticate")
            elseif message.error == sdk.AssistantMessageError.billing_error then
              print("  -> Check your Anthropic account")
            end
          else
            local text = sdk.get_text(message)
            if #text > 0 then
              print("Claude: " .. text)
            end
          end
        elseif sdk.is_system_message(message) then
          print("[System] " .. message.subtype)
        end
      end,

      on_done = function(result)
        print("")
        if result.is_error then
          print("Query ended with error: " .. (result.result or "unknown"))
        else
          print(string.format("Success! Turns: %d, Cost: $%.6f",
            result.num_turns,
            result.total_cost_usd or 0
          ))
        end
      end,
    })
  end

  try_query()
end

-- Interactive client with error recovery
local function create_resilient_client()
  print("Creating resilient client...")

  local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Glob" },
    cwd = vim and vim.fn.getcwd() or os.getenv("PWD"),
    max_turns = 3,
  }))

  -- Track connection state
  local connected = false
  local reconnecting = false

  -- Error handler
  client:on_error(function(err)
    handle_error("Client", err)

    -- Attempt reconnection on unexpected disconnects
    if not reconnecting and sdk.is_error(err, sdk.ProcessError) then
      print("Attempting to recover...")
      reconnecting = true

      -- In a real app, you might try to reconnect
      -- For this example, we just clean up
      client:disconnect(function()
        reconnecting = false
        print("Disconnected")
      end)
    end
  end)

  -- Exit handler
  client:on_exit(function(code, signal)
    connected = false
    print(string.format("[Exit] code=%s, signal=%s",
      tostring(code), tostring(signal)))

    if code ~= 0 and not reconnecting then
      print("Unexpected exit - connection lost")
    end
  end)

  -- Message handler
  client:on_message(function(message)
    if sdk.is_assistant_message(message) then
      if message.error then
        print("[API Error] " .. message.error)
      else
        local text = sdk.get_text(message)
        if #text > 0 then
          print("Claude: " .. text)
        end
      end
    elseif sdk.is_result_message(message) then
      print(string.format("[Turn complete - Cost: $%.6f]",
        message.total_cost_usd or 0
      ))
    end
  end)

  -- Connect with error handling
  print("Connecting...")
  client:connect("Hello! Please list the Lua files in the current directory.", function(err)
    if err then
      handle_error("Connect", err)
      return
    end

    connected = true
    print("Connected successfully!")

    -- Schedule disconnect after 15 seconds
    local uv = vim and vim.loop or require("luv")
    local timer = uv.new_timer()
    timer:start(15000, 0, function()
      timer:close()
      if vim and vim.schedule then
        vim.schedule(function()
          if client:is_connected() then
            print("\nDisconnecting...")
            client:disconnect()
          end
        end)
      else
        if client:is_connected() then
          print("\nDisconnecting...")
          client:disconnect()
        end
      end
    end)
  end)
end

-- Run the examples
print("=== Example 1: Query with Retry ===")
print("")
query_with_retry("What is 2 + 2? Answer briefly.")

print("")
print("=== Example 2: Resilient Client ===")
print("")

-- Delay second example to avoid overlap
local uv = vim and vim.loop or require("luv")
local delay_timer = uv.new_timer()
delay_timer:start(5000, 0, function()
  delay_timer:close()
  if vim and vim.schedule then
    vim.schedule(create_resilient_client)
  else
    create_resilient_client()
  end
end)

-- Run event loop if not in Neovim
if not vim then
  uv.run()
end
