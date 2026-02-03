--- Unit tests for subprocess transport module
-- Run with: busted spec/unit/subprocess_spec.lua

-- Load test helpers first
require("spec.helpers")

describe("claude_agent_sdk._internal.transport.subprocess", function()
  local subprocess
  local mock_uv
  local spawn_calls
  local original_vim_loop
  local MOCK_CLI_PATH = "/mock/bin/claude"

  setup(function()
    package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"
    -- Store original vim.loop
    original_vim_loop = vim.loop
  end)

  teardown(function()
    -- Restore original vim.loop
    vim.loop = original_vim_loop
  end)

  before_each(function()
    -- Reset spawn calls
    spawn_calls = {}

    -- Create mock uv (libuv)
    mock_uv = {
      fs_stat = function(path)
        -- Simulate finding the CLI at our mock path
        if path == MOCK_CLI_PATH then
          return { type = "file" }
        end
        return nil
      end,
      new_pipe = function()
        return {
          read_start = function() end,
          write = function(self, data, cb) if cb then cb(nil) end end,
          shutdown = function(self, cb) if cb then cb() end end,
          close = function(self, cb) if cb then cb() end end,
          is_closing = function() return false end,
        }
      end,
      spawn = function(cmd, opts, callback)
        table.insert(spawn_calls, { cmd = cmd, opts = opts })
        return {
          kill = function() end,
          close = function(self, cb) if cb then cb() end end,
          is_closing = function() return false end,
        }, 12345
      end,
      new_timer = function()
        return {
          start = function() end,
          close = function() end,
        }
      end,
    }

    -- Inject mock uv - MUST set vim.loop since that's checked first
    vim.loop = mock_uv
    package.loaded["luv"] = mock_uv
    package.loaded["claude_agent_sdk._internal.transport.subprocess"] = nil
    subprocess = require("claude_agent_sdk._internal.transport.subprocess")
  end)

  after_each(function()
    package.loaded["luv"] = nil
    vim.loop = original_vim_loop
  end)

  describe("build_command_args via connect()", function()
    local function get_spawn_args(options, is_streaming)
      is_streaming = is_streaming == nil and true or is_streaming
      -- Always provide cli_path so find_cli succeeds with our mock
      options = options or {}
      options.cli_path = MOCK_CLI_PATH
      local transport = subprocess.new(options)
      transport:connect(is_streaming, function() end)
      return spawn_calls[1] and spawn_calls[1].opts.args or {}
    end

    describe("basic flags", function()
      it("should always include --output-format stream-json", function()
        local args = get_spawn_args({})
        assert.is_true(vim.tbl_contains(args, "--output-format"))
        assert.is_true(vim.tbl_contains(args, "stream-json"))
      end)

      it("should always include --verbose", function()
        local args = get_spawn_args({})
        assert.is_true(vim.tbl_contains(args, "--verbose"))
      end)

      it("should include --input-format stream-json for streaming mode", function()
        local args = get_spawn_args({}, true)
        assert.is_true(vim.tbl_contains(args, "--input-format"))
        assert.is_true(vim.tbl_contains(args, "stream-json"))
      end)

      it("should include --print -- for non-streaming mode", function()
        local args = get_spawn_args({}, false)
        assert.is_true(vim.tbl_contains(args, "--print"))
        assert.is_true(vim.tbl_contains(args, "--"))
      end)
    end)

    describe("max_budget_usd (CRITICAL FIX)", function()
      it("should use --max-budget-usd flag (not --max-budget)", function()
        local args = get_spawn_args({ max_budget_usd = 5.0 })
        assert.is_true(vim.tbl_contains(args, "--max-budget-usd"))
        -- Value might be "5.0" or "5" depending on Lua version
        local has_value = vim.tbl_contains(args, "5") or vim.tbl_contains(args, "5.0")
        assert.is_true(has_value)
        assert.is_false(vim.tbl_contains(args, "--max-budget"))
      end)
    end)

    describe("fork_session (CRITICAL FIX)", function()
      it("should use --fork-session flag (not --fork)", function()
        local args = get_spawn_args({ fork_session = true })
        assert.is_true(vim.tbl_contains(args, "--fork-session"))
        assert.is_false(vim.tbl_contains(args, "--fork"))
      end)
    end)

    describe("tools (IMPORTANT FIX)", function()
      it("should use comma-separated --tools flag", function()
        local args = get_spawn_args({ tools = { "Read", "Write", "Bash" } })
        local tools_idx = nil
        for i, arg in ipairs(args) do
          if arg == "--tools" then
            tools_idx = i
            break
          end
        end
        assert.is_not_nil(tools_idx)
        assert.equal("Read,Write,Bash", args[tools_idx + 1])
      end)

      it("should handle tools preset", function()
        local args = get_spawn_args({ tools = { type = "preset", preset = "claude_code" } })
        assert.is_true(vim.tbl_contains(args, "--tools-preset"))
        assert.is_true(vim.tbl_contains(args, "claude_code"))
      end)
    end)

    describe("allowed_tools (IMPORTANT FIX)", function()
      it("should use --allowedTools with comma-separated values", function()
        local args = get_spawn_args({ allowed_tools = { "Read", "Write" } })
        local idx = nil
        for i, arg in ipairs(args) do
          if arg == "--allowedTools" then
            idx = i
            break
          end
        end
        assert.is_not_nil(idx)
        assert.equal("Read,Write", args[idx + 1])
        -- Ensure we don't use the old flag name
        assert.is_false(vim.tbl_contains(args, "--allowed-tools"))
      end)
    end)

    describe("disallowed_tools (IMPORTANT FIX)", function()
      it("should use --disallowedTools with comma-separated values", function()
        local args = get_spawn_args({ disallowed_tools = { "Bash", "Edit" } })
        local idx = nil
        for i, arg in ipairs(args) do
          if arg == "--disallowedTools" then
            idx = i
            break
          end
        end
        assert.is_not_nil(idx)
        assert.equal("Bash,Edit", args[idx + 1])
        -- Ensure we don't use the old flag name
        assert.is_false(vim.tbl_contains(args, "--disallowed-tools"))
      end)
    end)

    describe("betas (IMPORTANT FIX)", function()
      it("should use --betas with comma-separated values", function()
        local args = get_spawn_args({ betas = { "context-1m-2025-08-07", "other-beta" } })
        local idx = nil
        for i, arg in ipairs(args) do
          if arg == "--betas" then
            idx = i
            break
          end
        end
        assert.is_not_nil(idx)
        assert.equal("context-1m-2025-08-07,other-beta", args[idx + 1])
        -- Ensure we don't use the old flag name
        assert.is_false(vim.tbl_contains(args, "--beta"))
      end)
    end)

    describe("setting_sources (IMPORTANT FIX)", function()
      it("should always include --setting-sources flag", function()
        local args = get_spawn_args({})
        assert.is_true(vim.tbl_contains(args, "--setting-sources"))
      end)

      it("should include empty value when no sources specified", function()
        local args = get_spawn_args({})
        local idx = nil
        for i, arg in ipairs(args) do
          if arg == "--setting-sources" then
            idx = i
            break
          end
        end
        assert.is_not_nil(idx)
        assert.equal("", args[idx + 1])
      end)

      it("should include comma-separated sources when specified", function()
        local args = get_spawn_args({ setting_sources = { "user", "project" } })
        local idx = nil
        for i, arg in ipairs(args) do
          if arg == "--setting-sources" then
            idx = i
            break
          end
        end
        assert.is_not_nil(idx)
        assert.equal("user,project", args[idx + 1])
      end)
    end)

    describe("plugins (IMPORTANT FIX)", function()
      it("should use --plugin-dir for local plugins", function()
        local args = get_spawn_args({
          plugins = {
            { type = "local", path = "/path/to/plugin" }
          }
        })
        assert.is_true(vim.tbl_contains(args, "--plugin-dir"))
        assert.is_true(vim.tbl_contains(args, "/path/to/plugin"))
        -- Ensure we don't use the old flag name
        assert.is_false(vim.tbl_contains(args, "--plugin"))
      end)

      it("should ignore plugins without local type", function()
        local args = get_spawn_args({
          plugins = {
            { type = "remote", url = "http://example.com" }
          }
        })
        assert.is_false(vim.tbl_contains(args, "--plugin-dir"))
      end)
    end)

    describe("output_format / json_schema (CRITICAL FIX)", function()
      it("should use --json-schema for json_schema type output format", function()
        local args = get_spawn_args({
          output_format = {
            type = "json_schema",
            schema = {
              type = "object",
              properties = {
                name = { type = "string" }
              }
            }
          }
        })
        assert.is_true(vim.tbl_contains(args, "--json-schema"))
        -- Ensure we don't use the old flag name
        assert.is_false(vim.tbl_contains(args, "--output-format-json"))
      end)

      it("should not include --json-schema for non-json_schema output format", function()
        local args = get_spawn_args({
          output_format = {
            type = "text"
          }
        })
        assert.is_false(vim.tbl_contains(args, "--json-schema"))
      end)
    end)

    describe("other options", function()
      it("should include --model flag", function()
        local args = get_spawn_args({ model = "claude-3-opus-20240229" })
        assert.is_true(vim.tbl_contains(args, "--model"))
        assert.is_true(vim.tbl_contains(args, "claude-3-opus-20240229"))
      end)

      it("should include --fallback-model flag", function()
        local args = get_spawn_args({ fallback_model = "claude-3-haiku-20240307" })
        assert.is_true(vim.tbl_contains(args, "--fallback-model"))
        assert.is_true(vim.tbl_contains(args, "claude-3-haiku-20240307"))
      end)

      it("should include --max-turns flag", function()
        local args = get_spawn_args({ max_turns = 10 })
        assert.is_true(vim.tbl_contains(args, "--max-turns"))
        assert.is_true(vim.tbl_contains(args, "10"))
      end)

      it("should include --permission-mode flag", function()
        local args = get_spawn_args({ permission_mode = "bypassPermissions" })
        assert.is_true(vim.tbl_contains(args, "--permission-mode"))
        assert.is_true(vim.tbl_contains(args, "bypassPermissions"))
      end)

      it("should include --cwd flag", function()
        local args = get_spawn_args({ cwd = "/home/user/project" })
        assert.is_true(vim.tbl_contains(args, "--cwd"))
        assert.is_true(vim.tbl_contains(args, "/home/user/project"))
      end)

      it("should include --system-prompt flag for string prompt", function()
        local args = get_spawn_args({ system_prompt = "You are a helpful assistant" })
        assert.is_true(vim.tbl_contains(args, "--system-prompt"))
        assert.is_true(vim.tbl_contains(args, "You are a helpful assistant"))
      end)

      it("should include --system-prompt-preset for preset prompt", function()
        local args = get_spawn_args({
          system_prompt = { type = "preset", preset = "claude_code", append = "Extra info" }
        })
        assert.is_true(vim.tbl_contains(args, "--system-prompt-preset"))
        assert.is_true(vim.tbl_contains(args, "claude_code"))
        assert.is_true(vim.tbl_contains(args, "--system-prompt-append"))
        assert.is_true(vim.tbl_contains(args, "Extra info"))
      end)

      it("should include --continue flag", function()
        local args = get_spawn_args({ continue_conversation = true })
        assert.is_true(vim.tbl_contains(args, "--continue"))
      end)

      it("should include --resume flag", function()
        local args = get_spawn_args({ resume = "session-123" })
        assert.is_true(vim.tbl_contains(args, "--resume"))
        assert.is_true(vim.tbl_contains(args, "session-123"))
      end)

      it("should include --add-dir flags", function()
        local args = get_spawn_args({ add_dirs = { "/dir1", "/dir2" } })
        local count = 0
        for _, arg in ipairs(args) do
          if arg == "--add-dir" then count = count + 1 end
        end
        assert.equal(2, count)
      end)

      it("should include --user flag", function()
        local args = get_spawn_args({ user = "user-123" })
        assert.is_true(vim.tbl_contains(args, "--user"))
        assert.is_true(vim.tbl_contains(args, "user-123"))
      end)

      it("should include --settings flag", function()
        local args = get_spawn_args({ settings = "/path/to/settings.json" })
        assert.is_true(vim.tbl_contains(args, "--settings"))
        assert.is_true(vim.tbl_contains(args, "/path/to/settings.json"))
      end)

      it("should include --max-thinking-tokens flag", function()
        local args = get_spawn_args({ max_thinking_tokens = 1000 })
        assert.is_true(vim.tbl_contains(args, "--max-thinking-tokens"))
        assert.is_true(vim.tbl_contains(args, "1000"))
      end)

      it("should include --permission-prompt-tool flag", function()
        local args = get_spawn_args({ permission_prompt_tool_name = "custom_tool" })
        assert.is_true(vim.tbl_contains(args, "--permission-prompt-tool"))
        assert.is_true(vim.tbl_contains(args, "custom_tool"))
      end)

      it("should include --include-partial-messages flag", function()
        local args = get_spawn_args({ include_partial_messages = true })
        assert.is_true(vim.tbl_contains(args, "--include-partial-messages"))
      end)

      it("should include --enable-file-checkpointing flag", function()
        local args = get_spawn_args({ enable_file_checkpointing = true })
        assert.is_true(vim.tbl_contains(args, "--enable-file-checkpointing"))
      end)
    end)

    describe("mcp_servers", function()
      it("should include --mcp-config for string path", function()
        local args = get_spawn_args({ mcp_servers = "/path/to/mcp.json" })
        assert.is_true(vim.tbl_contains(args, "--mcp-config"))
        assert.is_true(vim.tbl_contains(args, "/path/to/mcp.json"))
      end)

      it("should include --mcp-server for non-SDK servers", function()
        local args = get_spawn_args({
          mcp_servers = {
            my_server = { type = "stdio", command = "my-mcp-server" }
          }
        })
        assert.is_true(vim.tbl_contains(args, "--mcp-server"))
      end)

      it("should skip SDK servers in CLI args", function()
        local args = get_spawn_args({
          mcp_servers = {
            sdk_server = { type = "sdk", instance = {} }
          }
        })
        assert.is_false(vim.tbl_contains(args, "--mcp-server"))
      end)
    end)
  end)

  describe("SubprocessCLITransport", function()
    it("should create transport with options", function()
      local transport = subprocess.new({ model = "claude-3-5-sonnet-20241022", cli_path = MOCK_CLI_PATH })
      assert.is_not_nil(transport)
      assert.equal("claude-3-5-sonnet-20241022", transport.options.model)
    end)

    it("should track ready state", function()
      local transport = subprocess.new({ cli_path = MOCK_CLI_PATH })
      assert.is_false(transport:is_ready())

      transport:connect(true, function() end)
      assert.is_true(transport:is_ready())
    end)

    it("should set on_message callback", function()
      local transport = subprocess.new({ cli_path = MOCK_CLI_PATH })
      local callback = function() end
      transport:on_message(callback)
      assert.equal(callback, transport._on_message)
    end)

    it("should set on_stderr callback", function()
      local transport = subprocess.new({ cli_path = MOCK_CLI_PATH })
      local callback = function() end
      transport:on_stderr(callback)
      assert.equal(callback, transport._on_stderr)
    end)

    it("should set on_exit callback", function()
      local transport = subprocess.new({ cli_path = MOCK_CLI_PATH })
      local callback = function() end
      transport:on_exit(callback)
      assert.equal(callback, transport._on_exit)
    end)
  end)
end)

-- Helper to check if a value exists in a table
function vim.tbl_contains(t, value)
  for _, v in ipairs(t) do
    if v == value then
      return true
    end
  end
  return false
end
