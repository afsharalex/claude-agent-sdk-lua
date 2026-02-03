--- Unit tests for types module
-- Run with: busted spec/unit/types_spec.lua

-- Load test helpers first (sets up vim mock if needed)
require("spec.helpers")

describe("claude_agent_sdk.types", function()
  local types

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    types = require("claude_agent_sdk.types")
  end)

  describe("is_type", function()
    it("should return true for matching type", function()
      local block = types.TextBlock.new({ text = "hello" })
      assert.is_true(types.is_type(block, "TextBlock"))
      assert.is_true(types.is_type(block, types.TextBlock))
    end)

    it("should return false for non-matching type", function()
      local block = types.TextBlock.new({ text = "hello" })
      assert.is_false(types.is_type(block, "ThinkingBlock"))
      assert.is_false(types.is_type(block, types.ThinkingBlock))
    end)

    it("should return false for non-table values", function()
      assert.is_false(types.is_type("string", "TextBlock"))
      assert.is_false(types.is_type(123, "TextBlock"))
      assert.is_false(types.is_type(nil, "TextBlock"))
    end)
  end)

  describe("TextBlock", function()
    it("should create with text", function()
      local block = types.TextBlock.new({ text = "hello world" })
      assert.equal("hello world", block.text)
    end)

    it("should have correct type", function()
      local block = types.TextBlock.new({ text = "test" })
      assert.is_true(types.is_type(block, "TextBlock"))
    end)
  end)

  describe("ThinkingBlock", function()
    it("should create with thinking and signature", function()
      local block = types.ThinkingBlock.new({
        thinking = "I should consider...",
        signature = "abc123",
      })
      assert.equal("I should consider...", block.thinking)
      assert.equal("abc123", block.signature)
    end)
  end)

  describe("ToolUseBlock", function()
    it("should create with id, name, and input", function()
      local block = types.ToolUseBlock.new({
        id = "tool_123",
        name = "Read",
        input = { file_path = "/test.txt" },
      })
      assert.equal("tool_123", block.id)
      assert.equal("Read", block.name)
      assert.same({ file_path = "/test.txt" }, block.input)
    end)

    it("should have empty input by default", function()
      local block = types.ToolUseBlock.new({
        id = "tool_123",
        name = "Test",
      })
      assert.same({}, block.input)
    end)
  end)

  describe("ToolResultBlock", function()
    it("should create with tool_use_id and content", function()
      local block = types.ToolResultBlock.new({
        tool_use_id = "tool_123",
        content = "file contents here",
        is_error = false,
      })
      assert.equal("tool_123", block.tool_use_id)
      assert.equal("file contents here", block.content)
      assert.is_false(block.is_error)
    end)
  end)

  describe("UserMessage", function()
    it("should create with string content", function()
      local msg = types.UserMessage.new({
        content = "Hello!",
      })
      assert.equal("Hello!", msg.content)
    end)

    it("should create with array content", function()
      local msg = types.UserMessage.new({
        content = { { type = "text", text = "Hello!" } },
      })
      assert.same({ { type = "text", text = "Hello!" } }, msg.content)
    end)
  end)

  describe("AssistantMessage", function()
    it("should create with content and model", function()
      local msg = types.AssistantMessage.new({
        content = { types.TextBlock.new({ text = "Hi!" }) },
        model = "claude-3-5-sonnet-20241022",
      })
      assert.equal("claude-3-5-sonnet-20241022", msg.model)
      assert.equal(1, #msg.content)
    end)

    it("should have empty content by default", function()
      local msg = types.AssistantMessage.new({ model = "test" })
      assert.same({}, msg.content)
    end)
  end)

  describe("ResultMessage", function()
    it("should create with all fields", function()
      local msg = types.ResultMessage.new({
        subtype = "success",
        duration_ms = 1500,
        duration_api_ms = 1200,
        is_error = false,
        num_turns = 3,
        session_id = "session_abc",
        total_cost_usd = 0.025,
      })
      assert.equal("success", msg.subtype)
      assert.equal(1500, msg.duration_ms)
      assert.equal(1200, msg.duration_api_ms)
      assert.is_false(msg.is_error)
      assert.equal(3, msg.num_turns)
      assert.equal("session_abc", msg.session_id)
      assert.equal(0.025, msg.total_cost_usd)
    end)

    it("should have sensible defaults", function()
      local msg = types.ResultMessage.new({})
      assert.equal(0, msg.duration_ms)
      assert.equal(0, msg.duration_api_ms)
      assert.is_false(msg.is_error)
      assert.equal(0, msg.num_turns)
    end)
  end)

  describe("PermissionResultAllow", function()
    it("should create with behavior allow", function()
      local result = types.PermissionResultAllow.new()
      assert.equal("allow", result.behavior)
    end)

    it("should support updated_input", function()
      local result = types.PermissionResultAllow.new({
        updated_input = { modified = true },
      })
      assert.equal("allow", result.behavior)
      assert.same({ modified = true }, result.updated_input)
    end)
  end)

  describe("PermissionResultDeny", function()
    it("should create with behavior deny", function()
      local result = types.PermissionResultDeny.new()
      assert.equal("deny", result.behavior)
      assert.equal("", result.message)
      assert.is_false(result.interrupt)
    end)

    it("should support message and interrupt", function()
      local result = types.PermissionResultDeny.new({
        message = "Not allowed",
        interrupt = true,
      })
      assert.equal("deny", result.behavior)
      assert.equal("Not allowed", result.message)
      assert.is_true(result.interrupt)
    end)
  end)

  describe("ClaudeAgentOptions", function()
    it("should create with defaults", function()
      local opts = types.ClaudeAgentOptions.new()
      assert.same({}, opts.allowed_tools)
      assert.same({}, opts.disallowed_tools)
      assert.is_false(opts.continue_conversation)
      assert.is_nil(opts.model)
    end)

    it("should accept custom values", function()
      local opts = types.ClaudeAgentOptions.new({
        model = "claude-3-5-sonnet-20241022",
        allowed_tools = { "Read", "Write" },
        max_turns = 10,
      })
      assert.equal("claude-3-5-sonnet-20241022", opts.model)
      assert.same({ "Read", "Write" }, opts.allowed_tools)
      assert.equal(10, opts.max_turns)
    end)
  end)

  describe("HookMatcher", function()
    it("should create with matcher and hooks", function()
      local callback = function() end
      local matcher = types.HookMatcher.new({
        matcher = "Bash",
        hooks = { callback },
        timeout = 30,
      })
      assert.equal("Bash", matcher.matcher)
      assert.equal(1, #matcher.hooks)
      assert.equal(30, matcher.timeout)
    end)
  end)

  describe("PermissionUpdate", function()
    it("should convert to dict", function()
      local update = types.PermissionUpdate.new({
        type = "addRules",
        rules = {
          types.PermissionRuleValue.new({
            tool_name = "Bash",
            rule_content = "allow npm install",
          }),
        },
        behavior = "allow",
      })

      local dict = update:to_dict()
      assert.equal("addRules", dict.type)
      assert.equal("allow", dict.behavior)
      assert.equal(1, #dict.rules)
      assert.equal("Bash", dict.rules[1].tool_name)
    end)
  end)
end)
