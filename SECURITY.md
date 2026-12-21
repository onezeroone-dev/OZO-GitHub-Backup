# Security policy

## Supported versions
Only the latest release of OZO GitHub Backup gets security fixes.

## Reporting a vulnerability
Please report security problems privately, not in a public issue:

- **Preferred:** use GitHub's private vulnerability reporting: on this repository's **Security** tab, select **Report a vulnerability**.
- **Or by email:** alievertz@onezeroone.dev.

Say which release you used, what you found and how to reproduce it. This is a one-person project maintained in spare time: reports are read and answered as soon as possible, but there's no guaranteed response time, and fixes come with no warranty (see [License](README.md#license)).

## Setting it up safely
- The bundles are unencrypted copies of your repositories, private ones included. Only accounts you trust should be able to read or change the destination folder; see [Setting up access to GitHub](README.md#setting-up-access-to-github) for a command that does this.
- Run the script as your own account, not elevated and not as SYSTEM.
- Never put a password or token in a parameter or an address. Sign in with `gh` or Git instead.
- A secret that you remove from GitHub stays in the older bundles, so revoke it as well.
