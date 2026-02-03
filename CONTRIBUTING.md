# Contributing to Claude Agent SDK for Lua

Thank you for your interest in contributing! This guide will help you get started.

## Development Setup

### Prerequisites

1. **Neovim 0.9+** (recommended for development)
2. **Lua 5.1+** or **LuaJIT** for standalone testing
3. **Claude Code CLI** for integration testing:
   ```bash
   npm install -g @anthropic-ai/claude-code
   ```
4. **Busted** for unit tests:
   ```bash
   luarocks install busted
   ```

### Clone and Setup

```bash
git clone https://github.com/afsharalex/claude-agent-sdk-lua.git
cd claude-agent-sdk-lua

# Verify tests pass
busted spec/unit/
```

## Project Structure

```
claude-agent-sdk-lua/
├── lua/claude_agent_sdk/    # Source code
│   ├── init.lua             # Public API
│   ├── types.lua            # Type definitions
│   ├── errors.lua           # Error classes
│   ├── query.lua            # One-shot query
│   ├── client.lua           # Interactive client
│   ├── tool.lua             # MCP tools
│   └── _internal/           # Internal modules
├── spec/unit/               # Unit tests
├── examples/                # Usage examples
├── docs/                    # Documentation
│   └── guides/              # How-to guides
├── README.md
├── ARCHITECTURE.md
├── CONTRIBUTING.md
└── CLAUDE.md                # Claude Code instructions
```

## Code Style

### Formatting

- 2-space indentation
- No trailing whitespace
- Single blank line between functions
- Maximum line length: 100 characters

### Naming Conventions

```lua
-- Modules/Classes: PascalCase
local ClaudeSDKClient = {}

-- Functions/Methods: snake_case
function ClaudeSDKClient:get_server_info()

-- Local variables: snake_case
local my_variable = "value"

-- Constants: SCREAMING_SNAKE_CASE
local MAX_RETRIES = 3

-- Private functions: prefix with underscore
local function _internal_helper()
```

### Documentation

Use LuaDoc-style comments:

```lua
--- Short description of the function.
-- Longer description if needed.
-- @param name string The name parameter
-- @param opts table|nil Optional configuration
-- @return string The result
-- @usage
-- local result = my_function("test", { debug = true })
function M.my_function(name, opts)
  -- implementation
end
```

## Testing

### Running Tests

```bash
# All unit tests
busted spec/unit/

# Specific test file
busted spec/unit/types_spec.lua

# With verbose output
busted -v spec/unit/

# With coverage (requires luacov)
busted --coverage spec/unit/
```

### Writing Tests

Tests use the [busted](https://lunarmodules.github.io/busted/) framework:

```lua
describe("module_name", function()
  describe("function_name", function()
    it("should do something", function()
      local result = module.function_name("input")
      assert.are.equal("expected", result)
    end)

    it("should handle errors", function()
      assert.has_error(function()
        module.function_name(nil)
      end)
    end)
  end)
end)
```

### Test Coverage Goals

- Maintain 75%+ code coverage
- All public API functions should have tests
- Edge cases and error conditions should be tested

## Making Changes

### Workflow

1. **Fork** the repository
2. **Create a branch** for your feature/fix:
   ```bash
   git checkout -b feature/my-feature
   ```
3. **Make changes** with tests
4. **Run tests** to verify:
   ```bash
   busted spec/unit/
   ```
5. **Commit** with clear messages:
   ```bash
   git commit -m "Add feature: description"
   ```
6. **Push** and create a Pull Request

### Commit Messages

Follow conventional commits:

```
type: short description

Longer description if needed.

- Bullet points for details
- Another point
```

Types:
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation only
- `test`: Adding tests
- `refactor`: Code change that doesn't fix/add
- `chore`: Maintenance tasks

### Pull Request Guidelines

1. **Title**: Clear, descriptive summary
2. **Description**: Explain what and why
3. **Tests**: Include tests for new functionality
4. **Documentation**: Update docs if needed
5. **Size**: Keep PRs focused and reviewable

## Adding New Features

### Checklist

- [ ] Implementation in appropriate module
- [ ] Type definitions if new types
- [ ] Error handling
- [ ] Unit tests
- [ ] Documentation in code
- [ ] Update API reference if public
- [ ] Example if complex feature
- [ ] Update CLAUDE.md if affects project structure

### Example: Adding a New Type

1. Define in `types.lua`:
   ```lua
   M.NewType = create_class("NewType", {
     field1 = nil,
     field2 = function() return {} end,
   })
   ```

2. Export in `init.lua`:
   ```lua
   M.NewType = types.NewType
   ```

3. Add tests in `spec/unit/types_spec.lua`:
   ```lua
   describe("NewType", function()
     it("should create with defaults", function()
       local obj = types.NewType.new()
       assert.is_nil(obj.field1)
       assert.are.same({}, obj.field2)
     end)
   end)
   ```

4. Document in `docs/reference.md`

## Reporting Issues

### Bug Reports

Include:
- Lua/Neovim version
- SDK version
- Steps to reproduce
- Expected vs actual behavior
- Error messages if any

### Feature Requests

Include:
- Use case description
- Proposed API (if any)
- Relation to Python SDK (if applicable)

## Getting Help

- Open an issue for questions
- Check existing issues and docs first
- Reference the [Architecture](ARCHITECTURE.md) for internals

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
