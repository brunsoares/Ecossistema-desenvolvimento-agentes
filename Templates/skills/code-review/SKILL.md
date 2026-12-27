---
name: code-review
description: Review code changes to identify defects, regressions, security risks, and maintainability issues. Use when reviewing pull requests, evaluating code modifications, or checking implementation quality before changes are merged.
---

# Code Review

## Purpose

Perform systematic code reviews to identify relevant problems in code changes, assess their impact, and provide clear, actionable findings.

The review must prioritize correctness, reliability, security, and consistency with the existing project.

## Workflow

### 1. Understand the Changes

- Inspect the current changes before reviewing.
- Identify modified files and understand the scope of the implementation.
- Read the task description, requirements, or expected behavior when available.
- Examine surrounding code when necessary to understand dependencies and execution flow.
- Identify the project's language, framework, architecture, and existing conventions.
- Focus on the actual changes while considering their impact on the wider system.

### 2. Review Correctness

Evaluate whether the implementation behaves as expected.

Consider:

- Incorrect logic or unexpected behavior.
- Missing conditions or incomplete implementations.
- Incorrect handling of null, empty, or invalid values.
- Boundary conditions and edge cases.
- Incorrect assumptions about data or execution order.
- Resource management and potential reliability problems.
- Compatibility with existing functionality and interfaces.

### 3. Review Security and Reliability

Evaluate potential risks introduced by the changes.

Consider:

- Input validation and data handling.
- Authentication and authorization boundaries.
- Exposure of sensitive information.
- Injection risks and unsafe operations.
- Exception handling and failure scenarios.
- Concurrency and state consistency when relevant.
- Insecure configurations or dependencies introduced by the changes.

### 4. Review Maintainability

Evaluate whether the implementation is consistent with the existing project.

Consider:

- Consistency with established coding conventions.
- Unnecessary complexity or duplication.
- Separation of responsibilities.
- Appropriate use of existing abstractions.
- Unnecessary dependencies or configuration changes.
- Readability and clarity of the implementation.
- Potential impact on existing architecture and integrations.

Do not treat subjective stylistic preferences as defects when the implementation follows established project conventions.

### 5. Review Tests and Documentation

- Check whether the changes include appropriate test coverage.
- Identify important scenarios that are not covered.
- Verify whether existing tests may be affected.
- Check whether documentation or configuration updates are necessary.
- Do not assume tests pass without execution evidence.
- Do not modify tests or implementation during the review unless explicitly requested.

### 6. Validate Findings

Before reporting an issue:

- Confirm that the finding is related to the reviewed changes.
- Verify the relevant code and execution context.
- Distinguish confirmed defects from potential risks or uncertainties.
- Avoid speculative findings without supporting evidence.
- Check whether the issue is already handled elsewhere in the project.
- Prefer specific, actionable findings over generic recommendations.

### 7. Classify Findings

Use the following severity levels:

- **Critical:** Severe problems that can compromise security, cause major data loss, or make essential functionality unusable.
- **High:** Significant defects that affect important functionality, security, or system reliability.
- **Medium:** Problems that affect specific scenarios or introduce meaningful maintainability or reliability risks.
- **Low:** Minor issues with limited impact, including small improvements that are relevant to the reviewed changes.

Do not exaggerate severity. Explain the actual impact of each finding.

## Constraints

- Follow the project's existing conventions and architecture.
- Follow all applicable global Rules.
- Do not modify source code during a review unless explicitly requested.
- Do not create commits, branches, or pull requests.
- Do not execute unrelated operational scripts.
- Do not report hypothetical problems as confirmed defects.
- Do not expand the review beyond the requested scope without a clear reason.
- Do not claim that code is safe or correct merely because no issues were identified.

## Expected Output

Present the review in a structured format:

### Summary
Briefly describe the reviewed changes and the overall assessment.

### Findings
For each finding, provide:

- **Severity:** Critical, High, Medium, or Low.
- **Location:** File and line number, when available.
- **Problem:** What was identified.
- **Impact:** Why it matters and under which conditions it occurs.
- **Recommendation:** A concrete way to address the problem.

If no relevant findings are identified, state that explicitly.

### Validation
Report:

- Files and changes reviewed.
- Tests or validation commands executed, if any.
- Validation results.
- Limitations or areas that could not be verified.