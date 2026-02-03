# Session Management Guide

This guide covers managing conversations, sessions, and state in the Claude Agent SDK.

## Overview

Sessions allow you to:

- **Continue** existing conversations
- **Resume** previous sessions
- **Fork** sessions for branching
- **Manage** multiple concurrent conversations
- **Rewind** to previous states

## Session Basics

### Default Sessions

By default, each query uses a new session:

```lua
local sdk = require("claude_agent_sdk")

-- Each query starts fresh
sdk.query({
  prompt = "Hello",
  on_message = function(msg) end,
  on_done = function(result)
    print("Session ID: " .. result.session_id)
  end,
})
```

### Session IDs with Interactive Client

Use session IDs to manage multiple conversations:

```lua
local client = sdk.ClaudeSDKClient.new()

client:connect(nil, function(err)
  if err then return end

  -- Send to different sessions
  client:query("Start task A", "task-a", function() end)
  client:query("Start task B", "task-b", function() end)
end)

client:on_message(function(msg)
  if sdk.is_result_message(msg) then
    print("Session " .. msg.session_id .. " complete")
  end
end)
```

## Continuing Conversations

### Continue Previous Conversation

Use `continue_conversation` to resume the last conversation:

```lua
sdk.query({
  prompt = "What did we discuss earlier?",

  options = sdk.ClaudeAgentOptions.new({
    continue_conversation = true,
  }),

  on_message = function(msg) end,
  on_done = function(result) end,
})
```

### Resume Specific Session

Resume a specific session by ID:

```lua
-- First conversation
sdk.query({
  prompt = "Remember this number: 42",

  on_done = function(result)
    local session_id = result.session_id
    print("Session: " .. session_id)

    -- Resume later
    sdk.query({
      prompt = "What number did I tell you?",

      options = sdk.ClaudeAgentOptions.new({
        resume = session_id,
      }),

      on_message = function(msg)
        if sdk.is_assistant_message(msg) then
          print("Response: " .. sdk.get_text(msg))
        end
      end,
      on_done = function() end,
    })
  end,

  on_message = function() end,
})
```

## Forking Sessions

Create a branch from an existing session:

```lua
-- Original conversation
local original_session = nil

sdk.query({
  prompt = "We are discussing project architecture",

  on_done = function(result)
    original_session = result.session_id

    -- Fork to explore an alternative
    sdk.query({
      prompt = "Let's consider a microservices approach",

      options = sdk.ClaudeAgentOptions.new({
        resume = original_session,
        fork_session = true,  -- Creates a new session with same history
      }),

      on_message = function() end,
      on_done = function(fork_result)
        print("Forked session: " .. fork_result.session_id)
      end,
    })
  end,

  on_message = function() end,
})
```

## Rewinding State

With `ClaudeSDKClient`, you can rewind file changes:

```lua
local client = sdk.ClaudeSDKClient.new()
local message_history = {}

client:on_message(function(msg)
  if sdk.is_user_message(msg) then
    -- Track message UUIDs for potential rewind
    table.insert(message_history, {
      uuid = msg.uuid,
      time = os.time(),
    })
  end
end)

-- Later, rewind to a previous state
local function rewind_to_message(index)
  local msg = message_history[index]
  if msg then
    client:rewind_files(msg.uuid, function(err)
      if not err then
        print("Rewound to message " .. index)
      end
    end)
  end
end
```

## Server Information

Get information about the connected server:

```lua
client:connect(nil, function(err)
  if not err then
    local info = client:get_server_info()
    if info then
      print("Server version: " .. (info.version or "unknown"))
      print("Capabilities: " .. vim.inspect(info.capabilities or {}))
    end
  end
end)
```

## MCP Status

Check the status of MCP servers:

```lua
client:get_mcp_status(function(status, err)
  if err then
    print("Error: " .. tostring(err))
    return
  end

  if status then
    for server_name, server_status in pairs(status) do
      print(string.format("%s: %s", server_name, server_status.state or "unknown"))

      if server_status.tools then
        for _, tool in ipairs(server_status.tools) do
          print("  - " .. tool.name)
        end
      end
    end
  end
end)
```

## Multi-Session Pattern

Managing multiple independent conversations:

```lua
local sdk = require("claude_agent_sdk")

local sessions = {}

local function create_session(name)
  local session = {
    name = name,
    id = nil,
    messages = {},
  }

  function session:send(prompt, callback)
    local opts = {
      prompt = prompt,
      options = sdk.ClaudeAgentOptions.new({}),
      on_message = function(msg)
        table.insert(self.messages, msg)
      end,
      on_done = function(result)
        self.id = result.session_id
        if callback then callback(result) end
      end,
    }

    -- Resume if we have an existing session
    if self.id then
      opts.options.resume = self.id
    end

    sdk.query(opts)
  end

  function session:get_history()
    local texts = {}
    for _, msg in ipairs(self.messages) do
      if sdk.is_assistant_message(msg) then
        table.insert(texts, sdk.get_text(msg))
      end
    end
    return texts
  end

  sessions[name] = session
  return session
end

-- Usage
local code_review = create_session("code-review")
local documentation = create_session("documentation")

code_review:send("Review this function for bugs", function()
  code_review:send("What about error handling?", function()
    print("Code review complete")
  end)
end)

documentation:send("Write docs for the API", function()
  documentation:send("Add examples", function()
    print("Documentation complete")
  end)
end)
```

## Session Storage

Persist session IDs for later resumption:

```lua
local session_store = {}

local function save_session(name, session_id)
  session_store[name] = {
    id = session_id,
    created = os.time(),
  }

  -- Optionally persist to file
  local file = io.open("/tmp/sessions.json", "w")
  if file then
    -- Use cjson or dkjson for JSON encoding
    local json = require("cjson")
    file:write(json.encode(session_store))
    file:close()
  end
end

local function load_sessions()
  local file = io.open("/tmp/sessions.json", "r")
  if file then
    local json = require("cjson")
    local content = file:read("*a")
    file:close()
    session_store = json.decode(content) or {}
  end
end

local function resume_session(name)
  local session = session_store[name]
  if session then
    return session.id
  end
  return nil
end
```

## Complete Example

```lua
local sdk = require("claude_agent_sdk")

-- Session manager
local SessionManager = {}
SessionManager.__index = SessionManager

function SessionManager.new()
  local self = setmetatable({}, SessionManager)
  self.sessions = {}
  self.active_session = nil
  return self
end

function SessionManager:create(name)
  self.sessions[name] = {
    id = nil,
    name = name,
    messages = {},
    created = os.time(),
  }
  return self.sessions[name]
end

function SessionManager:get(name)
  return self.sessions[name]
end

function SessionManager:query(name, prompt, callback)
  local session = self:get(name) or self:create(name)
  self.active_session = name

  local opts = {
    prompt = prompt,
    options = sdk.ClaudeAgentOptions.new({
      max_turns = 5,
    }),
    on_message = function(msg)
      table.insert(session.messages, msg)
    end,
    on_done = function(result)
      session.id = result.session_id
      if callback then callback(result) end
    end,
  }

  if session.id then
    opts.options.resume = session.id
  end

  sdk.query(opts)
end

function SessionManager:fork(source_name, new_name)
  local source = self:get(source_name)
  if not source or not source.id then
    return nil, "Source session not found or has no ID"
  end

  local forked = self:create(new_name)

  sdk.query({
    prompt = "Continue from previous context",
    options = sdk.ClaudeAgentOptions.new({
      resume = source.id,
      fork_session = true,
    }),
    on_message = function(msg)
      table.insert(forked.messages, msg)
    end,
    on_done = function(result)
      forked.id = result.session_id
    end,
  })

  return forked
end

function SessionManager:list()
  local list = {}
  for name, session in pairs(self.sessions) do
    table.insert(list, {
      name = name,
      id = session.id,
      message_count = #session.messages,
      created = session.created,
    })
  end
  return list
end

-- Usage
local manager = SessionManager.new()

manager:query("main", "Let's build a web scraper", function(result)
  print("Created session: " .. result.session_id)

  manager:query("main", "Add error handling", function()
    print("Continued conversation")

    -- Fork to try a different approach
    manager:fork("main", "async-version")
  end)
end)

-- Run event loop
if not vim then
  require("luv").run()
end
```

## Best Practices

1. **Track session IDs** - Store them for later resumption
2. **Handle missing sessions** - Sessions may expire or be unavailable
3. **Use meaningful names** - Make sessions easy to identify
4. **Clean up old sessions** - Don't accumulate too many
5. **Consider forking** - Use forks to explore alternatives without losing original
6. **Monitor message history** - Keep track for rewind capabilities
