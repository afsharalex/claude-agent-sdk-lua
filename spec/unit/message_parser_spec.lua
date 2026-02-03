--- Unit tests for message parser module
-- Run with: busted spec/unit/message_parser_spec.lua

-- Load test helpers first
require("spec.helpers")

describe("claude_agent_sdk._internal.message_parser", function()
  local parser
  local types

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    parser = require("claude_agent_sdk._internal.message_parser")
    types = require("claude_agent_sdk.types")
  end)

  describe("parse_content_block", function()
    it("should parse text block", function()
      local data = { type = "text", text = "Hello world" }
      local block = parser.parse_content_block(data)
      assert.is_true(types.is_type(block, types.TextBlock))
      assert.equal("Hello world", block.text)
    end)

    it("should parse thinking block", function()
      local data = {
        type = "thinking",
        thinking = "Let me think...",
        signature = "sig123",
      }
      local block = parser.parse_content_block(data)
      assert.is_true(types.is_type(block, types.ThinkingBlock))
      assert.equal("Let me think...", block.thinking)
      assert.equal("sig123", block.signature)
    end)

    it("should parse tool_use block", function()
      local data = {
        type = "tool_use",
        id = "tool_abc",
        name = "Read",
        input = { file_path = "/test.txt" },
      }
      local block = parser.parse_content_block(data)
      assert.is_true(types.is_type(block, types.ToolUseBlock))
      assert.equal("tool_abc", block.id)
      assert.equal("Read", block.name)
      assert.same({ file_path = "/test.txt" }, block.input)
    end)

    it("should parse tool_result block", function()
      local data = {
        type = "tool_result",
        tool_use_id = "tool_abc",
        content = "file contents",
        is_error = false,
      }
      local block = parser.parse_content_block(data)
      assert.is_true(types.is_type(block, types.ToolResultBlock))
      assert.equal("tool_abc", block.tool_use_id)
      assert.equal("file contents", block.content)
      assert.is_false(block.is_error)
    end)

    it("should return raw data for unknown type", function()
      local data = { type = "unknown", foo = "bar" }
      local block = parser.parse_content_block(data)
      assert.same(data, block)
    end)
  end)

  describe("parse_content", function()
    it("should parse array of content blocks", function()
      local content = {
        { type = "text", text = "Hello" },
        { type = "text", text = "World" },
      }
      local result = parser.parse_content(content)
      assert.equal(2, #result)
      assert.is_true(types.is_type(result[1], types.TextBlock))
      assert.is_true(types.is_type(result[2], types.TextBlock))
    end)

    it("should return string content as-is", function()
      local content = "plain string"
      local result = parser.parse_content(content)
      assert.equal("plain string", result)
    end)
  end)

  describe("parse_message", function()
    it("should parse user message", function()
      local data = {
        type = "user",
        content = "Hello!",
        uuid = "user_123",
      }
      local msg = parser.parse_message(data)
      assert.is_true(types.is_type(msg, types.UserMessage))
      assert.equal("Hello!", msg.content)
      assert.equal("user_123", msg.uuid)
    end)

    it("should parse assistant message", function()
      local data = {
        type = "assistant",
        content = {
          { type = "text", text = "Hi there!" },
        },
        model = "claude-3-5-sonnet-20241022",
      }
      local msg = parser.parse_message(data)
      assert.is_true(types.is_type(msg, types.AssistantMessage))
      assert.equal("claude-3-5-sonnet-20241022", msg.model)
      assert.equal(1, #msg.content)
      assert.is_true(types.is_type(msg.content[1], types.TextBlock))
    end)

    it("should parse system message", function()
      local data = {
        type = "system",
        subtype = "init",
        data = { session_id = "sess_123" },
      }
      local msg = parser.parse_message(data)
      assert.is_true(types.is_type(msg, types.SystemMessage))
      assert.equal("init", msg.subtype)
      assert.same({ session_id = "sess_123" }, msg.data)
    end)

    it("should parse result message", function()
      local data = {
        type = "result",
        subtype = "success",
        duration_ms = 1500,
        duration_api_ms = 1200,
        is_error = false,
        num_turns = 2,
        session_id = "sess_123",
        total_cost_usd = 0.01,
      }
      local msg = parser.parse_message(data)
      assert.is_true(types.is_type(msg, types.ResultMessage))
      assert.equal("success", msg.subtype)
      assert.equal(1500, msg.duration_ms)
      assert.equal(0.01, msg.total_cost_usd)
    end)

    it("should parse stream event", function()
      local data = {
        type = "stream_event",
        uuid = "event_123",
        session_id = "sess_123",
        event = { type = "content_block_delta" },
      }
      local msg = parser.parse_message(data)
      assert.is_true(types.is_type(msg, types.StreamEvent))
      assert.equal("event_123", msg.uuid)
      assert.same({ type = "content_block_delta" }, msg.event)
    end)

    it("should return raw data for unknown type", function()
      local data = {
        type = "control_response",
        response = { subtype = "success" },
      }
      local msg = parser.parse_message(data)
      assert.same(data, msg)
    end)
  end)

  describe("parse_hook_input", function()
    it("should parse PreToolUse hook input", function()
      local data = {
        hook_event_name = "PreToolUse",
        session_id = "sess_123",
        transcript_path = "/path/to/transcript",
        cwd = "/home/user",
        tool_name = "Bash",
        tool_input = { command = "ls -la" },
      }
      local input = parser.parse_hook_input(data)
      assert.is_true(types.is_type(input, types.PreToolUseHookInput))
      assert.equal("Bash", input.tool_name)
      assert.same({ command = "ls -la" }, input.tool_input)
    end)

    it("should parse PostToolUse hook input", function()
      local data = {
        hook_event_name = "PostToolUse",
        session_id = "sess_123",
        transcript_path = "/path/to/transcript",
        cwd = "/home/user",
        tool_name = "Read",
        tool_input = { file_path = "/test.txt" },
        tool_response = "file contents",
      }
      local input = parser.parse_hook_input(data)
      assert.is_true(types.is_type(input, types.PostToolUseHookInput))
      assert.equal("file contents", input.tool_response)
    end)

    it("should parse UserPromptSubmit hook input", function()
      local data = {
        hook_event_name = "UserPromptSubmit",
        session_id = "sess_123",
        transcript_path = "/path/to/transcript",
        cwd = "/home/user",
        prompt = "Hello Claude!",
      }
      local input = parser.parse_hook_input(data)
      assert.is_true(types.is_type(input, types.UserPromptSubmitHookInput))
      assert.equal("Hello Claude!", input.prompt)
    end)
  end)

  describe("encode/decode", function()
    it("should encode table to JSON", function()
      local data = { foo = "bar", num = 123 }
      local json_str = parser.encode(data)
      assert.is_string(json_str)
      assert.matches("foo", json_str)
      assert.matches("bar", json_str)
    end)

    it("should decode JSON to table", function()
      local json_str = '{"foo":"bar","num":123}'
      local data = parser.decode(json_str)
      assert.equal("bar", data.foo)
      assert.equal(123, data.num)
    end)
  end)
end)
