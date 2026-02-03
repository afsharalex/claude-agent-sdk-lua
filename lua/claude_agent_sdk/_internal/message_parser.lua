--- Message parser for Claude Agent SDK
-- Parses JSON responses into typed message objects
-- @module claude_agent_sdk._internal.message_parser

local types = require("claude_agent_sdk.types")
local errors = require("claude_agent_sdk.errors")

local M = {}

-- Get JSON module (vim.json in Neovim, fallback to cjson/dkjson)
local json
if vim and vim.json then
  json = vim.json
else
  local ok, cjson = pcall(require, "cjson")
  if ok then
    json = cjson
  else
    local ok2, dkjson = pcall(require, "dkjson")
    if ok2 then
      json = dkjson
    else
      error("No JSON library available. Install lua-cjson or dkjson, or run in Neovim.")
    end
  end
end

M.json = json

--- Parse a content block from raw data
-- @param data table Raw content block data
-- @return table Typed content block (TextBlock, ThinkingBlock, ToolUseBlock, or ToolResultBlock)
function M.parse_content_block(data)
  if not data or type(data) ~= "table" then
    return data
  end

  local block_type = data.type

  if block_type == "text" then
    return types.TextBlock.new({
      text = data.text or "",
    })
  elseif block_type == "thinking" then
    return types.ThinkingBlock.new({
      thinking = data.thinking or "",
      signature = data.signature or "",
    })
  elseif block_type == "tool_use" then
    return types.ToolUseBlock.new({
      id = data.id or "",
      name = data.name or "",
      input = data.input or {},
    })
  elseif block_type == "tool_result" then
    return types.ToolResultBlock.new({
      tool_use_id = data.tool_use_id or "",
      content = data.content,
      is_error = data.is_error,
    })
  end

  -- Return raw data if type is unknown
  return data
end

--- Parse content blocks array
-- @param content table|string Raw content (array or string)
-- @return table Array of typed content blocks
function M.parse_content(content)
  if type(content) == "string" then
    return content
  end

  if type(content) ~= "table" then
    return content
  end

  local result = {}
  for i, block in ipairs(content) do
    result[i] = M.parse_content_block(block)
  end
  return result
end

--- Parse a user message from raw data
-- @param data table Raw message data
-- @return UserMessage
function M.parse_user_message(data)
  -- CLI sends nested structure: {type: "user", message: {role, content, ...}}
  local message = data.message or data
  return types.UserMessage.new({
    content = M.parse_content(message.content),
    uuid = data.uuid,
    parent_tool_use_id = data.parent_tool_use_id,
    tool_use_result = data.tool_use_result,
  })
end

--- Parse an assistant message from raw data
-- @param data table Raw message data
-- @return AssistantMessage
function M.parse_assistant_message(data)
  -- CLI sends nested structure: {type: "assistant", message: {model, content, ...}}
  local message = data.message or data
  return types.AssistantMessage.new({
    content = M.parse_content(message.content or {}),
    model = message.model or "",
    parent_tool_use_id = data.parent_tool_use_id,
    error = message.error,
  })
end

--- Parse a system message from raw data
-- @param data table Raw message data
-- @return SystemMessage
function M.parse_system_message(data)
  return types.SystemMessage.new({
    subtype = data.subtype or "",
    data = data.data or {},
  })
end

--- Parse a result message from raw data
-- @param data table Raw message data
-- @return ResultMessage
function M.parse_result_message(data)
  return types.ResultMessage.new({
    subtype = data.subtype or "",
    duration_ms = data.duration_ms or 0,
    duration_api_ms = data.duration_api_ms or 0,
    is_error = data.is_error or false,
    num_turns = data.num_turns or 0,
    session_id = data.session_id or "",
    total_cost_usd = data.total_cost_usd,
    usage = data.usage,
    result = data.result,
    structured_output = data.structured_output,
  })
end

--- Parse a stream event from raw data
-- @param data table Raw message data
-- @return StreamEvent
function M.parse_stream_event(data)
  return types.StreamEvent.new({
    uuid = data.uuid or "",
    session_id = data.session_id or "",
    event = data.event or {},
    parent_tool_use_id = data.parent_tool_use_id,
  })
end

--- Parse a message from raw JSON data
-- @param data table Raw message data with 'type' field
-- @return table Typed message object
-- @raise MessageParseError if message type is unknown
function M.parse_message(data)
  if not data or type(data) ~= "table" then
    error(errors.MessageParseError.new("Invalid message data", data))
  end

  local message_type = data.type

  if message_type == "user" then
    return M.parse_user_message(data)
  elseif message_type == "assistant" then
    return M.parse_assistant_message(data)
  elseif message_type == "system" then
    return M.parse_system_message(data)
  elseif message_type == "result" then
    return M.parse_result_message(data)
  elseif message_type == "stream_event" then
    return M.parse_stream_event(data)
  end

  -- Return raw data for unknown types (like control messages)
  return data
end

--- Parse JSON string to message
-- @param json_str string JSON string
-- @return table Parsed message
-- @raise CLIJSONDecodeError if JSON parsing fails
function M.parse_json_message(json_str)
  local ok, data = pcall(json.decode, json_str)
  if not ok then
    error(errors.CLIJSONDecodeError.new(json_str, data))
  end
  return M.parse_message(data)
end

--- Parse a hook input from raw data
-- @param data table Raw hook input data
-- @return table Typed hook input
function M.parse_hook_input(data)
  if not data or type(data) ~= "table" then
    return data
  end

  local event_name = data.hook_event_name

  -- Create base fields
  local base = {
    session_id = data.session_id,
    transcript_path = data.transcript_path,
    cwd = data.cwd,
    permission_mode = data.permission_mode,
  }

  if event_name == "PreToolUse" then
    local input = types.PreToolUseHookInput.new(base)
    input.tool_name = data.tool_name
    input.tool_input = data.tool_input or {}
    return input
  elseif event_name == "PostToolUse" then
    local input = types.PostToolUseHookInput.new(base)
    input.tool_name = data.tool_name
    input.tool_input = data.tool_input or {}
    input.tool_response = data.tool_response
    return input
  elseif event_name == "PostToolUseFailure" then
    local input = types.PostToolUseFailureHookInput.new(base)
    input.tool_name = data.tool_name
    input.tool_input = data.tool_input or {}
    input.tool_use_id = data.tool_use_id
    input.error = data.error
    input.is_interrupt = data.is_interrupt
    return input
  elseif event_name == "UserPromptSubmit" then
    local input = types.UserPromptSubmitHookInput.new(base)
    input.prompt = data.prompt
    return input
  elseif event_name == "Stop" then
    local input = types.StopHookInput.new(base)
    input.stop_hook_active = data.stop_hook_active
    return input
  elseif event_name == "SubagentStop" then
    local input = types.SubagentStopHookInput.new(base)
    input.stop_hook_active = data.stop_hook_active
    return input
  elseif event_name == "PreCompact" then
    local input = types.PreCompactHookInput.new(base)
    input.trigger = data.trigger
    input.custom_instructions = data.custom_instructions
    return input
  end

  -- Return raw data for unknown hook events
  return data
end

--- Encode a value to JSON
-- @param value any Value to encode
-- @return string JSON string
function M.encode(value)
  return json.encode(value)
end

--- Decode JSON string to Lua value
-- @param str string JSON string
-- @return any Decoded value
function M.decode(str)
  return json.decode(str)
end

return M
