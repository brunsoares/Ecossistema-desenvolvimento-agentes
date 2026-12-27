---
name: documentation
description: Create, update, and maintain technical documentation. Use when documenting code, APIs, architecture, configuration, setup procedures, or project workflows, and when existing documentation needs to be reviewed or corrected.
---

# Documentation

## Purpose

Create and maintain accurate, clear, and useful technical documentation that helps developers understand, configure, use, and maintain a software project.

Documentation must reflect the actual implementation and existing project conventions.

## Workflow

### 1. Analyze the Project

- Identify the project's documentation structure and existing documentation files.
- Understand the project's language, frameworks, architecture, and technologies.
- Inspect relevant source code, configuration files, and scripts.
- Identify the intended audience and purpose of the documentation.
- Follow existing formats, naming conventions, and organizational patterns.
- Prefer updating existing documentation over creating redundant files.

### 2. Identify Documentation Requirements

Determine what needs to be documented.

Consider:

- Project overview and responsibilities.
- Installation and environment setup.
- Configuration and environment variables.
- Application execution and development workflows.
- APIs, endpoints, and integrations.
- Architecture and important design decisions.
- Data models and database interactions.
- Testing and validation procedures.
- Deployment and operational procedures.
- Important limitations and known constraints.

Only document topics relevant to the requested scope.

### 3. Create or Update Documentation

- Use clear, direct, and technically accurate language.
- Organize content with meaningful headings and sections.
- Include practical examples when they improve understanding.
- Use code blocks for commands, configuration, and code examples.
- Explain prerequisites and relevant dependencies.
- Provide enough context for another developer to follow the instructions.
- Maintain consistency with the project's existing documentation.
- Avoid unnecessary repetition and excessive detail.

### 4. Validate Accuracy

Before completing the documentation:

- Verify technical statements against the actual implementation.
- Check commands, paths, filenames, and configuration references.
- Confirm that examples reflect the current project.
- Verify links and references when possible.
- Ensure documented procedures do not contradict existing scripts or workflows.
- Identify information that could not be verified.
- Do not invent features, configurations, behaviors, or implementation details.

### 5. Review Documentation Quality

Evaluate whether the documentation is:

- Accurate and consistent with the implementation.
- Clear and understandable.
- Properly organized and easy to navigate.
- Complete enough for its intended purpose.
- Free of obsolete or contradictory information.
- Consistent with the project's existing standards.

## Constraints

- Follow all applicable global Rules.
- Respect the project's existing documentation structure and conventions.
- Do not modify application code merely to support documentation.
- Do not document assumptions as established facts.
- Do not expose credentials, secrets, tokens, or sensitive configuration values.
- Use placeholders for sensitive values in examples.
- Avoid creating redundant documentation files.
- Do not expand documentation beyond the requested scope without a clear reason.

## Expected Output

When creating or updating documentation, report:

### Summary
Describe what was documented or changed.

### Files
List the documentation files created or modified.

### Coverage
Summarize the topics and procedures covered.

### Validation
Report what was checked, including commands, paths, examples, and references when applicable.

### Limitations
Identify any information that could not be verified or requires confirmation.