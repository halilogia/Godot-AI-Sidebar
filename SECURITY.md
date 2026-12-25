# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :--- |
| 3.2.x | Yes |
| < 3.2 | No |

## Reporting a Vulnerability

Please **do not open a public issue** for security vulnerabilities.

Report privately through GitHub Security Advisories:

<https://github.com/halilogia/Godot-AI-Sidebar/security/advisories/new>

Include the affected version or commit, steps to reproduce, impact, and any suggested fix. You can expect an initial acknowledgment within a few days; please allow time for a fix and coordinated disclosure before publishing details.

## Scope

Godot AI Sidebar is an editor plugin that talks to local AI providers and a local bridge. Relevant reports include:

- exposing the local bridge or SSE server beyond loopback or bypassing its request validation,
- path traversal or unintended file writes/reads through editor tools or script edits,
- command or code execution outside the user-approved tool flow,
- API key or token leakage through settings, logs, diagnostics, or release archives,
- supply-chain issues in the published release ZIP or bundled skills.

General bugs and feature requests belong in the public issue tracker.
