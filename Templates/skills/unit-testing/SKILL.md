---
name: unit-testing
description: Create, execute, analyze, and maintain automated tests. Use when implementing tests, improving test coverage, investigating test failures, or validating code changes through the project's existing testing infrastructure.
---

# Unit Testing

## Purpose

Provide a consistent workflow for creating, executing, and analyzing automated tests across different technologies and projects.

This skill complements the global engineering and testing rules. Do not duplicate or override their principles.

## Workflow

### 1. Analyze the Project

Before creating or modifying tests:

- Identify the programming language and technology stack.
- Locate the existing test directories and files.
- Identify the testing framework, libraries, and execution commands.
- Inspect existing tests to understand project conventions.
- Identify relevant application components and their dependencies.
- Check whether the project already has tests covering the requested functionality.

Never assume a particular framework, directory structure, or testing tool.

### 2. Define Test Scenarios

Determine which scenarios need coverage based on the requested changes.

Consider:

- Expected behavior.
- Normal execution paths.
- Boundary conditions.
- Invalid inputs.
- Error handling.
- Relevant edge cases.
- Regression risks.

Prioritize meaningful scenarios rather than maximizing test quantity.

### 3. Implement Tests

When creating or modifying tests:

- Follow the project's existing testing conventions.
- Use the testing framework already adopted by the project.
- Keep tests focused and independently understandable.
- Use existing fixtures, factories, mocks, and utilities when appropriate.
- Avoid unnecessary dependencies.
- Avoid testing implementation details when observable behavior is sufficient.
- Keep test changes within the scope of the requested task.

Do not introduce a new testing framework without a clear justification.

### 4. Execute Tests

After implementing tests:

1. Identify the appropriate test execution command.
2. Execute the most relevant tests first.
3. Analyze failures and their underlying causes.
4. Run related tests when necessary.
5. Execute the broader test suite when appropriate and feasible.

Do not assume that successful test creation means successful validation.

### 5. Investigate Failures

When a test fails:

- Read the complete error output.
- Identify whether the failure originates from the test, application code, environment, or existing project configuration.
- Determine whether the failure was introduced by the current changes.
- Investigate before modifying application code or test expectations.
- Never remove or weaken a valid test simply to obtain a passing result.

If the failure cannot be resolved within the task scope, report it clearly.

### 6. Validate Results

Before concluding:

- Confirm which tests were executed.
- Verify their actual results.
- Identify tests that were not executed.
- Report unresolved failures and relevant limitations.
- Distinguish verified results from assumptions.

Never claim that tests passed without execution evidence.

## Constraints

- Follow all applicable global Rules.
- Respect existing project architecture and conventions.
- Do not modify production code solely to make tests pass without understanding the underlying problem.
- Do not change test configuration unnecessarily.
- Do not introduce unrelated changes.
- Do not conceal failures or skip relevant validation without justification.

## Expected Output

When reporting completed testing work, provide:

- Summary of test scenarios created or modified.
- Testing framework and commands used.
- Execution results.
- Failures or unresolved issues.
- Relevant limitations or tests not executed.