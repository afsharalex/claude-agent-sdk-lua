--- Claude Agent SDK for Lua
-- A Lua port of the Claude Agent SDK, optimized for Neovim integration.
--
-- @module claude_agent_sdk
-- @author Claude AI
-- @license MIT
--
-- @usage
-- -- One-shot query
-- local sdk = require("claude_agent_sdk")
-- sdk.query({
--   prompt = "What is 2 + 2?",
--   on_message = function(message)
--     if sdk.is_type(message, "AssistantMessage") then
--       for _, block in ipairs(message.content) do
--         if sdk.is_type(block, "TextBlock") then
--           print(block.text)
--         end
--       end
--     end
--   end,
--   on_done = function(result)
--     print("Done!")
--   end,
-- })
--
-- -- Interactive client
-- local client = sdk.ClaudeSDKClient.new(sdk.ClaudeAgentOptions({
--   allowed_tools = { "Read", "Write" },
-- }))
-- client:connect(nil, function(err)
--   if not err then
--     client:query("Hello!", function() end)
--   end
-- end)

local M = {}

-- Version
local version = require("claude_agent_sdk.version")
M.VERSION = version.VERSION
M.__version__ = version.VERSION

-- Types
local types = require("claude_agent_sdk.types")

-- Export all types
M.is_type = types.is_type

-- Permission modes and literals
M.PermissionMode = types.PermissionMode
M.SdkBeta = types.SdkBeta
M.SettingSource = types.SettingSource
M.PermissionUpdateDestination = types.PermissionUpdateDestination
M.PermissionBehavior = types.PermissionBehavior
M.HookEvent = types.HookEvent
M.AssistantMessageError = types.AssistantMessageError

-- Content blocks
M.TextBlock = types.TextBlock
M.ThinkingBlock = types.ThinkingBlock
M.ToolUseBlock = types.ToolUseBlock
M.ToolResultBlock = types.ToolResultBlock

-- Messages
M.UserMessage = types.UserMessage
M.AssistantMessage = types.AssistantMessage
M.SystemMessage = types.SystemMessage
M.ResultMessage = types.ResultMessage
M.StreamEvent = types.StreamEvent

-- Permission types
M.PermissionRuleValue = types.PermissionRuleValue
M.PermissionUpdate = types.PermissionUpdate
M.ToolPermissionContext = types.ToolPermissionContext
M.PermissionResultAllow = types.PermissionResultAllow
M.PermissionResultDeny = types.PermissionResultDeny

-- Hook types
M.HookContext = types.HookContext
M.HookMatcher = types.HookMatcher
M.BaseHookInput = types.BaseHookInput
M.PreToolUseHookInput = types.PreToolUseHookInput
M.PostToolUseHookInput = types.PostToolUseHookInput
M.PostToolUseFailureHookInput = types.PostToolUseFailureHookInput
M.UserPromptSubmitHookInput = types.UserPromptSubmitHookInput
M.StopHookInput = types.StopHookInput
M.SubagentStopHookInput = types.SubagentStopHookInput
M.PreCompactHookInput = types.PreCompactHookInput
M.AsyncHookJSONOutput = types.AsyncHookJSONOutput
M.SyncHookJSONOutput = types.SyncHookJSONOutput
M.PreToolUseHookSpecificOutput = types.PreToolUseHookSpecificOutput
M.PostToolUseHookSpecificOutput = types.PostToolUseHookSpecificOutput
M.PostToolUseFailureHookSpecificOutput = types.PostToolUseFailureHookSpecificOutput
M.UserPromptSubmitHookSpecificOutput = types.UserPromptSubmitHookSpecificOutput

-- MCP server configurations
M.McpStdioServerConfig = types.McpStdioServerConfig
M.McpSSEServerConfig = types.McpSSEServerConfig
M.McpHttpServerConfig = types.McpHttpServerConfig
M.McpSdkServerConfig = types.McpSdkServerConfig

-- Plugin and sandbox
M.SdkPluginConfig = types.SdkPluginConfig
M.SandboxNetworkConfig = types.SandboxNetworkConfig
M.SandboxIgnoreViolations = types.SandboxIgnoreViolations
M.SandboxSettings = types.SandboxSettings

-- Agent definition
M.AgentDefinition = types.AgentDefinition

-- Presets
M.SystemPromptPreset = types.SystemPromptPreset
M.ToolsPreset = types.ToolsPreset

-- Main options class
M.ClaudeAgentOptions = types.ClaudeAgentOptions

-- Control protocol types
M.SDKControlRequest = types.SDKControlRequest
M.ControlResponse = types.ControlResponse
M.ControlErrorResponse = types.ControlErrorResponse
M.SDKControlResponse = types.SDKControlResponse

-- Errors
local errors = require("claude_agent_sdk.errors")
M.ClaudeSDKError = errors.ClaudeSDKError
M.CLIConnectionError = errors.CLIConnectionError
M.CLINotFoundError = errors.CLINotFoundError
M.ProcessError = errors.ProcessError
M.CLIJSONDecodeError = errors.CLIJSONDecodeError
M.MessageParseError = errors.MessageParseError
M.is_error = errors.is_error

-- Transport
local transport_module = require("claude_agent_sdk._internal.transport")
M.Transport = transport_module.Transport
M.SubprocessCLITransport = transport_module.SubprocessCLITransport

-- Query function
local query_module = require("claude_agent_sdk.query")
M.query = query_module.query
M.query_collect = query_module.query_collect

-- Client
local client_module = require("claude_agent_sdk.client")
M.ClaudeSDKClient = client_module

-- Tool support
local tool_module = require("claude_agent_sdk.tool")
M.tool = tool_module.tool
M.create_tool = tool_module.create_tool
M.create_sdk_mcp_server = tool_module.create_sdk_mcp_server
M.SdkMcpTool = tool_module.SdkMcpTool
M.SdkMcpServer = tool_module.SdkMcpServer
M.text_content = tool_module.text_content
M.error_content = tool_module.error_content
M.image_content = tool_module.image_content

-- Type checking convenience
-- @section Type Checking

--- Check if a message is a UserMessage
-- @param msg any The message to check
-- @return boolean
function M.is_user_message(msg)
  return types.is_type(msg, types.UserMessage)
end

--- Check if a message is an AssistantMessage
-- @param msg any The message to check
-- @return boolean
function M.is_assistant_message(msg)
  return types.is_type(msg, types.AssistantMessage)
end

--- Check if a message is a SystemMessage
-- @param msg any The message to check
-- @return boolean
function M.is_system_message(msg)
  return types.is_type(msg, types.SystemMessage)
end

--- Check if a message is a ResultMessage
-- @param msg any The message to check
-- @return boolean
function M.is_result_message(msg)
  return types.is_type(msg, types.ResultMessage)
end

--- Check if a message is a StreamEvent
-- @param msg any The message to check
-- @return boolean
function M.is_stream_event(msg)
  return types.is_type(msg, types.StreamEvent)
end

--- Check if a block is a TextBlock
-- @param block any The block to check
-- @return boolean
function M.is_text_block(block)
  return types.is_type(block, types.TextBlock)
end

--- Check if a block is a ThinkingBlock
-- @param block any The block to check
-- @return boolean
function M.is_thinking_block(block)
  return types.is_type(block, types.ThinkingBlock)
end

--- Check if a block is a ToolUseBlock
-- @param block any The block to check
-- @return boolean
function M.is_tool_use_block(block)
  return types.is_type(block, types.ToolUseBlock)
end

--- Check if a block is a ToolResultBlock
-- @param block any The block to check
-- @return boolean
function M.is_tool_result_block(block)
  return types.is_type(block, types.ToolResultBlock)
end

--- Extract all text from an AssistantMessage
-- @param msg AssistantMessage The message
-- @return string Concatenated text from all TextBlocks
function M.get_text(msg)
  if not types.is_type(msg, types.AssistantMessage) then
    return ""
  end

  local texts = {}
  for _, block in ipairs(msg.content or {}) do
    if types.is_type(block, types.TextBlock) then
      table.insert(texts, block.text)
    end
  end
  return table.concat(texts, "")
end

--- Extract thinking text from an AssistantMessage
-- @param msg AssistantMessage The message
-- @return string Concatenated thinking from all ThinkingBlocks
function M.get_thinking(msg)
  if not types.is_type(msg, types.AssistantMessage) then
    return ""
  end

  local thoughts = {}
  for _, block in ipairs(msg.content or {}) do
    if types.is_type(block, types.ThinkingBlock) then
      table.insert(thoughts, block.thinking)
    end
  end
  return table.concat(thoughts, "\n")
end

--- Get all tool uses from an AssistantMessage
-- @param msg AssistantMessage The message
-- @return table Array of ToolUseBlock
function M.get_tool_uses(msg)
  if not types.is_type(msg, types.AssistantMessage) then
    return {}
  end

  local tool_uses = {}
  for _, block in ipairs(msg.content or {}) do
    if types.is_type(block, types.ToolUseBlock) then
      table.insert(tool_uses, block)
    end
  end
  return tool_uses
end

return M
