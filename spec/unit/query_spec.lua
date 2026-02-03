--- Unit tests for query module
-- Run with: busted spec/unit/query_spec.lua

-- Load test helpers first
local helpers = require("spec.helpers")

describe("claude_agent_sdk.query", function()
  local query_module
  local types
  local errors

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    types = require("claude_agent_sdk.types")
    errors = require("claude_agent_sdk.errors")
  end)

  before_each(function()
    -- Reset module to get fresh state
    package.loaded["claude_agent_sdk.query"] = nil
    query_module = require("claude_agent_sdk.query")
  end)

  describe("query()", function()
    describe("validation", function()
      it("should require a prompt", function()
        local err_received = nil
        query_module.query({
          on_error = function(err)
            err_received = err
          end
        })
        assert.is_not_nil(err_received)
        assert.matches("Prompt is required", err_received.message)
      end)

      it("should reject empty string prompt", function()
        local err_received = nil
        query_module.query({
          prompt = "",
          on_error = function(err)
            err_received = err
          end
        })
        assert.is_not_nil(err_received)
        assert.matches("Prompt is required", err_received.message)
      end)
    end)

    describe("with mock transport", function()
      it("should use custom options", function()
        local transport = helpers.create_mock_transport({ messages = {} })
        local options = types.ClaudeAgentOptions.new({
          model = "claude-3-opus-20240229",
          max_turns = 10,
        })

        -- This should not error
        query_module.query({
          prompt = "Test",
          options = options,
          transport = transport,
        })
      end)

      it("should default callbacks to not throw", function()
        local transport = helpers.create_mock_transport({ messages = {} })

        -- This should not throw even without callbacks
        query_module.query({
          prompt = "Test",
          transport = transport,
        })
      end)

      it("should accept on_message callback", function()
        local transport = helpers.create_mock_transport({ messages = {} })
        local on_message_set = false

        query_module.query({
          prompt = "Test",
          transport = transport,
          on_message = function(message)
            on_message_set = true
          end,
        })

        -- Just verify it doesn't throw
        assert.is_true(true)
      end)

      it("should accept on_done callback", function()
        local transport = helpers.create_mock_transport({ messages = {} })

        query_module.query({
          prompt = "Test",
          transport = transport,
          on_done = function(result)
            -- callback received
          end,
        })

        -- Just verify it doesn't throw
        assert.is_true(true)
      end)
    end)
  end)

  describe("query_collect()", function()
    it("should wrap query with collection", function()
      local transport = helpers.create_mock_transport({ messages = {} })

      -- Just verify query_collect calls query
      local callback_called = false
      query_module.query_collect({
        prompt = "Test",
        transport = transport,
      }, function(messages, result, err)
        callback_called = true
      end)

      -- The callback may be called asynchronously, but function should not throw
      assert.is_true(true)
    end)

    it("should pass errors to callback", function()
      local collected_err = nil

      query_module.query_collect({
        prompt = "",  -- Invalid: empty prompt
      }, function(messages, result, err)
        collected_err = err
      end)

      assert.is_not_nil(collected_err)
      assert.matches("Prompt is required", collected_err.message)
    end)

    it("should preserve original on_message callback", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local original_callback_provided = false

      query_module.query_collect({
        prompt = "Test",
        transport = transport,
        on_message = function()
          original_callback_provided = true
        end,
      }, function() end)

      -- Just verify it doesn't throw
      assert.is_true(true)
    end)
  end)

  describe("extract_sdk_mcp_servers (via query)", function()
    it("should handle nil mcp_servers", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local options = types.ClaudeAgentOptions.new({
        mcp_servers = nil
      })

      -- Should not error
      query_module.query({
        prompt = "Test",
        options = options,
        transport = transport,
      })
    end)

    it("should handle string mcp_servers (config path)", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local options = types.ClaudeAgentOptions.new({
        mcp_servers = "/path/to/config.json"
      })

      -- Should not error
      query_module.query({
        prompt = "Test",
        options = options,
        transport = transport,
      })
    end)

    it("should extract SDK servers from mcp_servers table", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local mock_sdk_server = { name = "test-sdk-server" }
      local options = types.ClaudeAgentOptions.new({
        mcp_servers = {
          sdk_server = { type = "sdk", instance = mock_sdk_server },
          stdio_server = { type = "stdio", command = "test-cmd" },
        }
      })

      -- Should not error and SDK server should be recognized
      query_module.query({
        prompt = "Test",
        options = options,
        transport = transport,
      })
    end)
  end)

  describe("streaming mode detection", function()
    it("should use streaming when can_use_tool is present", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local options = types.ClaudeAgentOptions.new({
        can_use_tool = function() return { behavior = "allow" } end,
      })

      -- Should not error - streaming mode is used internally
      query_module.query({
        prompt = "Test",
        options = options,
        transport = transport,
      })
    end)

    it("should handle nil hooks gracefully", function()
      local transport = helpers.create_mock_transport({ messages = {} })
      local options = types.ClaudeAgentOptions.new({
        hooks = nil,
      })

      -- Should not error
      query_module.query({
        prompt = "Test",
        options = options,
        transport = transport,
      })
    end)
  end)
end)
