--- Unit tests for client module
-- Run with: busted spec/unit/client_spec.lua

-- Load test helpers first
local helpers = require("spec.helpers")

describe("claude_agent_sdk.client", function()
  local client_module
  local types
  local errors

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    types = require("claude_agent_sdk.types")
    errors = require("claude_agent_sdk.errors")
  end)

  before_each(function()
    -- Reset module to get fresh state
    package.loaded["claude_agent_sdk.client"] = nil
    client_module = require("claude_agent_sdk.client")
  end)

  describe("ClaudeSDKClient.new()", function()
    it("should create client with default options", function()
      local client = client_module.new()
      assert.is_not_nil(client)
      assert.is_not_nil(client.options)
    end)

    it("should create client with provided options", function()
      local options = types.ClaudeAgentOptions.new({
        model = "claude-3-5-sonnet-20241022",
        max_turns = 5,
      })
      local client = client_module.new(options)
      assert.equal("claude-3-5-sonnet-20241022", client.options.model)
      assert.equal(5, client.options.max_turns)
    end)

    it("should accept custom transport", function()
      local mock_transport = helpers.create_mock_transport()
      local client = client_module.new(nil, mock_transport)
      assert.is_not_nil(client)
    end)
  end)

  describe("on_message()", function()
    it("should set message callback", function()
      local client = client_module.new()
      local callback = function() end
      client:on_message(callback)
      assert.equal(callback, client._on_message_callback)
    end)
  end)

  describe("on_error()", function()
    it("should set error callback", function()
      local client = client_module.new()
      local callback = function() end
      client:on_error(callback)
      assert.equal(callback, client._on_error_callback)
    end)
  end)

  describe("on_exit()", function()
    it("should set exit callback", function()
      local client = client_module.new()
      local callback = function() end
      client:on_exit(callback)
      assert.equal(callback, client._on_exit_callback)
    end)
  end)

  describe("receive_messages()", function()
    it("should set both message and error callbacks", function()
      local client = client_module.new()
      local callback_called = false
      client:receive_messages(function(message, err)
        callback_called = true
      end)
      assert.is_not_nil(client._on_message_callback)
      assert.is_not_nil(client._on_error_callback)
    end)

    it("should pass messages to callback with nil error", function()
      local client = client_module.new()
      local received_message = nil
      local received_err = nil
      client:receive_messages(function(message, err)
        received_message = message
        received_err = err
      end)

      -- Simulate receiving a message
      local test_message = { type = "assistant", content = {} }
      client._on_message_callback(test_message)

      assert.same(test_message, received_message)
      assert.is_nil(received_err)
    end)

    it("should pass errors to callback with nil message", function()
      local client = client_module.new()
      local received_message = nil
      local received_err = nil
      client:receive_messages(function(message, err)
        received_message = message
        received_err = err
      end)

      -- Simulate receiving an error
      local test_err = errors.ClaudeSDKError.new("Test error")
      client._on_error_callback(test_err)

      assert.is_nil(received_message)
      assert.is_not_nil(received_err)
      assert.equal("Test error", received_err.message)
    end)
  end)

  describe("receive_response()", function()
    it("should call on_message for each message", function()
      local client = client_module.new()
      local messages_received = {}
      local done_result = nil
      local done_err = nil

      client:receive_response(
        function(message)
          table.insert(messages_received, message)
        end,
        function(result, err)
          done_result = result
          done_err = err
        end
      )

      -- Simulate receiving messages
      local msg1 = { type = "assistant", content = { { type = "text", text = "Hello" } } }
      client._on_message_callback(msg1)

      assert.equal(1, #messages_received)
      assert.same(msg1, messages_received[1])
      assert.is_nil(done_result)
    end)

    it("should call on_done when ResultMessage is received (by type field)", function()
      local client = client_module.new()
      local messages_received = {}
      local done_result = nil
      local done_err = nil

      client:receive_response(
        function(message)
          table.insert(messages_received, message)
        end,
        function(result, err)
          done_result = result
          done_err = err
        end
      )

      -- Simulate receiving a result message
      local result_msg = {
        type = "result",
        subtype = "success",
        duration_ms = 1000,
        is_error = false,
        session_id = "test-session"
      }
      client._on_message_callback(result_msg)

      assert.equal(1, #messages_received)
      assert.is_not_nil(done_result)
      assert.equal("result", done_result.type)
      assert.is_nil(done_err)
    end)

    it("should call on_done when ResultMessage is received (by metatable)", function()
      local client = client_module.new()
      local done_result = nil
      local done_err = nil

      client:receive_response(
        function(message) end,
        function(result, err)
          done_result = result
          done_err = err
        end
      )

      -- Simulate receiving a typed ResultMessage
      local result_msg = types.ResultMessage.new({
        subtype = "success",
        duration_ms = 500,
        is_error = false,
        session_id = "typed-session"
      })
      client._on_message_callback(result_msg)

      assert.is_not_nil(done_result)
      assert.is_nil(done_err)
    end)

    it("should call on_done with error on error", function()
      local client = client_module.new()
      local done_result = nil
      local done_err = nil

      client:receive_response(
        function(message) end,
        function(result, err)
          done_result = result
          done_err = err
        end
      )

      -- Simulate receiving an error
      local test_err = errors.ClaudeSDKError.new("Something went wrong")
      client._on_error_callback(test_err)

      assert.is_nil(done_result)
      assert.is_not_nil(done_err)
      assert.equal("Something went wrong", done_err.message)
    end)

    it("should stop processing after first result", function()
      local client = client_module.new()
      local message_count = 0
      local done_count = 0

      client:receive_response(
        function(message)
          message_count = message_count + 1
        end,
        function(result, err)
          done_count = done_count + 1
        end
      )

      -- First result
      local result1 = { type = "result", session_id = "1" }
      client._on_message_callback(result1)

      -- Second result (should be ignored)
      local result2 = { type = "result", session_id = "2" }
      client._on_message_callback(result2)

      -- Another message after result (should be ignored)
      local msg = { type = "assistant", content = {} }
      client._on_message_callback(msg)

      assert.equal(1, message_count)
      assert.equal(1, done_count)
    end)

    it("should stop processing after first error", function()
      local client = client_module.new()
      local message_count = 0
      local done_count = 0

      client:receive_response(
        function(message)
          message_count = message_count + 1
        end,
        function(result, err)
          done_count = done_count + 1
        end
      )

      -- First error
      client._on_error_callback(errors.ClaudeSDKError.new("Error 1"))

      -- Second error (should be ignored)
      client._on_error_callback(errors.ClaudeSDKError.new("Error 2"))

      assert.equal(0, message_count)
      assert.equal(1, done_count)
    end)
  end)

  describe("is_connected()", function()
    it("should return false initially", function()
      local client = client_module.new()
      assert.is_false(client:is_connected())
    end)
  end)

  describe("query() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:query("test prompt", function(err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("interrupt() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:interrupt(function(err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("set_permission_mode() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:set_permission_mode("bypassPermissions", function(err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("set_model() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:set_model("claude-3-opus-20240229", function(err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("rewind_files() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:rewind_files("msg-123", function(err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("get_mcp_status() without connection", function()
    it("should return error when not connected", function()
      local client = client_module.new()
      local err_received = nil
      client:get_mcp_status(function(status, err)
        err_received = err
      end)
      assert.is_not_nil(err_received)
      assert.matches("not connected", err_received.message)
    end)
  end)

  describe("get_server_info()", function()
    it("should return nil when not connected", function()
      local client = client_module.new()
      local info = client:get_server_info()
      assert.is_nil(info)
    end)
  end)

  describe("disconnect()", function()
    it("should succeed when not connected", function()
      local client = client_module.new()
      local err_received = "not_called"
      client:disconnect(function(err)
        err_received = err
      end)
      assert.is_nil(err_received)
    end)
  end)

  describe("close() alias", function()
    it("should be an alias for disconnect", function()
      local client = client_module.new()
      assert.equal(client.disconnect, client.close)
    end)
  end)
end)
