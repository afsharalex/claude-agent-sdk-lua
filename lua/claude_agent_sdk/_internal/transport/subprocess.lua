--- Subprocess CLI Transport for Claude Agent SDK
-- Manages communication with Claude Code CLI via stdin/stdout
-- @module claude_agent_sdk._internal.transport.subprocess

local errors = require("claude_agent_sdk.errors")

-- Get libuv handle (vim.loop in Neovim, luv standalone)
local uv
if vim and vim.loop then
  uv = vim.loop
else
  local ok, luv = pcall(require, "luv")
  if ok then
    uv = luv
  else
    error("No libuv available. Run in Neovim or install luv.")
  end
end

local M = {}
M.__index = M

-- Default buffer size (1MB)
local DEFAULT_MAX_BUFFER_SIZE = 1024 * 1024

-- Common CLI locations to search
local CLI_SEARCH_PATHS = {
  -- Unix-like systems
  os.getenv("HOME") and (os.getenv("HOME") .. "/.npm-global/bin/claude") or nil,
  "/usr/local/bin/claude",
  os.getenv("HOME") and (os.getenv("HOME") .. "/.local/bin/claude") or nil,
  os.getenv("HOME") and (os.getenv("HOME") .. "/node_modules/.bin/claude") or nil,
  os.getenv("HOME") and (os.getenv("HOME") .. "/.yarn/bin/claude") or nil,
  os.getenv("HOME") and (os.getenv("HOME") .. "/.claude/local/claude") or nil,
}

--- Find the Claude CLI executable
-- @param cli_path string|nil Optional explicit path to CLI
-- @return string Path to CLI executable
-- @raise CLINotFoundError if CLI not found
local function find_cli(cli_path)
  -- If explicit path provided, check it exists
  if cli_path then
    local stat = uv.fs_stat(cli_path)
    if stat then
      return cli_path
    else
      error(errors.CLINotFoundError.new(nil, cli_path))
    end
  end

  -- Try which/where command first
  local which_cmd = vim and vim.fn.executable("claude") == 1 and vim.fn.exepath("claude")
  if which_cmd and #which_cmd > 0 then
    return which_cmd
  end

  -- Fallback: try common paths
  for _, path in ipairs(CLI_SEARCH_PATHS) do
    if path then
      local stat = uv.fs_stat(path)
      if stat then
        return path
      end
    end
  end

  error(errors.CLINotFoundError.new())
end

--- Build command arguments from options
-- @param options table ClaudeAgentOptions
-- @param is_streaming boolean Whether to use streaming mode
-- @return table Array of command arguments
local function build_command_args(options, is_streaming)
  local args = {}

  -- Output format
  table.insert(args, "--output-format")
  table.insert(args, "stream-json")

  -- Streaming input
  if is_streaming then
    table.insert(args, "--input-format")
    table.insert(args, "stream-json")
  else
    table.insert(args, "--print")
    table.insert(args, "--")
  end

  -- Verbose mode for message output
  table.insert(args, "--verbose")

  -- Working directory
  if options.cwd then
    table.insert(args, "--cwd")
    table.insert(args, tostring(options.cwd))
  end

  -- Model
  if options.model then
    table.insert(args, "--model")
    table.insert(args, options.model)
  end

  -- Fallback model
  if options.fallback_model then
    table.insert(args, "--fallback-model")
    table.insert(args, options.fallback_model)
  end

  -- Permission mode
  if options.permission_mode then
    table.insert(args, "--permission-mode")
    table.insert(args, options.permission_mode)
  end

  -- Max turns
  if options.max_turns then
    table.insert(args, "--max-turns")
    table.insert(args, tostring(options.max_turns))
  end

  -- Max budget
  if options.max_budget_usd then
    table.insert(args, "--max-budget-usd")
    table.insert(args, tostring(options.max_budget_usd))
  end

  -- System prompt
  if options.system_prompt then
    if type(options.system_prompt) == "string" then
      table.insert(args, "--system-prompt")
      table.insert(args, options.system_prompt)
    elseif type(options.system_prompt) == "table" and options.system_prompt.type == "preset" then
      -- Preset system prompt handled differently
      table.insert(args, "--system-prompt-preset")
      table.insert(args, options.system_prompt.preset)
      if options.system_prompt.append then
        table.insert(args, "--system-prompt-append")
        table.insert(args, options.system_prompt.append)
      end
    end
  end

  -- Tools
  if options.tools then
    if type(options.tools) == "table" and options.tools.type == "preset" then
      table.insert(args, "--tools-preset")
      table.insert(args, options.tools.preset)
    elseif type(options.tools) == "table" and #options.tools > 0 then
      table.insert(args, "--tools")
      table.insert(args, table.concat(options.tools, ","))
    end
  end

  -- Allowed tools
  if options.allowed_tools and #options.allowed_tools > 0 then
    table.insert(args, "--allowedTools")
    table.insert(args, table.concat(options.allowed_tools, ","))
  end

  -- Disallowed tools
  if options.disallowed_tools and #options.disallowed_tools > 0 then
    table.insert(args, "--disallowedTools")
    table.insert(args, table.concat(options.disallowed_tools, ","))
  end

  -- MCP servers
  if options.mcp_servers then
    if type(options.mcp_servers) == "string" then
      -- Path to MCP config file
      table.insert(args, "--mcp-config")
      table.insert(args, options.mcp_servers)
    elseif type(options.mcp_servers) == "table" then
      -- Inline MCP servers - need to convert to JSON
      local json = require("claude_agent_sdk._internal.message_parser").json
      for name, config in pairs(options.mcp_servers) do
        if config.type ~= "sdk" then
          -- Only include non-SDK servers in CLI args
          table.insert(args, "--mcp-server")
          table.insert(args, name .. "=" .. json.encode(config))
        end
      end
    end
  end

  -- Continue conversation
  if options.continue_conversation then
    table.insert(args, "--continue")
  end

  -- Resume session
  if options.resume then
    table.insert(args, "--resume")
    table.insert(args, options.resume)
  end

  -- Fork session
  if options.fork_session then
    table.insert(args, "--fork-session")
  end

  -- Additional directories
  if options.add_dirs and #options.add_dirs > 0 then
    for _, dir in ipairs(options.add_dirs) do
      table.insert(args, "--add-dir")
      table.insert(args, tostring(dir))
    end
  end

  -- User identifier
  if options.user then
    table.insert(args, "--user")
    table.insert(args, options.user)
  end

  -- Settings file
  if options.settings then
    table.insert(args, "--settings")
    table.insert(args, options.settings)
  end

  -- Setting sources (always include, can be empty)
  local sources_value = ""
  if options.setting_sources and #options.setting_sources > 0 then
    sources_value = table.concat(options.setting_sources, ",")
  end
  table.insert(args, "--setting-sources")
  table.insert(args, sources_value)

  -- Betas
  if options.betas and #options.betas > 0 then
    table.insert(args, "--betas")
    table.insert(args, table.concat(options.betas, ","))
  end

  -- Permission prompt tool name
  if options.permission_prompt_tool_name then
    table.insert(args, "--permission-prompt-tool")
    table.insert(args, options.permission_prompt_tool_name)
  end

  -- Include partial messages
  if options.include_partial_messages then
    table.insert(args, "--include-partial-messages")
  end

  -- Max thinking tokens
  if options.max_thinking_tokens then
    table.insert(args, "--max-thinking-tokens")
    table.insert(args, tostring(options.max_thinking_tokens))
  end

  -- Output format (structured output with JSON schema)
  if options.output_format then
    if type(options.output_format) == "table" and options.output_format.type == "json_schema" then
      local schema = options.output_format.schema
      if schema then
        local json = require("claude_agent_sdk._internal.message_parser").json
        table.insert(args, "--json-schema")
        table.insert(args, json.encode(schema))
      end
    end
  end

  -- Enable file checkpointing
  if options.enable_file_checkpointing then
    table.insert(args, "--enable-file-checkpointing")
  end

  -- Sandbox settings
  if options.sandbox then
    local json = require("claude_agent_sdk._internal.message_parser").json
    table.insert(args, "--sandbox")
    table.insert(args, json.encode(options.sandbox))
  end

  -- Plugins
  if options.plugins and #options.plugins > 0 then
    for _, plugin in ipairs(options.plugins) do
      if type(plugin) == "table" and plugin.type == "local" and plugin.path then
        table.insert(args, "--plugin-dir")
        table.insert(args, plugin.path)
      end
    end
  end

  -- Agents
  if options.agents then
    local json = require("claude_agent_sdk._internal.message_parser").json
    table.insert(args, "--agents")
    table.insert(args, json.encode(options.agents))
  end

  -- Extra args (key-value pairs)
  if options.extra_args then
    for key, value in pairs(options.extra_args) do
      table.insert(args, "--" .. key)
      if value ~= nil then
        table.insert(args, tostring(value))
      end
    end
  end

  return args
end

--- Create a new SubprocessCLITransport
-- @param options table ClaudeAgentOptions
-- @return SubprocessCLITransport
function M.new(options)
  local self = setmetatable({}, M)

  self.options = options or {}
  self.max_buffer_size = options.max_buffer_size or DEFAULT_MAX_BUFFER_SIZE

  -- Process handles
  self.handle = nil
  self.stdin = nil
  self.stdout = nil
  self.stderr = nil

  -- State
  self._ready = false
  self._closed = false
  self._exit_code = nil
  self._exit_signal = nil

  -- Callbacks
  self._on_message = nil
  self._on_stderr = nil
  self._on_exit = nil

  -- Buffer for incomplete JSON
  self._json_buffer = ""

  -- Find CLI path
  self.cli_path = find_cli(options.cli_path)

  return self
end

--- Check if transport is ready
-- @return boolean
function M:is_ready()
  return self._ready and not self._closed
end

--- Set callback for receiving messages
-- @param callback function(message, err) Called for each message received
function M:on_message(callback)
  self._on_message = callback
end

--- Set callback for stderr output
-- @param callback function(data) Called for each stderr chunk
function M:on_stderr(callback)
  self._on_stderr = callback
end

--- Set callback for process exit
-- @param callback function(code, signal) Called when process exits
function M:on_exit(callback)
  self._on_exit = callback
end

--- Parse incoming data and emit messages
-- @param data string Raw data from stdout
local function parse_and_emit(self, data)
  if not data or #data == 0 then
    return
  end

  -- Add data to buffer
  self._json_buffer = self._json_buffer .. data

  -- Check buffer size limit
  if #self._json_buffer > self.max_buffer_size then
    local err = errors.CLIJSONDecodeError.new(
      self._json_buffer:sub(1, 100) .. "...",
      "Buffer size exceeded " .. self.max_buffer_size .. " bytes"
    )
    if self._on_message then
      self._on_message(nil, err)
    end
    self._json_buffer = ""
    return
  end

  local json = require("claude_agent_sdk._internal.message_parser").json

  -- Process complete JSON objects (newline-delimited)
  while true do
    local newline_pos = self._json_buffer:find("\n")
    if not newline_pos then
      break
    end

    local line = self._json_buffer:sub(1, newline_pos - 1)
    self._json_buffer = self._json_buffer:sub(newline_pos + 1)

    -- Skip empty lines
    line = line:match("^%s*(.-)%s*$")  -- trim
    if #line > 0 then
      local ok, parsed = pcall(json.decode, line)
      if ok then
        if self._on_message then
          -- Schedule callback to avoid blocking
          if vim and vim.schedule then
            vim.schedule(function()
              self._on_message(parsed, nil)
            end)
          else
            self._on_message(parsed, nil)
          end
        end
      else
        -- JSON parsing failed - might be incomplete, put it back
        -- But only if it looks like it could be valid JSON start
        if line:match("^%s*{") or line:match("^%s*%[") then
          self._json_buffer = line .. "\n" .. self._json_buffer
          break
        else
          -- Invalid JSON, report error
          local err = errors.CLIJSONDecodeError.new(line, parsed)
          if self._on_message then
            if vim and vim.schedule then
              vim.schedule(function()
                self._on_message(nil, err)
              end)
            else
              self._on_message(nil, err)
            end
          end
        end
      end
    end
  end
end

--- Connect to the CLI process
-- @param is_streaming boolean Whether to use streaming mode
-- @param callback function(err) Callback called when connected
function M:connect(is_streaming, callback)
  callback = callback or function() end

  if self._ready then
    callback(nil)
    return
  end

  if self._closed then
    callback(errors.CLIConnectionError.new("Transport has been closed"))
    return
  end

  -- Build command arguments
  local args = build_command_args(self.options, is_streaming)

  -- Create pipes for stdin, stdout, stderr
  self.stdin = uv.new_pipe(false)
  self.stdout = uv.new_pipe(false)
  self.stderr = uv.new_pipe(false)

  -- Prepare environment
  local env = {}
  -- Copy current environment
  if vim and vim.fn then
    for k, v in pairs(vim.fn.environ()) do
      table.insert(env, k .. "=" .. v)
    end
  else
    -- Fallback for standalone Lua
    local path = os.getenv("PATH") or ""
    local home = os.getenv("HOME") or ""
    table.insert(env, "PATH=" .. path)
    table.insert(env, "HOME=" .. home)
  end

  -- Add custom environment variables
  if self.options.env then
    for k, v in pairs(self.options.env) do
      table.insert(env, k .. "=" .. v)
    end
  end

  -- Signal SDK mode
  table.insert(env, "CLAUDE_CODE_SDK=1")

  -- Spawn process
  local spawn_opts = {
    args = args,
    stdio = { self.stdin, self.stdout, self.stderr },
    env = env,
    cwd = self.options.cwd and tostring(self.options.cwd) or nil,
  }

  local handle, pid = uv.spawn(self.cli_path, spawn_opts, function(code, signal)
    self._exit_code = code
    self._exit_signal = signal
    self._ready = false

    if self._on_exit then
      if vim and vim.schedule then
        vim.schedule(function()
          self._on_exit(code, signal)
        end)
      else
        self._on_exit(code, signal)
      end
    end
  end)

  if not handle then
    local err = errors.CLIConnectionError.new("Failed to spawn CLI process: " .. tostring(pid))
    callback(err)
    return
  end

  self.handle = handle
  self.pid = pid

  -- Start reading stdout
  self.stdout:read_start(function(err, data)
    if err then
      if self._on_message then
        local parse_err = errors.CLIConnectionError.new("Error reading stdout: " .. tostring(err))
        if vim and vim.schedule then
          vim.schedule(function()
            self._on_message(nil, parse_err)
          end)
        else
          self._on_message(nil, parse_err)
        end
      end
      return
    end

    if data then
      parse_and_emit(self, data)
    end
  end)

  -- Start reading stderr
  self.stderr:read_start(function(err, data)
    if err then
      return
    end

    if data and self._on_stderr then
      if vim and vim.schedule then
        vim.schedule(function()
          self._on_stderr(data)
        end)
      else
        self._on_stderr(data)
      end
    end
  end)

  self._ready = true
  callback(nil)
end

--- Write data to stdin
-- @param data string Data to write (should include newline)
-- @param callback function(err) Callback called when write completes
function M:write(data, callback)
  callback = callback or function() end

  if not self._ready or self._closed then
    callback(errors.CLIConnectionError.new("Transport not ready"))
    return
  end

  if not self.stdin then
    callback(errors.CLIConnectionError.new("stdin not available"))
    return
  end

  self.stdin:write(data, function(err)
    if err then
      callback(errors.CLIConnectionError.new("Error writing to stdin: " .. tostring(err)))
    else
      callback(nil)
    end
  end)
end

--- End input (close stdin while keeping stdout open)
-- @param callback function(err) Callback called when input is ended
function M:end_input(callback)
  callback = callback or function() end

  if self.stdin then
    self.stdin:shutdown(function()
      callback(nil)
    end)
  else
    callback(nil)
  end
end

--- Close the transport
-- @param callback function(err) Callback called when closed
function M:close(callback)
  callback = callback or function() end

  if self._closed then
    callback(nil)
    return
  end

  self._closed = true
  self._ready = false

  -- Close all handles
  local function close_handle(handle, cb)
    if handle and not handle:is_closing() then
      handle:close(cb)
    else
      cb()
    end
  end

  local remaining = 4
  local function done()
    remaining = remaining - 1
    if remaining == 0 then
      callback(nil)
    end
  end

  close_handle(self.stdin, done)
  close_handle(self.stdout, done)
  close_handle(self.stderr, done)

  if self.handle and not self.handle:is_closing() then
    -- Try to terminate gracefully first
    self.handle:kill("sigterm")
    -- Give it a moment, then force kill
    local timer = uv.new_timer()
    timer:start(1000, 0, function()
      timer:close()
      if self.handle and not self.handle:is_closing() then
        self.handle:kill("sigkill")
        self.handle:close(done)
      else
        done()
      end
    end)
  else
    done()
  end
end

--- Get exit code
-- @return number|nil Exit code if process has exited
function M:get_exit_code()
  return self._exit_code
end

--- Get exit signal
-- @return string|nil Exit signal if process was killed
function M:get_exit_signal()
  return self._exit_signal
end

return M
