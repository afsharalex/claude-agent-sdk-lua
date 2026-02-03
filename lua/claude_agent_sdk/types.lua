--- Type definitions for Claude Agent SDK
-- @module claude_agent_sdk.types

local M = {}

-- Utility functions for working with types
local function create_class(name, defaults)
  local class = {}
  class.__index = class
  class.__type = name

  function class.new(opts)
    opts = opts or {}
    local self = setmetatable({}, class)
    -- Apply defaults
    if defaults then
      for k, v in pairs(defaults) do
        if type(v) == "function" then
          self[k] = v()
        else
          self[k] = v
        end
      end
    end
    -- Apply provided options
    for k, v in pairs(opts) do
      self[k] = v
    end
    return self
  end

  return class
end

--- Check if a value is of a specific type
-- @param value any The value to check
-- @param type_name string|table The type name or class to check against
-- @return boolean
function M.is_type(value, type_name)
  if type(value) ~= "table" then
    return false
  end
  local mt = getmetatable(value)
  if mt and mt.__type then
    if type(type_name) == "string" then
      return mt.__type == type_name
    elseif type(type_name) == "table" and type_name.__type then
      return mt.__type == type_name.__type
    end
  end
  return false
end

-- =============================================================================
-- PERMISSION MODES AND LITERALS
-- =============================================================================

--- Permission mode values
-- @field default Normal permission checking
-- @field acceptEdits Accept edit operations automatically
-- @field plan Planning mode
-- @field bypassPermissions Bypass all permissions
M.PermissionMode = {
  default = "default",
  acceptEdits = "acceptEdits",
  plan = "plan",
  bypassPermissions = "bypassPermissions",
}

--- SDK Beta feature flags
M.SdkBeta = {
  CONTEXT_1M = "context-1m-2025-08-07",
}

--- Setting source options
M.SettingSource = {
  user = "user",
  project = "project",
  ["local"] = "local",
}

--- Permission update destinations
M.PermissionUpdateDestination = {
  userSettings = "userSettings",
  projectSettings = "projectSettings",
  localSettings = "localSettings",
  session = "session",
}

--- Permission behaviors
M.PermissionBehavior = {
  allow = "allow",
  deny = "deny",
  ask = "ask",
}

--- Hook event types
M.HookEvent = {
  PreToolUse = "PreToolUse",
  PostToolUse = "PostToolUse",
  PostToolUseFailure = "PostToolUseFailure",
  UserPromptSubmit = "UserPromptSubmit",
  Stop = "Stop",
  SubagentStop = "SubagentStop",
  PreCompact = "PreCompact",
}

--- Assistant message error types
M.AssistantMessageError = {
  authentication_failed = "authentication_failed",
  billing_error = "billing_error",
  rate_limit = "rate_limit",
  invalid_request = "invalid_request",
  server_error = "server_error",
  unknown = "unknown",
}

-- =============================================================================
-- CONTENT BLOCKS
-- =============================================================================

--- Text content block
-- @table TextBlock
-- @field text string The text content
M.TextBlock = create_class("TextBlock", {})

--- Thinking content block (extended thinking)
-- @table ThinkingBlock
-- @field thinking string The thinking content
-- @field signature string The signature for verification
M.ThinkingBlock = create_class("ThinkingBlock", {})

--- Tool use content block
-- @table ToolUseBlock
-- @field id string The tool use ID
-- @field name string The tool name
-- @field input table The tool input parameters
M.ToolUseBlock = create_class("ToolUseBlock", {
  input = function() return {} end,
})

--- Tool result content block
-- @table ToolResultBlock
-- @field tool_use_id string The tool use ID this is a response to
-- @field content string|table|nil The result content
-- @field is_error boolean|nil Whether this is an error result
M.ToolResultBlock = create_class("ToolResultBlock", {})

-- =============================================================================
-- MESSAGES
-- =============================================================================

--- User message
-- @table UserMessage
-- @field content string|table The message content
-- @field uuid string|nil Unique identifier
-- @field parent_tool_use_id string|nil Parent tool use ID for subagent messages
-- @field tool_use_result table|nil Tool use result data
M.UserMessage = create_class("UserMessage", {})

--- Assistant message
-- @table AssistantMessage
-- @field content table List of content blocks
-- @field model string The model that generated this message
-- @field parent_tool_use_id string|nil Parent tool use ID for subagent messages
-- @field error string|nil Error type if this is an error response
M.AssistantMessage = create_class("AssistantMessage", {
  content = function() return {} end,
})

--- System message
-- @table SystemMessage
-- @field subtype string The system message subtype
-- @field data table Additional data
M.SystemMessage = create_class("SystemMessage", {
  data = function() return {} end,
})

--- Result message (end of conversation turn)
-- @table ResultMessage
-- @field subtype string The result subtype
-- @field duration_ms number Duration in milliseconds
-- @field duration_api_ms number API duration in milliseconds
-- @field is_error boolean Whether the result is an error
-- @field num_turns number Number of turns in the conversation
-- @field session_id string The session ID
-- @field total_cost_usd number|nil Total cost in USD
-- @field usage table|nil Token usage information
-- @field result string|nil Result content
-- @field structured_output any Structured output data
M.ResultMessage = create_class("ResultMessage", {
  duration_ms = 0,
  duration_api_ms = 0,
  is_error = false,
  num_turns = 0,
})

--- Stream event (raw API event)
-- @table StreamEvent
-- @field uuid string Unique identifier
-- @field session_id string The session ID
-- @field event table Raw Anthropic API stream event
-- @field parent_tool_use_id string|nil Parent tool use ID
M.StreamEvent = create_class("StreamEvent", {
  event = function() return {} end,
})

-- =============================================================================
-- PERMISSION TYPES
-- =============================================================================

--- Permission rule value
-- @table PermissionRuleValue
-- @field tool_name string The tool name
-- @field rule_content string|nil The rule content
M.PermissionRuleValue = create_class("PermissionRuleValue", {})

--- Permission update
-- @table PermissionUpdate
-- @field type string Update type (addRules, replaceRules, removeRules, setMode, addDirectories, removeDirectories)
-- @field rules table|nil List of PermissionRuleValue
-- @field behavior string|nil Permission behavior
-- @field mode string|nil Permission mode
-- @field directories table|nil List of directories
-- @field destination string|nil Update destination
M.PermissionUpdate = create_class("PermissionUpdate", {})

--- Convert PermissionUpdate to dictionary for serialization
function M.PermissionUpdate:to_dict()
  local result = { type = self.type }
  if self.rules then
    result.rules = {}
    for _, rule in ipairs(self.rules) do
      table.insert(result.rules, {
        tool_name = rule.tool_name,
        rule_content = rule.rule_content,
      })
    end
  end
  if self.behavior then result.behavior = self.behavior end
  if self.mode then result.mode = self.mode end
  if self.directories then result.directories = self.directories end
  if self.destination then result.destination = self.destination end
  return result
end

--- Tool permission context passed to permission callbacks
-- @table ToolPermissionContext
-- @field signal any|nil Signal for async operations
-- @field suggestions table List of permission suggestions
M.ToolPermissionContext = create_class("ToolPermissionContext", {
  suggestions = function() return {} end,
})

--- Permission result: Allow
-- @table PermissionResultAllow
-- @field behavior string Always "allow"
-- @field updated_input table|nil Modified input parameters
-- @field updated_permissions table|nil Permission updates to apply
M.PermissionResultAllow = create_class("PermissionResultAllow", {
  behavior = "allow",
})

--- Permission result: Deny
-- @table PermissionResultDeny
-- @field behavior string Always "deny"
-- @field message string Denial message
-- @field interrupt boolean Whether to interrupt the conversation
M.PermissionResultDeny = create_class("PermissionResultDeny", {
  behavior = "deny",
  message = "",
  interrupt = false,
})

-- =============================================================================
-- HOOK TYPES
-- =============================================================================

--- Hook context
-- @table HookContext
-- @field signal any|nil Signal for async operations
M.HookContext = create_class("HookContext", {})

--- Hook matcher configuration
-- @table HookMatcher
-- @field matcher string|nil Pattern to match tool names
-- @field hooks table List of hook callbacks
-- @field timeout number|nil Timeout in seconds
M.HookMatcher = create_class("HookMatcher", {
  hooks = function() return {} end,
})

-- =============================================================================
-- MCP SERVER CONFIGURATIONS
-- =============================================================================

--- MCP stdio server configuration
-- @table McpStdioServerConfig
-- @field type string Always "stdio" (optional for backwards compatibility)
-- @field command string Command to run
-- @field args table|nil Command arguments
-- @field env table|nil Environment variables
M.McpStdioServerConfig = create_class("McpStdioServerConfig", {
  type = "stdio",
})

--- MCP SSE server configuration
-- @table McpSSEServerConfig
-- @field type string Always "sse"
-- @field url string Server URL
-- @field headers table|nil HTTP headers
M.McpSSEServerConfig = create_class("McpSSEServerConfig", {
  type = "sse",
})

--- MCP HTTP server configuration
-- @table McpHttpServerConfig
-- @field type string Always "http"
-- @field url string Server URL
-- @field headers table|nil HTTP headers
M.McpHttpServerConfig = create_class("McpHttpServerConfig", {
  type = "http",
})

--- MCP SDK (in-process) server configuration
-- @table McpSdkServerConfig
-- @field type string Always "sdk"
-- @field name string Server name
-- @field instance table MCP server instance
M.McpSdkServerConfig = create_class("McpSdkServerConfig", {
  type = "sdk",
})

-- =============================================================================
-- SDK PLUGIN CONFIGURATION
-- =============================================================================

--- SDK plugin configuration
-- @table SdkPluginConfig
-- @field type string Always "local"
-- @field path string Path to the plugin
M.SdkPluginConfig = create_class("SdkPluginConfig", {
  type = "local",
})

-- =============================================================================
-- SANDBOX CONFIGURATION
-- =============================================================================

--- Sandbox network configuration
-- @table SandboxNetworkConfig
-- @field allowUnixSockets table|nil Allowed Unix sockets
-- @field allowAllUnixSockets boolean|nil Allow all Unix sockets
-- @field allowLocalBinding boolean|nil Allow local binding
-- @field httpProxyPort number|nil HTTP proxy port
-- @field socksProxyPort number|nil SOCKS proxy port
M.SandboxNetworkConfig = create_class("SandboxNetworkConfig", {})

--- Sandbox ignore violations configuration
-- @table SandboxIgnoreViolations
-- @field file table|nil File violations to ignore
-- @field network table|nil Network violations to ignore
M.SandboxIgnoreViolations = create_class("SandboxIgnoreViolations", {})

--- Sandbox settings
-- @table SandboxSettings
-- @field enabled boolean|nil Whether sandbox is enabled
-- @field autoAllowBashIfSandboxed boolean|nil Auto-allow bash if sandboxed
-- @field excludedCommands table|nil Commands excluded from sandboxing
-- @field allowUnsandboxedCommands boolean|nil Allow unsandboxed commands
-- @field network SandboxNetworkConfig|nil Network configuration
-- @field ignoreViolations SandboxIgnoreViolations|nil Violations to ignore
-- @field enableWeakerNestedSandbox boolean|nil Enable weaker nested sandbox
M.SandboxSettings = create_class("SandboxSettings", {})

-- =============================================================================
-- AGENT DEFINITION
-- =============================================================================

--- Agent definition for custom agents
-- @table AgentDefinition
-- @field description string Agent description
-- @field prompt string Agent prompt
-- @field tools table|nil List of allowed tools
-- @field model string|nil Model to use (sonnet, opus, haiku, inherit)
M.AgentDefinition = create_class("AgentDefinition", {})

-- =============================================================================
-- SYSTEM PROMPT AND TOOLS PRESETS
-- =============================================================================

--- System prompt preset
-- @table SystemPromptPreset
-- @field type string Always "preset"
-- @field preset string Preset name (e.g., "claude_code")
-- @field append string|nil Text to append
M.SystemPromptPreset = create_class("SystemPromptPreset", {
  type = "preset",
  preset = "claude_code",
})

--- Tools preset
-- @table ToolsPreset
-- @field type string Always "preset"
-- @field preset string Preset name (e.g., "claude_code")
M.ToolsPreset = create_class("ToolsPreset", {
  type = "preset",
  preset = "claude_code",
})

-- =============================================================================
-- CLAUDE AGENT OPTIONS
-- =============================================================================

--- Main options class for configuring Claude Agent SDK
-- @table ClaudeAgentOptions
M.ClaudeAgentOptions = create_class("ClaudeAgentOptions", {
  -- Tool configuration
  tools = nil,
  allowed_tools = function() return {} end,
  disallowed_tools = function() return {} end,

  -- System prompt
  system_prompt = nil,

  -- MCP servers (dict, string path, or nil)
  mcp_servers = function() return {} end,

  -- Permission settings
  permission_mode = nil,
  can_use_tool = nil,
  permission_prompt_tool_name = nil,

  -- Session control
  continue_conversation = false,
  resume = nil,
  fork_session = false,

  -- Limits
  max_turns = nil,
  max_budget_usd = nil,
  max_buffer_size = nil,

  -- Model configuration
  model = nil,
  fallback_model = nil,
  betas = function() return {} end,

  -- Paths and environment
  cwd = nil,
  cli_path = nil,
  settings = nil,
  add_dirs = function() return {} end,
  env = function() return {} end,
  extra_args = function() return {} end,

  -- Debug and stderr handling
  debug_stderr = nil,  -- Will use io.stderr by default
  stderr = nil,  -- Callback function for stderr

  -- Hooks
  hooks = nil,

  -- User identifier
  user = nil,

  -- Message handling
  include_partial_messages = false,

  -- Agents
  agents = nil,

  -- Settings sources
  setting_sources = nil,

  -- Sandbox
  sandbox = nil,

  -- Plugins
  plugins = function() return {} end,

  -- Extended thinking
  max_thinking_tokens = nil,

  -- Output format
  output_format = nil,

  -- File checkpointing
  enable_file_checkpointing = false,
})

-- =============================================================================
-- CONTROL PROTOCOL TYPES
-- =============================================================================

--- SDK control request wrapper
-- @table SDKControlRequest
-- @field type string Always "control_request"
-- @field request_id string Unique request ID
-- @field request table The actual request
M.SDKControlRequest = create_class("SDKControlRequest", {
  type = "control_request",
})

--- Control response (success)
-- @table ControlResponse
-- @field subtype string Always "success"
-- @field request_id string Matching request ID
-- @field response table|nil Response data
M.ControlResponse = create_class("ControlResponse", {
  subtype = "success",
})

--- Control error response
-- @table ControlErrorResponse
-- @field subtype string Always "error"
-- @field request_id string Matching request ID
-- @field error string Error message
M.ControlErrorResponse = create_class("ControlErrorResponse", {
  subtype = "error",
})

--- SDK control response wrapper
-- @table SDKControlResponse
-- @field type string Always "control_response"
-- @field response table ControlResponse or ControlErrorResponse
M.SDKControlResponse = create_class("SDKControlResponse", {
  type = "control_response",
})

-- =============================================================================
-- HOOK INPUT TYPES
-- =============================================================================

--- Base hook input (shared fields)
-- @table BaseHookInput
-- @field session_id string Session ID
-- @field transcript_path string Path to transcript
-- @field cwd string Current working directory
-- @field permission_mode string|nil Current permission mode
M.BaseHookInput = create_class("BaseHookInput", {})

--- PreToolUse hook input
-- @table PreToolUseHookInput
-- @field hook_event_name string Always "PreToolUse"
-- @field tool_name string Name of the tool
-- @field tool_input table Tool input parameters
M.PreToolUseHookInput = create_class("PreToolUseHookInput", {
  hook_event_name = "PreToolUse",
})

--- PostToolUse hook input
-- @table PostToolUseHookInput
-- @field hook_event_name string Always "PostToolUse"
-- @field tool_name string Name of the tool
-- @field tool_input table Tool input parameters
-- @field tool_response any Tool response
M.PostToolUseHookInput = create_class("PostToolUseHookInput", {
  hook_event_name = "PostToolUse",
})

--- PostToolUseFailure hook input
-- @table PostToolUseFailureHookInput
-- @field hook_event_name string Always "PostToolUseFailure"
-- @field tool_name string Name of the tool
-- @field tool_input table Tool input parameters
-- @field tool_use_id string Tool use ID
-- @field error string Error message
-- @field is_interrupt boolean|nil Whether this was an interrupt
M.PostToolUseFailureHookInput = create_class("PostToolUseFailureHookInput", {
  hook_event_name = "PostToolUseFailure",
})

--- UserPromptSubmit hook input
-- @table UserPromptSubmitHookInput
-- @field hook_event_name string Always "UserPromptSubmit"
-- @field prompt string The submitted prompt
M.UserPromptSubmitHookInput = create_class("UserPromptSubmitHookInput", {
  hook_event_name = "UserPromptSubmit",
})

--- Stop hook input
-- @table StopHookInput
-- @field hook_event_name string Always "Stop"
-- @field stop_hook_active boolean Whether stop hook is active
M.StopHookInput = create_class("StopHookInput", {
  hook_event_name = "Stop",
})

--- SubagentStop hook input
-- @table SubagentStopHookInput
-- @field hook_event_name string Always "SubagentStop"
-- @field stop_hook_active boolean Whether stop hook is active
M.SubagentStopHookInput = create_class("SubagentStopHookInput", {
  hook_event_name = "SubagentStop",
})

--- PreCompact hook input
-- @table PreCompactHookInput
-- @field hook_event_name string Always "PreCompact"
-- @field trigger string Trigger type ("manual" or "auto")
-- @field custom_instructions string|nil Custom compaction instructions
M.PreCompactHookInput = create_class("PreCompactHookInput", {
  hook_event_name = "PreCompact",
})

-- =============================================================================
-- HOOK OUTPUT TYPES
-- =============================================================================

--- Async hook JSON output
-- @table AsyncHookJSONOutput
-- @field async boolean Always true
-- @field asyncTimeout number|nil Timeout in milliseconds
M.AsyncHookJSONOutput = create_class("AsyncHookJSONOutput", {
  async = true,
})

--- Sync hook JSON output
-- @table SyncHookJSONOutput
-- @field continue boolean|nil Whether to continue
-- @field suppressOutput boolean|nil Whether to suppress output
-- @field stopReason string|nil Reason for stopping
-- @field decision string|nil Decision ("block")
-- @field systemMessage string|nil System message to display
-- @field reason string|nil Reason for Claude
-- @field hookSpecificOutput table|nil Hook-specific output
M.SyncHookJSONOutput = create_class("SyncHookJSONOutput", {})

--- PreToolUse hook specific output
-- @table PreToolUseHookSpecificOutput
-- @field hookEventName string Always "PreToolUse"
-- @field permissionDecision string|nil Permission decision (allow, deny, ask)
-- @field permissionDecisionReason string|nil Reason for decision
-- @field updatedInput table|nil Modified input
M.PreToolUseHookSpecificOutput = create_class("PreToolUseHookSpecificOutput", {
  hookEventName = "PreToolUse",
})

--- PostToolUse hook specific output
-- @table PostToolUseHookSpecificOutput
-- @field hookEventName string Always "PostToolUse"
-- @field additionalContext string|nil Additional context
M.PostToolUseHookSpecificOutput = create_class("PostToolUseHookSpecificOutput", {
  hookEventName = "PostToolUse",
})

--- PostToolUseFailure hook specific output
-- @table PostToolUseFailureHookSpecificOutput
-- @field hookEventName string Always "PostToolUseFailure"
-- @field additionalContext string|nil Additional context
M.PostToolUseFailureHookSpecificOutput = create_class("PostToolUseFailureHookSpecificOutput", {
  hookEventName = "PostToolUseFailure",
})

--- UserPromptSubmit hook specific output
-- @table UserPromptSubmitHookSpecificOutput
-- @field hookEventName string Always "UserPromptSubmit"
-- @field additionalContext string|nil Additional context
M.UserPromptSubmitHookSpecificOutput = create_class("UserPromptSubmitHookSpecificOutput", {
  hookEventName = "UserPromptSubmit",
})

return M
