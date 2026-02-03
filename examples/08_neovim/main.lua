#!/usr/bin/env lua
--- Neovim Integration Example
-- This example demonstrates Neovim-specific integration patterns.
--
-- Run in Neovim:
--   :luafile examples/08_neovim/main.lua
--
-- Note: This example requires Neovim and will not run in standalone Lua.

-- Check if running in Neovim
if not vim then
  print("This example requires Neovim. Run with :luafile in Neovim.")
  return
end

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local sdk = require("claude_agent_sdk")

print("Claude Agent SDK - Neovim Integration Example")
print("==============================================")
print("")

-- Helper: Display messages in Neovim
local function notify(msg, level)
  level = level or vim.log.levels.INFO
  vim.schedule(function()
    vim.notify(msg, level, { title = "Claude SDK" })
  end)
end

-- Helper: Write to a scratch buffer
local function write_to_buffer(bufnr, lines)
  vim.schedule(function()
    vim.api.nvim_buf_set_option(bufnr, "modifiable", true)
    vim.api.nvim_buf_set_lines(bufnr, -1, -1, false, lines)
    vim.api.nvim_buf_set_option(bufnr, "modifiable", false)
  end)
end

-- Create a scratch buffer for output
local function create_output_buffer()
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_option(bufnr, "buftype", "nofile")
  vim.api.nvim_buf_set_option(bufnr, "bufhidden", "wipe")
  vim.api.nvim_buf_set_name(bufnr, "Claude Output")

  -- Open in a split
  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, bufnr)

  -- Set initial content
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
    "Claude Agent SDK Output",
    "=======================",
    "",
  })
  vim.api.nvim_buf_set_option(bufnr, "modifiable", false)

  return bufnr
end

-- Example 1: Query with buffer output
local function example_buffer_output()
  notify("Starting buffer output example...")

  local bufnr = create_output_buffer()

  sdk.query({
    prompt = "List 5 interesting facts about Lua programming language. Be brief.",

    options = sdk.ClaudeAgentOptions.new({
      max_turns = 1,
      permission_mode = "plan",
    }),

    on_message = function(message)
      if sdk.is_assistant_message(message) then
        local text = sdk.get_text(message)
        if #text > 0 then
          -- Split text into lines and write to buffer
          local lines = vim.split(text, "\n")
          write_to_buffer(bufnr, lines)
        end
      end
    end,

    on_error = function(err)
      notify("Error: " .. tostring(err), vim.log.levels.ERROR)
    end,

    on_done = function(result)
      write_to_buffer(bufnr, {
        "",
        string.format("--- Done (Cost: $%.6f) ---", result.total_cost_usd or 0),
      })
      notify("Query complete!")
    end,
  })
end

-- Example 2: Interactive permission prompts
local function example_interactive_permissions()
  notify("Starting interactive permissions example...")

  local function permission_callback(tool_name, input, context, callback)
    -- Auto-allow read operations
    if tool_name == "Read" or tool_name == "Glob" or tool_name == "Grep" then
      callback(sdk.PermissionResultAllow.new())
      return
    end

    -- Prompt user for other operations
    vim.schedule(function()
      local prompt_text = string.format("Allow tool '%s'?", tool_name)
      if input.file_path then
        prompt_text = prompt_text .. "\nPath: " .. input.file_path
      end

      vim.ui.select({ "Allow", "Deny" }, {
        prompt = prompt_text,
      }, function(choice)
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

  sdk.query({
    prompt = "Read the README.md file and summarize it briefly.",

    options = sdk.ClaudeAgentOptions.new({
      allowed_tools = { "Read", "Glob", "Write" },
      can_use_tool = permission_callback,
      max_turns = 3,
      cwd = vim.fn.getcwd(),
    }),

    on_message = function(message)
      if sdk.is_assistant_message(message) then
        local text = sdk.get_text(message)
        if #text > 0 then
          print(text)
        end
      end
    end,

    on_error = function(err)
      notify("Error: " .. tostring(err), vim.log.levels.ERROR)
    end,

    on_done = function(result)
      notify(string.format("Done! Cost: $%.6f", result.total_cost_usd or 0))
    end,
  })
end

-- Example 3: Streaming client with status line
local function example_streaming_status()
  notify("Starting streaming status example...")

  local client = nil
  local status_text = "Claude: Idle"

  -- Update status line (simplified - in real use, integrate with statusline plugin)
  local function update_status(text)
    status_text = "Claude: " .. text
    vim.schedule(function()
      vim.api.nvim_echo({{ status_text, "Normal" }}, false, {})
    end)
  end

  client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions.new({
    allowed_tools = { "Read", "Glob" },
    cwd = vim.fn.getcwd(),
    max_turns = 3,
  }))

  client:on_message(function(message)
    if sdk.is_assistant_message(message) then
      update_status("Responding...")
      local text = sdk.get_text(message)
      if #text > 0 then
        vim.schedule(function()
          print(text)
        end)
      end

      -- Show tool usage
      for _, tool in ipairs(sdk.get_tool_uses(message)) do
        update_status("Using " .. tool.name .. "...")
      end
    elseif sdk.is_result_message(message) then
      update_status("Done")
    elseif sdk.is_system_message(message) then
      update_status(message.subtype)
    end
  end)

  client:on_error(function(err)
    update_status("Error!")
    notify("Error: " .. tostring(err), vim.log.levels.ERROR)
  end)

  update_status("Connecting...")

  client:connect("List the Lua files in this project.", function(err)
    if err then
      update_status("Connection failed")
      notify("Connection failed: " .. tostring(err), vim.log.levels.ERROR)
      return
    end

    update_status("Connected")

    -- Disconnect after 15 seconds
    vim.defer_fn(function()
      if client:is_connected() then
        update_status("Disconnecting...")
        client:disconnect(function()
          update_status("Idle")
          notify("Disconnected")
        end)
      end
    end, 15000)
  end)
end

-- Example 4: Code analysis with quickfix
local function example_code_analysis()
  notify("Starting code analysis example...")

  sdk.query({
    prompt = [[
      Analyze the Lua files in lua/claude_agent_sdk/ and list any potential issues
      or improvements. Format each issue as:
      FILE:LINE: DESCRIPTION

      Only list actual issues, not general observations.
    ]],

    options = sdk.ClaudeAgentOptions.new({
      allowed_tools = { "Read", "Glob", "Grep" },
      max_turns = 5,
      cwd = vim.fn.getcwd(),
    }),

    on_message = function(message)
      if sdk.is_assistant_message(message) then
        local text = sdk.get_text(message)
        if #text > 0 then
          -- Parse output for quickfix format
          local qf_items = {}

          for line in text:gmatch("[^\n]+") do
            local file, lnum, desc = line:match("^([^:]+):(%d+):%s*(.+)$")
            if file and lnum and desc then
              table.insert(qf_items, {
                filename = file,
                lnum = tonumber(lnum),
                text = desc,
                type = "W",
              })
            end
          end

          if #qf_items > 0 then
            vim.schedule(function()
              vim.fn.setqflist(qf_items)
              vim.cmd("copen")
              notify(string.format("Found %d issues", #qf_items))
            end)
          else
            print(text)
          end
        end
      end
    end,

    on_error = function(err)
      notify("Error: " .. tostring(err), vim.log.levels.ERROR)
    end,

    on_done = function(result)
      notify(string.format("Analysis complete (Cost: $%.6f)", result.total_cost_usd or 0))
    end,
  })
end

-- Create user commands
vim.api.nvim_create_user_command("ClaudeBuffer", example_buffer_output, {
  desc = "Claude SDK: Output to buffer example",
})

vim.api.nvim_create_user_command("ClaudePermissions", example_interactive_permissions, {
  desc = "Claude SDK: Interactive permissions example",
})

vim.api.nvim_create_user_command("ClaudeStreaming", example_streaming_status, {
  desc = "Claude SDK: Streaming with status example",
})

vim.api.nvim_create_user_command("ClaudeAnalyze", example_code_analysis, {
  desc = "Claude SDK: Code analysis to quickfix example",
})

print([[
Neovim commands created:
  :ClaudeBuffer      - Output to a split buffer
  :ClaudePermissions - Interactive permission prompts
  :ClaudeStreaming   - Streaming with status updates
  :ClaudeAnalyze     - Code analysis to quickfix list

Run any command to test the integration!
]])
