--- Test helpers for Claude Agent SDK
-- @module spec.helpers

local M = {}

-- Mock vim object for testing outside Neovim
if not vim then
  _G.vim = {
    loop = nil,  -- Will be set by luv if available
    json = nil,  -- Will be set by cjson/dkjson if available
    schedule = function(fn) fn() end,
    notify = function(msg, level)
      print(string.format("[%s] %s", level or "INFO", msg))
    end,
    log = {
      levels = {
        ERROR = "ERROR",
        WARN = "WARN",
        INFO = "INFO",
        DEBUG = "DEBUG",
      },
    },
    fn = {
      executable = function() return 0 end,
      exepath = function() return "" end,
      environ = function() return {} end,
      getcwd = function() return os.getenv("PWD") or "." end,
    },
    fs = {},
    tbl_extend = function(behavior, ...)
      local result = {}
      local tables = {...}
      for _, t in ipairs(tables) do
        for k, v in pairs(t) do
          result[k] = v
        end
      end
      return result
    end,
    inspect = function(t)
      return tostring(t)
    end,
  }

  -- Try to load luv
  local ok, luv = pcall(require, "luv")
  if ok then
    vim.loop = luv
  end

  -- Try to load JSON library
  local json_ok, cjson = pcall(require, "cjson")
  if json_ok then
    vim.json = cjson
  else
    local dkjson_ok, dkjson = pcall(require, "dkjson")
    if dkjson_ok then
      vim.json = dkjson
    end
  end
end

--- Create a mock transport for testing
-- @param opts table Options
-- @param opts.messages table Array of messages to return
-- @param opts.on_write function Callback when write is called
-- @return table Mock transport
function M.create_mock_transport(opts)
  opts = opts or {}
  local messages = opts.messages or {}
  local message_index = 0

  local transport = {
    _ready = false,
    _closed = false,
    _on_message = nil,
    _on_stderr = nil,
    _on_exit = nil,
    _written = {},
  }

  function transport:connect(is_streaming, callback)
    self._ready = true
    callback(nil)

    -- Emit messages
    if self._on_message then
      for _, msg in ipairs(messages) do
        vim.schedule(function()
          self._on_message(msg, nil)
        end)
      end
    end
  end

  function transport:write(data, callback)
    table.insert(self._written, data)
    if opts.on_write then
      opts.on_write(data)
    end
    if callback then callback(nil) end
  end

  function transport:end_input(callback)
    if callback then callback(nil) end
  end

  function transport:close(callback)
    self._ready = false
    self._closed = true
    if callback then callback(nil) end
  end

  function transport:is_ready()
    return self._ready
  end

  function transport:on_message(callback)
    self._on_message = callback
  end

  function transport:on_stderr(callback)
    self._on_stderr = callback
  end

  function transport:on_exit(callback)
    self._on_exit = callback
  end

  return transport
end

--- Create sample messages for testing
-- @return table Array of sample messages
function M.sample_messages()
  return {
    {
      type = "assistant",
      content = {
        { type = "text", text = "Hello! I'm Claude." },
      },
      model = "claude-3-5-sonnet-20241022",
    },
    {
      type = "result",
      subtype = "success",
      duration_ms = 1000,
      duration_api_ms = 800,
      is_error = false,
      num_turns = 1,
      session_id = "test-session",
      total_cost_usd = 0.001,
    },
  }
end

--- Assert that two tables are equal (deep comparison)
-- @param t1 table First table
-- @param t2 table Second table
-- @param path string Current path (for error messages)
function M.assert_tables_equal(t1, t2, path)
  path = path or ""

  if type(t1) ~= type(t2) then
    error(string.format("Type mismatch at %s: %s vs %s", path, type(t1), type(t2)))
  end

  if type(t1) ~= "table" then
    if t1 ~= t2 then
      error(string.format("Value mismatch at %s: %s vs %s", path, tostring(t1), tostring(t2)))
    end
    return
  end

  for k, v in pairs(t1) do
    local new_path = path .. "." .. tostring(k)
    if t2[k] == nil then
      error(string.format("Missing key at %s", new_path))
    end
    M.assert_tables_equal(v, t2[k], new_path)
  end

  for k in pairs(t2) do
    if t1[k] == nil then
      local new_path = path .. "." .. tostring(k)
      error(string.format("Extra key at %s", new_path))
    end
  end
end

return M
