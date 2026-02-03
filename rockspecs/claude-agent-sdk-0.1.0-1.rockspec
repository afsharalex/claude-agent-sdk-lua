rockspec_format = "3.0"
package = "claude-agent-sdk"
version = "0.1.0-1"
source = {
  url = "git+https://github.com/afsharalex/claude-agent-sdk-lua.git",
  tag = "v0.1.0",
}
description = {
  summary = "Lua SDK for Claude Code AI agent",
  detailed = [[
    A Lua port of the Claude Agent SDK, optimized for Neovim integration.
    Provides programmatic access to Claude Code for building AI-powered
    coding assistants, automation tools, and AI agents.
  ]],
  homepage = "https://github.com/afsharalex/claude-agent-sdk-lua",
  license = "MIT",
  labels = { "ai", "claude", "neovim", "sdk", "agent" },
}
dependencies = {
  "lua >= 5.1",
  -- Optional: luv for standalone Lua (vim.loop used in Neovim)
  -- Optional: lua-cjson or dkjson for standalone Lua (vim.json used in Neovim)
}
build = {
  type = "builtin",
  modules = {
    ["claude_agent_sdk"] = "lua/claude_agent_sdk/init.lua",
    ["claude_agent_sdk.version"] = "lua/claude_agent_sdk/version.lua",
    ["claude_agent_sdk.errors"] = "lua/claude_agent_sdk/errors.lua",
    ["claude_agent_sdk.types"] = "lua/claude_agent_sdk/types.lua",
    ["claude_agent_sdk.query"] = "lua/claude_agent_sdk/query.lua",
    ["claude_agent_sdk.client"] = "lua/claude_agent_sdk/client.lua",
    ["claude_agent_sdk.tool"] = "lua/claude_agent_sdk/tool.lua",
    ["claude_agent_sdk._internal"] = "lua/claude_agent_sdk/_internal/init.lua",
    ["claude_agent_sdk._internal.message_parser"] = "lua/claude_agent_sdk/_internal/message_parser.lua",
    ["claude_agent_sdk._internal.query_handler"] = "lua/claude_agent_sdk/_internal/query_handler.lua",
    ["claude_agent_sdk._internal.transport"] = "lua/claude_agent_sdk/_internal/transport/init.lua",
    ["claude_agent_sdk._internal.transport.subprocess"] = "lua/claude_agent_sdk/_internal/transport/subprocess.lua",
  },
  copy_directories = {
    "examples",
  },
}
test = {
  type = "busted",
}
