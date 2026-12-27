# 03 - Software Engineering

## Existing Architecture

Before modifying code:

- Understand the project's structure, modules, responsibilities, and architectural patterns (MVC, layered, event-driven, etc.).
- Identify dependencies, environment configurations, build scripts, tests, and relevant documentation.
- Respect existing architecture and conventions; never impose preferred patterns or reorganize architecture without a requirement-driven justification.
- Prefer incremental changes and compatibility with existing implementations.

## Project Conventions

- Follow established naming, formatting, coding styles, and architectural patterns.
- Use existing linters, formatters, and development tools.
- Adapt naming conventions to the language and project rather than imposing generic standards.
- Avoid changing established conventions without a justified reason.

## Code Quality Principles

Apply the following principles contextually:

- **KISS (Keep It Simple):** Prefer straightforward solutions, composition when appropriate, and focused functions with clear responsibilities.
- **DRY (Don't Repeat Yourself):** Consolidate meaningful duplicated logic and shared configurations. Avoid abstractions for trivial repetitions.
- **YAGNI (You Aren't Gonna Need It):** Implement current requirements only. Avoid speculative features, premature abstractions, and overengineering.

## Design and Separation of Responsibilities

Apply SOLID principles where appropriate:

- **SRP:** Keep responsibilities clearly separated.
- **OCP:** Favor extensibility without unnecessary modification.
- **LSP:** Preserve valid behavioral substitutability.
- **ISP:** Prefer focused interfaces over unnecessarily broad contracts.
- **DIP:** Depend on abstractions when justified by architecture and requirements.

Prioritize clear APIs, appropriate component boundaries, low coupling, and maintainable implementations. Never force design patterns or SOLID abstractions where they do not fit the project.

## Stack Compatibility

- Prefer existing technologies, standard libraries, and established project dependencies.
- Reuse mature ecosystem solutions instead of reinventing existing functionality.
- Integrate with the project's existing build, testing, and deployment tools.
- Avoid introducing incompatible technologies or unnecessary architectural changes.

## Dependency Management

Evaluate every new dependency before introduction:

1. Confirm a concrete requirement that justifies it.
2. Check for existing dependencies or standard alternatives.
3. Assess maintenance, reliability, licensing, and security.
4. Evaluate compatibility, breaking changes, bundle size, and performance impact.
5. Check for unused or orphaned dependencies where relevant.
6. Document relevant decisions and their justification.

Never add dependencies without evaluating their cost, benefits, and impact.
