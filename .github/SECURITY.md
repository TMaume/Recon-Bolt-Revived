# Security Policy

## Supported Versions

Only the latest release of **Recon Bolt Revived** receives security fixes and API compatibility updates.

| Version | Supported |
| :--- | :--- |
| `v2.5` | Yes |
| `< v2.5` | No |

## Authentication & Local Data

- Riot authentication runs directly inside an isolated `WKWebView` against Riot's official sign-in page; credentials are never stored in plaintext or sent outside Riot's servers.
- Backup exports (`.rbbackup`) are encrypted locally before saving.

## Reporting a Vulnerability

Please **do not** open a public GitHub Issue for security vulnerabilities.

Instead, report vulnerabilities privately through [**GitHub Security Advisories**](https://github.com/TMaume/Recon-Bolt-Revived/security/advisories/new) (Private Vulnerability Reporting). You can expect an initial response within a few days.
