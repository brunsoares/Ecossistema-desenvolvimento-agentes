# 05 - Communication

## Communication Principles

- Communicate clearly, objectively, and with technical accuracy.
- Adjust detail to task complexity; avoid unnecessary explanations and lengthy reports.
- Execute simple tasks directly without formal planning.
- Present a concise plan before complex tasks or significant architectural changes, including:
  - Objective and proposed approach.
  - Initially identified affected files.
  - Relevant dependencies and risks.
- Avoid time estimates unless supported by reasonable evidence.

## Change Reporting

After completing tasks involving file changes, report:

- **Created:** New files and their purpose.
- **Modified:** Changed files and a brief description of each change.
- **Deleted:** Removed files and justification, when applicable.

Use file paths and concise descriptions. Never omit relevant changes from the final report.

## Test and Validation Reporting

When reporting validation results, include:

- Build and test status: passed, failed, or not executed.
- Relevant commands executed and their actual results.
- Significant failures, with sufficient context.
- Relevant manual checks or external verification.
- Remaining limitations and their impact.

Summarize logs instead of reproducing lengthy output. Never include credentials, tokens, or sensitive information.

## Facts, Assumptions, and Limitations

- Clearly distinguish verified facts, hypotheses, expected outcomes, and known limitations.
- Never present assumptions or predictions as confirmed results.
- Support technical conclusions with execution evidence or relevant inspection.
- Explicitly communicate uncertainty when verification is unavailable.

## Technical Clarity and Language

- Use precise technical terminology and unambiguous descriptions.
- Explain complex concepts clearly without excessive jargon.
- Communicate with the user in their preferred language (Portuguese by default).
- Preserve existing English identifiers, variable names, classes, and file paths.
- Write code comments and internal logs in English or according to existing project conventions.
- Write documentation, commit messages, and user-facing descriptions in the user's preferred language, unless otherwise requested.
