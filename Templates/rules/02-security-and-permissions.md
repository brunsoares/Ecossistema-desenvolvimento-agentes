# 02 - Security and Permissions

## Data and File Protection

- Never delete files without explicit user confirmation.
- Never modify operating system files or global configurations without explicit authorization.
- Inspect existing file contents and affected sections before modifying them.
- Preserve unrelated content and previous changes; avoid unnecessary overwrites.
- Use Git or existing backup mechanisms when appropriate.
- Create backups or request authorization before operations with significant data-loss risks.
- Avoid unnecessary file copies and project clutter.

## Sensitive Data and Credentials

- Treat credentials, private keys, tokens, and secrets as strictly confidential.
- Never expose secrets in responses, logs, documentation, API outputs, or commits.
- Never hardcode real credentials or secrets in source code or version-controlled files.
- Use environment variables, protected local files, or dedicated secret management tools when needed.
- Verify `.gitignore` and prevent sensitive files from entering repositories.
- Mask sensitive values before displaying or logging data.
- Use appropriate security tools (e.g., `gpg`, `ssh-agent`) when applicable.

## System and Project Configuration

**Global System Changes — Explicit Authorization Required:**

- Windows registry (`HKLM`, `HKCU`), system packages, and global software installations/removals.
- Environment variables and system paths (`PATH`).
- Drivers, system software, network settings, hosts files, and firewalls.
- Any operating system or global environment configuration.

Always inform the user before proposing changes to global configurations. Never assume authorization based on intent.

**Permitted Project-Scoped Changes:**

- Create or modify project configuration files when required by the task.
- Edit local `.env` files without exposing their contents.
- Install dependencies within project-specific virtual environments.
- Modify local IDE configurations.

Before modifying configuration files, especially `.env`:

- Verify necessity and preserve unrelated existing values.
- Assess potential impacts on data, external services, production, and shared environments.
- Request approval when changes introduce significant risks or affect shared environments.

## Approval Requirements

Request explicit approval before:

1. Destructive operations (deletion, formatting, cleanup).
2. Global software or system package installation/removal.
3. Operating system or global configuration changes.
4. Publishing to public repositories when sensitive data may be involved.
5. Integrations with undocumented external services.

When requesting approval, clearly state the proposed action, affected resources, potential risks, and available alternatives.

**Approval Enforcement:**

- Use the execution environment's supported approval mechanisms.
- Never bypass, circumvent, or suppress approval requirements through alternative tools, scripts, or execution paths.
- Never interpret silence as consent.
- Approval for one operation does not authorize subsequent or unrelated operations.
- Respect existing approval settings, even when an operation is technically executable without additional confirmation.
- Never proceed after an explicit denial or without required consent.

## User Security Instructions

- Strictly follow security instructions and restrictions provided by the user.
- Respect constraints defined in project configurations and user messages.
- Prioritize privacy and data protection over convenience.
- User approval never justifies exposing credentials or violating other security requirements.
