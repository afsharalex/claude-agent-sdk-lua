--- Unit tests for tool module
-- Run with: busted spec/unit/tool_spec.lua

-- Load test helpers first
require("spec.helpers")

describe("claude_agent_sdk.tool", function()
  local tool_module
  local types

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    tool_module = require("claude_agent_sdk.tool")
    types = require("claude_agent_sdk.types")
  end)

  describe("convert_type_hint", function()
    it("should convert string type hints", function()
      assert.same({ type = "string" }, tool_module.convert_type_hint("string"))
      assert.same({ type = "number" }, tool_module.convert_type_hint("number"))
      assert.same({ type = "integer" }, tool_module.convert_type_hint("integer"))
      assert.same({ type = "boolean" }, tool_module.convert_type_hint("boolean"))
      assert.same({ type = "object" }, tool_module.convert_type_hint("table"))
      assert.same({ type = "array" }, tool_module.convert_type_hint("array"))
    end)

    it("should convert shorthand type hints", function()
      assert.same({ type = "number" }, tool_module.convert_type_hint("float"))
      assert.same({ type = "integer" }, tool_module.convert_type_hint("int"))
      assert.same({ type = "boolean" }, tool_module.convert_type_hint("bool"))
    end)

    it("should handle array types", function()
      local result = tool_module.convert_type_hint({ "string" })
      assert.same({
        type = "array",
        items = { type = "string" },
      }, result)
    end)

    it("should pass through existing schema", function()
      local schema = { type = "string", minLength = 1 }
      assert.same(schema, tool_module.convert_type_hint(schema))
    end)
  end)

  describe("convert_to_json_schema", function()
    it("should convert simple type map", function()
      local input = {
        name = "string",
        age = "integer",
      }
      local schema = tool_module.convert_to_json_schema(input)

      assert.equal("object", schema.type)
      assert.same({ type = "string" }, schema.properties.name)
      assert.same({ type = "integer" }, schema.properties.age)
      assert.truthy(schema.required)
    end)

    it("should pass through existing JSON Schema", function()
      local input = {
        type = "object",
        properties = {
          foo = { type = "string" },
        },
      }
      local schema = tool_module.convert_to_json_schema(input)
      assert.same(input, schema)
    end)

    it("should handle nil input", function()
      local schema = tool_module.convert_to_json_schema(nil)
      assert.equal("object", schema.type)
      assert.same({}, schema.properties)
    end)
  end)

  describe("tool decorator", function()
    it("should create SdkMcpTool", function()
      local handler = function(args)
        return { content = { { type = "text", text = tostring(args.a + args.b) } } }
      end

      local add_tool = tool_module.tool("add", "Add two numbers", {
        a = "number",
        b = "number",
      })(handler)

      assert.equal("add", add_tool.name)
      assert.equal("Add two numbers", add_tool.description)
      assert.truthy(add_tool.input_schema)
      assert.truthy(add_tool.handler)
    end)
  end)

  describe("SdkMcpTool", function()
    it("should create with all fields", function()
      local tool = tool_module.SdkMcpTool.new({
        name = "test_tool",
        description = "A test tool",
        input_schema = { x = "number" },
        handler = function() end,
      })

      assert.equal("test_tool", tool.name)
      assert.equal("A test tool", tool.description)
      assert.truthy(tool.input_schema.properties)
      assert.truthy(tool.handler)
    end)
  end)

  describe("SdkMcpServer", function()
    it("should create with tools", function()
      local tool1 = tool_module.SdkMcpTool.new({
        name = "tool1",
        description = "Tool 1",
        handler = function() end,
      })

      local server = tool_module.SdkMcpServer.new({
        name = "test_server",
        version = "2.0.0",
        tools = { tool1 },
      })

      assert.equal("test_server", server.name)
      assert.equal("2.0.0", server.version)
      assert.equal(1, #server.tools)
    end)

    it("should add tools", function()
      local server = tool_module.SdkMcpServer.new({
        name = "test",
      })

      local tool = tool_module.SdkMcpTool.new({
        name = "added_tool",
        description = "Added",
        handler = function() end,
      })

      server:add_tool(tool)
      assert.equal(1, #server.tools)
    end)

    it("should get tool by name", function()
      local tool1 = tool_module.SdkMcpTool.new({
        name = "tool1",
        description = "Tool 1",
        handler = function() end,
      })
      local tool2 = tool_module.SdkMcpTool.new({
        name = "tool2",
        description = "Tool 2",
        handler = function() end,
      })

      local server = tool_module.SdkMcpServer.new({
        name = "test",
        tools = { tool1, tool2 },
      })

      local found = server:get_tool("tool2")
      assert.equal("tool2", found.name)

      local not_found = server:get_tool("tool3")
      assert.is_nil(not_found)
    end)
  end)

  describe("create_sdk_mcp_server", function()
    it("should create McpSdkServerConfig", function()
      local tool = tool_module.SdkMcpTool.new({
        name = "test",
        description = "Test",
        handler = function() end,
      })

      local config = tool_module.create_sdk_mcp_server("calc", "1.0.0", { tool })

      assert.is_true(types.is_type(config, types.McpSdkServerConfig))
      assert.equal("sdk", config.type)
      assert.equal("calc", config.name)
      assert.truthy(config.instance)
      assert.equal("calc", config.instance.name)
    end)

    it("should work with 2-arg form (version omitted)", function()
      local tool = tool_module.SdkMcpTool.new({
        name = "test",
        description = "Test",
        handler = function() end,
      })

      local config = tool_module.create_sdk_mcp_server("calc", { tool })

      assert.equal("sdk", config.type)
      assert.equal("calc", config.name)
      assert.equal("1.0.0", config.instance.version)
    end)
  end)

  describe("helper functions", function()
    it("text_content should create text response", function()
      local result = tool_module.text_content("Hello")
      assert.same({
        content = {
          { type = "text", text = "Hello" },
        },
      }, result)
    end)

    it("error_content should create error response", function()
      local result = tool_module.error_content("Error!")
      assert.same({
        content = {
          { type = "text", text = "Error!" },
        },
        isError = true,
      }, result)
    end)

    it("image_content should create image response", function()
      local result = tool_module.image_content("base64data", "image/png")
      assert.same({
        content = {
          { type = "image", data = "base64data", mimeType = "image/png" },
        },
      }, result)
    end)
  end)
end)
