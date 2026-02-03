#!/usr/bin/env lua
--- MCP Tools Example
-- This example demonstrates creating custom MCP tools with the SDK.
--
-- Run in Neovim:
--   :luafile examples/mcp_tools.lua

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - MCP Tools Example")
print("=====================================")
print("")

-- Create tools using the tool() decorator pattern
local add = sdk.tool("add", "Add two numbers together", {
  a = "number",
  b = "number",
})(function(args, callback)
  local result = args.a + args.b
  print(string.format("  [Calculator] %s + %s = %s", args.a, args.b, result))
  callback(sdk.text_content(tostring(result)))
end)

local multiply = sdk.tool("multiply", "Multiply two numbers", {
  a = "number",
  b = "number",
})(function(args, callback)
  local result = args.a * args.b
  print(string.format("  [Calculator] %s * %s = %s", args.a, args.b, result))
  callback(sdk.text_content(tostring(result)))
end)

local divide = sdk.tool("divide", "Divide two numbers", {
  numerator = "number",
  denominator = "number",
})(function(args, callback)
  if args.denominator == 0 then
    callback(sdk.error_content("Cannot divide by zero"))
    return
  end
  local result = args.numerator / args.denominator
  print(string.format("  [Calculator] %s / %s = %s", args.numerator, args.denominator, result))
  callback(sdk.text_content(tostring(result)))
end)

-- Create an SDK MCP server with these tools
local calculator = sdk.create_sdk_mcp_server("calculator", "1.0.0", {
  add,
  multiply,
  divide,
})

print("Created calculator MCP server with tools:")
print("  - mcp__calculator__add")
print("  - mcp__calculator__multiply")
print("  - mcp__calculator__divide")
print("")

-- Use the calculator in a query
sdk.query({
  prompt = "Please calculate (15 + 27) * 3, showing each step.",

  options = sdk.ClaudeAgentOptions.new({
    -- Register the MCP server
    mcp_servers = {
      calculator = calculator,
    },
    -- Allow the calculator tools
    allowed_tools = {
      "mcp__calculator__add",
      "mcp__calculator__multiply",
      "mcp__calculator__divide",
    },
    -- Limit turns
    max_turns = 5,
  }),

  on_message = function(message)
    if sdk.is_assistant_message(message) then
      local text = sdk.get_text(message)
      if #text > 0 then
        print("")
        print("Claude: " .. text)
      end
    end
  end,

  on_error = function(err)
    print("Error: " .. tostring(err))
  end,

  on_done = function(result)
    print("")
    print("=====================================")
    print(string.format("Complete! Cost: $%.6f", result.total_cost_usd or 0))
  end,
})

-- Run event loop if not in Neovim
if not vim then
  local uv = require("luv")
  uv.run()
end
