--- Unit tests for transport module
-- Run with: busted spec/unit/transport_spec.lua

-- Load test helpers first
require("spec.helpers")

describe("claude_agent_sdk._internal.transport", function()
  local transport_module

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
  end)

  before_each(function()
    package.loaded["claude_agent_sdk._internal.transport"] = nil
    package.loaded["claude_agent_sdk._internal.transport.subprocess"] = nil
    transport_module = require("claude_agent_sdk._internal.transport")
  end)

  describe("Transport (abstract base)", function()
    describe("new()", function()
      it("should create transport with _ready = false", function()
        local transport = transport_module.Transport.new()
        assert.is_false(transport._ready)
      end)
    end)

    describe("is_ready()", function()
      it("should return _ready state", function()
        local transport = transport_module.Transport.new()
        assert.is_false(transport:is_ready())

        transport._ready = true
        assert.is_true(transport:is_ready())
      end)
    end)

    describe("abstract methods", function()
      it("connect() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:connect(function() end)
        end, "Transport:connect() must be implemented by subclass")
      end)

      it("write() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:write("data", function() end)
        end, "Transport:write() must be implemented by subclass")
      end)

      it("end_input() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:end_input(function() end)
        end, "Transport:end_input() must be implemented by subclass")
      end)

      it("close() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:close(function() end)
        end, "Transport:close() must be implemented by subclass")
      end)

      it("on_message() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:on_message(function() end)
        end, "Transport:on_message() must be implemented by subclass")
      end)

      it("on_stderr() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:on_stderr(function() end)
        end, "Transport:on_stderr() must be implemented by subclass")
      end)

      it("on_exit() should throw error", function()
        local transport = transport_module.Transport.new()
        assert.has_error(function()
          transport:on_exit(function() end)
        end, "Transport:on_exit() must be implemented by subclass")
      end)
    end)
  end)

  describe("SubprocessCLITransport export", function()
    it("should export SubprocessCLITransport", function()
      assert.is_not_nil(transport_module.SubprocessCLITransport)
    end)
  end)
end)
