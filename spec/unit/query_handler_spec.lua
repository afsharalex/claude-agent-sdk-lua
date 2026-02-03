--- Unit tests for query_handler module
-- Run with: busted spec/unit/query_handler_spec.lua

-- Load test helpers first
local helpers = require("spec.helpers")

describe("claude_agent_sdk._internal.query_handler", function()
  local QueryHandler
  local types
  local errors

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    types = require("claude_agent_sdk.types")
    errors = require("claude_agent_sdk.errors")
  end)

  before_each(function()
    -- Reset module
    package.loaded["claude_agent_sdk._internal.query_handler"] = nil
    QueryHandler = require("claude_agent_sdk._internal.query_handler")
  end)

  describe("QueryHandler.new()", function()
    it("should create handler with transport", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      assert.is_not_nil(handler)
      assert.equal(transport, handler.transport)
    end)

    it("should set default options", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      assert.is_false(handler.is_streaming)
      assert.is_nil(handler.can_use_tool)
      assert.is_nil(handler.hooks)
      assert.equal(60, handler.initialize_timeout)
    end)

    it("should accept streaming mode option", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        is_streaming = true,
      })
      assert.is_true(handler.is_streaming)
    end)

    it("should accept can_use_tool callback", function()
      local transport = helpers.create_mock_transport({})
      local callback = function() return { behavior = "allow" } end
      local handler = QueryHandler.new({
        transport = transport,
        can_use_tool = callback,
      })
      assert.equal(callback, handler.can_use_tool)
    end)

    it("should accept sdk_mcp_servers", function()
      local transport = helpers.create_mock_transport({})
      local servers = { test_server = { name = "test" } }
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = servers,
      })
      assert.same(servers, handler.sdk_mcp_servers)
    end)

    it("should initialize internal state", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      assert.equal(0, handler._request_counter)
      assert.same({}, handler._pending_requests)
      assert.same({}, handler._hook_callbacks)
      assert.same({}, handler._message_queue)
      assert.is_false(handler._initialized)
    end)
  end)

  describe("_generate_request_id()", function()
    it("should generate unique request IDs", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local id1 = handler:_generate_request_id()
      local id2 = handler:_generate_request_id()
      local id3 = handler:_generate_request_id()

      assert.is_not_nil(id1)
      assert.is_not_nil(id2)
      assert.is_not_nil(id3)
      assert.are_not.equal(id1, id2)
      assert.are_not.equal(id2, id3)
    end)

    it("should increment counter", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      assert.equal(0, handler._request_counter)
      handler:_generate_request_id()
      assert.equal(1, handler._request_counter)
      handler:_generate_request_id()
      assert.equal(2, handler._request_counter)
    end)
  end)

  describe("set_message_callback()", function()
    it("should set callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      local callback = function() end

      handler:set_message_callback(callback)
      assert.equal(callback, handler._message_callback)
    end)

    it("should drain queued messages", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Queue some messages
      table.insert(handler._message_queue, { type = "msg1" })
      table.insert(handler._message_queue, { type = "msg2" })

      local received = {}
      handler:set_message_callback(function(msg)
        table.insert(received, msg)
      end)

      assert.equal(2, #received)
      assert.equal("msg1", received[1].type)
      assert.equal("msg2", received[2].type)
      assert.equal(0, #handler._message_queue)
    end)
  end)

  describe("initialize()", function()
    it("should succeed immediately when already initialized", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      handler._initialized = true

      local callback_called = false
      local callback_err = "not_called"
      handler:initialize(function(err)
        callback_called = true
        callback_err = err
      end)

      assert.is_true(callback_called)
      assert.is_nil(callback_err)
    end)

    it("should succeed immediately for non-streaming mode", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        is_streaming = false,
      })

      local callback_called = false
      local callback_err = "not_called"
      handler:initialize(function(err)
        callback_called = true
        callback_err = err
      end)

      assert.is_true(callback_called)
      assert.is_nil(callback_err)
      assert.is_true(handler._initialized)
    end)

    it("should handle nil callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        is_streaming = false,
      })

      -- Should not throw
      handler:initialize()
      assert.is_true(handler._initialized)
    end)
  end)

  describe("send_message()", function()
    it("should send string message as user message", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:send_message("Hello Claude")

      assert.equal(1, #written_data)
      assert.matches('"type":"user"', written_data[1])
      assert.matches('"content":"Hello Claude"', written_data[1])
    end)

    it("should send table message as-is", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:send_message({
        type = "user",
        content = "Custom message",
        session_id = "test-session"
      })

      assert.equal(1, #written_data)
      assert.matches('"session_id":"test%-session"', written_data[1])
    end)

    it("should call callback on success", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local callback_called = false
      local callback_err = "not_called"
      handler:send_message("Test", function(err)
        callback_called = true
        callback_err = err
      end)

      assert.is_true(callback_called)
      assert.is_nil(callback_err)
    end)
  end)

  describe("start()", function()
    it("should set up transport message callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      handler:start()

      assert.is_not_nil(transport._on_message)
    end)
  end)

  describe("_process_message()", function()
    it("should handle nil message", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Should not throw
      handler:_process_message(nil)
    end)

    it("should queue non-control messages when no callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      handler:_process_message({ type = "assistant", content = {} })

      assert.equal(1, #handler._message_queue)
    end)

    it("should forward non-control messages to callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local received_msg = nil
      handler:set_message_callback(function(msg)
        received_msg = msg
      end)

      handler:_process_message({ type = "assistant", content = {} })

      assert.is_not_nil(received_msg)
    end)
  end)

  describe("_handle_control_response()", function()
    it("should ignore response without request_id", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Should not throw
      handler:_handle_control_response({ response = {} })
    end)

    it("should ignore response for unknown request_id", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Should not throw
      handler:_handle_control_response({
        response = { request_id = "unknown" }
      })
    end)

    it("should call pending callback on success", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Manually set up a pending request
      local callback_response = nil
      local callback_err = "not_called"
      handler._pending_requests["test_req"] = {
        callback = function(response, err)
          callback_response = response
          callback_err = err
        end,
        timer = {
          stop = function() end,
          close = function() end,
        },
      }

      handler:_handle_control_response({
        response = {
          subtype = "success",
          request_id = "test_req",
          response = { data = "test" },
        }
      })

      assert.same({ data = "test" }, callback_response)
      assert.is_nil(callback_err)
    end)

    it("should call pending callback on error", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      -- Manually set up a pending request
      local callback_response = nil
      local callback_err = nil
      handler._pending_requests["test_req"] = {
        callback = function(response, err)
          callback_response = response
          callback_err = err
        end,
        timer = {
          stop = function() end,
          close = function() end,
        },
      }

      handler:_handle_control_response({
        response = {
          subtype = "error",
          request_id = "test_req",
          error = "Something failed",
        }
      })

      assert.is_nil(callback_response)
      assert.is_not_nil(callback_err)
      assert.matches("Something failed", callback_err.message)
    end)
  end)

  describe("_handle_control_request()", function()
    it("should respond with error for unknown subtype", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:_handle_control_request({
        request_id = "req_123",
        request = { subtype = "unknown_type" }
      })

      assert.equal(1, #written_data)
      assert.matches('"subtype":"error"', written_data[1])
      assert.matches("Unknown control request subtype", written_data[1])
    end)
  end)

  describe("_handle_permission_request()", function()
    it("should allow by default when no can_use_tool callback", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_permission_request({
        tool_name = "Read",
        input = { file_path = "/test.txt" },
      }, send_response)

      assert.is_not_nil(response_received)
      assert.equal("allow", response_received.behavior)
    end)

    it("should call can_use_tool callback (sync)", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        can_use_tool = function(tool_name, input, context)
          return { behavior = "deny", message = "Not allowed" }
        end,
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_permission_request({
        tool_name = "Bash",
        input = { command = "rm -rf /" },
      }, send_response)

      assert.is_not_nil(response_received)
      assert.equal("deny", response_received.behavior)
      assert.equal("Not allowed", response_received.message)
    end)

    it("should handle nil result from callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        can_use_tool = function(tool_name, input, context)
          return nil  -- Allow by default
        end,
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_permission_request({
        tool_name = "Read",
        input = {},
      }, send_response)

      assert.is_not_nil(response_received)
      assert.equal("allow", response_received.behavior)
    end)

    it("should handle callback errors", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        can_use_tool = function()
          error("Callback failed!")
        end,
      })

      local response_received = nil
      local is_error_received = nil
      local send_response = function(response, is_error)
        response_received = response
        is_error_received = is_error
      end

      handler:_handle_permission_request({
        tool_name = "Read",
        input = {},
      }, send_response)

      assert.is_true(is_error_received)
      assert.matches("Permission callback error", response_received)
    end)

    it("should include updated_input in allow response", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        can_use_tool = function(tool_name, input, context)
          return {
            behavior = "allow",
            updated_input = { file_path = "/safe/path.txt" }
          }
        end,
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_permission_request({
        tool_name = "Read",
        input = { file_path = "/etc/passwd" },
      }, send_response)

      assert.equal("allow", response_received.behavior)
      assert.same({ file_path = "/safe/path.txt" }, response_received.updated_input)
    end)
  end)

  describe("get_server_info()", function()
    it("should return nil when not initialized", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      assert.is_nil(handler:get_server_info())
    end)

    it("should return server info after initialization", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })
      handler._server_info = { version = "1.0.0" }

      assert.same({ version = "1.0.0" }, handler:get_server_info())
    end)
  end)

  describe("interrupt()", function()
    it("should send interrupt control request", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:interrupt()

      assert.equal(1, #written_data)
      assert.matches('"subtype":"interrupt"', written_data[1])
    end)
  end)

  describe("set_permission_mode()", function()
    it("should send set_permission_mode control request", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:set_permission_mode("bypassPermissions")

      assert.equal(1, #written_data)
      assert.matches('"subtype":"set_permission_mode"', written_data[1])
      assert.matches('"mode":"bypassPermissions"', written_data[1])
    end)
  end)

  describe("set_model()", function()
    it("should send set_model control request", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:set_model("claude-3-opus-20240229")

      assert.equal(1, #written_data)
      assert.matches('"subtype":"set_model"', written_data[1])
      assert.matches('"model":"claude%-3%-opus%-20240229"', written_data[1])
    end)
  end)

  describe("rewind_files()", function()
    it("should send rewind_files control request", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:rewind_files("msg_123")

      assert.equal(1, #written_data)
      assert.matches('"subtype":"rewind_files"', written_data[1])
      assert.matches('"user_message_id":"msg_123"', written_data[1])
    end)
  end)

  describe("get_mcp_status()", function()
    it("should send get_mcp_status control request", function()
      local written_data = {}
      local transport = helpers.create_mock_transport({
        on_write = function(data)
          table.insert(written_data, data)
        end
      })
      local handler = QueryHandler.new({ transport = transport })

      handler:get_mcp_status(function() end)

      assert.equal(1, #written_data)
      assert.matches('"subtype":"get_mcp_status"', written_data[1])
    end)
  end)

  describe("_handle_mcp_message()", function()
    it("should return error for unknown server", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "unknown_server",
        message = { id = 1 }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.error)
      assert.matches("Unknown SDK MCP server", response_received.error.message)
    end)

    it("should handle initialize method", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = {
          test_server = {
            name = "Test Server",
            version = "2.0.0",
            tools = {}
          }
        }
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "test_server",
        message = { id = 1, method = "initialize" }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.result)
      assert.equal("Test Server", response_received.result.serverInfo.name)
    end)

    it("should handle tools/list method", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = {
          test_server = {
            name = "Test Server",
            tools = {
              {
                name = "test_tool",
                description = "A test tool",
                input_schema = { type = "object" }
              }
            }
          }
        }
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "test_server",
        message = { id = 2, method = "tools/list" }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.result)
      assert.equal(1, #response_received.result.tools)
      assert.equal("test_tool", response_received.result.tools[1].name)
    end)

    it("should handle tools/call for unknown tool", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = {
          test_server = { name = "Test Server", tools = {} }
        }
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "test_server",
        message = {
          id = 3,
          method = "tools/call",
          params = { name = "unknown_tool" }
        }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.error)
      assert.matches("Unknown tool", response_received.error.message)
    end)

    it("should handle tools/call successfully (sync handler)", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = {
          test_server = {
            name = "Test Server",
            tools = {
              {
                name = "echo",
                description = "Echo tool",
                handler = function(args)
                  return { content = {{ type = "text", text = args.text or "empty" }}}
                end
              }
            }
          }
        }
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "test_server",
        message = {
          id = 4,
          method = "tools/call",
          params = { name = "echo", arguments = { text = "Hello" } }
        }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.result)
    end)

    it("should handle unknown method", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({
        transport = transport,
        sdk_mcp_servers = {
          test_server = { name = "Test Server" }
        }
      })

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_mcp_message({
        server_name = "test_server",
        message = { id = 5, method = "unknown/method" }
      }, send_response)

      assert.is_not_nil(response_received)
      assert.is_not_nil(response_received.error)
      assert.matches("Unknown method", response_received.error.message)
    end)
  end)

  describe("_handle_hook_callback()", function()
    it("should return error for unknown callback", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local response_received = nil
      local is_error_received = nil
      local send_response = function(response, is_error)
        response_received = response
        is_error_received = is_error
      end

      handler:_handle_hook_callback({
        callback_id = "unknown_callback",
        input = {}
      }, send_response)

      assert.is_true(is_error_received)
      assert.matches("Unknown hook callback", response_received)
    end)

    it("should call registered hook callback (sync)", function()
      local transport = helpers.create_mock_transport({})
      local handler = QueryHandler.new({ transport = transport })

      local hook_called = false
      handler._hook_callbacks["hook_0"] = function(input, tool_use_id, context)
        hook_called = true
        return { continue_ = true }
      end

      local response_received = nil
      local send_response = function(response, is_error)
        response_received = response
      end

      handler:_handle_hook_callback({
        callback_id = "hook_0",
        input = { hook_event_name = "PreToolUse" },
        tool_use_id = "tool_1"
      }, send_response)

      assert.is_true(hook_called)
      assert.is_not_nil(response_received)
      -- continue_ should be converted to "continue" for CLI
      assert.is_true(response_received["continue"])
    end)
  end)
end)
