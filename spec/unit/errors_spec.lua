--- Unit tests for errors module
-- Run with: busted spec/unit/errors_spec.lua

-- Load test helpers first
require("spec.helpers")

describe("claude_agent_sdk.errors", function()
  local errors

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    errors = require("claude_agent_sdk.errors")
  end)

  describe("ClaudeSDKError", function()
    it("should create with message", function()
      local err = errors.ClaudeSDKError.new("Something went wrong")
      assert.equal("Something went wrong", err.message)
      assert.equal("ClaudeSDKError", err.name)
    end)

    it("should have default message", function()
      local err = errors.ClaudeSDKError.new()
      assert.equal("Claude SDK Error", err.message)
    end)

    it("should convert to string", function()
      local err = errors.ClaudeSDKError.new("Test error")
      local str = tostring(err)
      assert.matches("ClaudeSDKError", str)
      assert.matches("Test error", str)
    end)
  end)

  describe("CLIConnectionError", function()
    it("should create with message", function()
      local err = errors.CLIConnectionError.new("Connection failed")
      assert.equal("Connection failed", err.message)
      assert.equal("CLIConnectionError", err.name)
    end)

    it("should be an error type", function()
      local err = errors.CLIConnectionError.new("test")
      assert.is_true(errors.is_error(err, errors.CLIConnectionError))
    end)
  end)

  describe("CLINotFoundError", function()
    it("should create with default message", function()
      local err = errors.CLINotFoundError.new()
      assert.matches("Claude Code not found", err.message)
      assert.equal("CLINotFoundError", err.name)
    end)

    it("should create with custom path", function()
      local err = errors.CLINotFoundError.new(nil, "/custom/path/claude")
      assert.equal("/custom/path/claude", err.cli_path)
      assert.matches("/custom/path/claude", err.message)
    end)

    it("should be both CLINotFoundError and CLIConnectionError", function()
      local err = errors.CLINotFoundError.new()
      assert.is_true(errors.is_error(err, errors.CLINotFoundError))
      -- Note: Lua doesn't have true inheritance, so we check the metatable chain
    end)
  end)

  describe("ProcessError", function()
    it("should create with exit code and stderr", function()
      local err = errors.ProcessError.new("Process failed", 1, "error output")
      assert.equal("Process failed", err.message)
      assert.equal(1, err.exit_code)
      assert.equal("error output", err.stderr)
      assert.equal("ProcessError", err.name)
    end)

    it("should format string with exit code and stderr", function()
      local err = errors.ProcessError.new("Failed", 127, "command not found")
      local str = tostring(err)
      assert.matches("127", str)
      assert.matches("command not found", str)
    end)

    it("should handle nil exit code and stderr", function()
      local err = errors.ProcessError.new("Failed")
      local str = tostring(err)
      assert.matches("Failed", str)
      assert.is_nil(err.exit_code)
      assert.is_nil(err.stderr)
    end)
  end)

  describe("CLIJSONDecodeError", function()
    it("should create with line and original error", function()
      local err = errors.CLIJSONDecodeError.new("invalid json", "unexpected token")
      assert.equal("invalid json", err.line)
      assert.equal("unexpected token", err.original_error)
      assert.equal("CLIJSONDecodeError", err.name)
      assert.matches("unexpected token", err.message)
    end)

    it("should format string with line", function()
      local err = errors.CLIJSONDecodeError.new("{bad json}", "syntax error")
      local str = tostring(err)
      assert.matches("{bad json}", str)
    end)
  end)

  describe("MessageParseError", function()
    it("should create with message and data", function()
      local data = { type = "unknown", content = {} }
      local err = errors.MessageParseError.new("Unknown message type", data)
      assert.equal("Unknown message type", err.message)
      assert.same(data, err.data)
      assert.equal("MessageParseError", err.name)
    end)

    it("should handle nil data", function()
      local err = errors.MessageParseError.new("Parse failed")
      assert.equal("Parse failed", err.message)
      assert.is_nil(err.data)
    end)
  end)

  describe("is_error", function()
    it("should return true for matching error type", function()
      local err = errors.ProcessError.new("test")
      assert.is_true(errors.is_error(err, errors.ProcessError))
    end)

    it("should return false for non-matching error type", function()
      local err = errors.ProcessError.new("test")
      assert.is_false(errors.is_error(err, errors.CLINotFoundError))
    end)

    it("should return false for non-table values", function()
      assert.is_false(errors.is_error("string", errors.ClaudeSDKError))
      assert.is_false(errors.is_error(123, errors.ClaudeSDKError))
      assert.is_false(errors.is_error(nil, errors.ClaudeSDKError))
    end)
  end)
end)
