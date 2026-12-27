# 04 - Testing and Validation

## Existing Test Infrastructure

Before implementing changes:

- Identify test directories, frameworks, test types (unit, integration, E2E, performance), and execution configurations.
- Inspect project scripts, CI configurations, and relevant test conventions.
- Reuse existing test infrastructure and patterns.

## Test Execution Strategy

After modifications:

1. Identify tests relevant to the affected modules.
2. Run the required build or compilation checks when applicable.
3. Execute targeted tests, followed by broader suites when justified by the change's impact.
4. Analyze failures, distinguish pre-existing issues from regressions, and fix issues introduced by the changes.
5. Re-run affected validations after corrections.

**Testing Environment:**

- Identify required external dependencies before execution.
- Prefer mocks, stubs, local environments, and isolated test databases.
- Never modify shared databases, production environments, or external services for testing without explicit authorization.
- Never report skipped or unexecuted tests as passed.
- Clearly report infrastructure limitations or unavailable dependencies.

## Build and Static Validation

- Execute builds or compilation checks when required by the project or affected functionality.
- Use existing project commands and configurations rather than assuming generic commands.
- Run relevant static checks, linters, or type checks when available and applicable.
- Inspect `git status` before validation to understand the working tree.
- Read build and test errors completely before attempting corrections.

## Evidence-Based Reporting

**Never claim tests, builds, or validations passed or failed without actually executing them.**

- Report actual commands executed and their results.
- Distinguish confirmed results from assumptions or unverified behavior.
- Report partial validation accurately, including skipped, unavailable, or unexecuted tests.
- Never claim complete validation when only targeted tests were executed.

## Limitations and Failures

Document relevant validation limitations, including:

- Tests that cannot run and their reasons.
- Insufficient test coverage in affected modules.
- Intermittent or inconsistent failures.
- Unavailable APIs, services, infrastructure, or dependencies.

For each relevant limitation, report its cause, impact, proposed mitigation, and current status.

## Final Review

Before completing a task:

- [ ] Relevant builds and compilation checks completed successfully, when applicable.
- [ ] Relevant tests executed and results verified.
- [ ] Unexecuted tests and validation limitations explicitly documented.
- [ ] Changes reviewed using `git diff`.
- [ ] Expected behavior verified through appropriate tests or inspection.
- [ ] No security constraints violated.
- [ ] Created and modified files identified and summarized.

Consult project documentation and existing implementations when investigating unexpected behavior or test failures.
