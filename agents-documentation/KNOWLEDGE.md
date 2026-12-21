# Knowledge

**Test commands,** from the repo root (about 90 seconds each; needs `../OZO-PowerShell-Module`; send the output to a file and grep it):
- `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
- From Git Bash: `env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`
- Only when asked for: `Tests\Invoke-LiveTests.ps1`, the same two ways. It reads from GitHub.

General pitfalls are in `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md`; Git bundle behaviour is in `git-workflow.md` there ("Git bundles").

- **Archived repos need no special handling to back up.** `gh repo list <owner>` includes them unless told otherwise and cloning them works (**Verified** 2026-12-21: 10 archived repositories in the real run).
- **An SSH key can't list repositories;** only GitHub's API can. So listing uses `gh`, and naming repositories exactly needs only Git (D2).
- On the human's machine, `git ls-remote` works without prompting over SSH and HTTPS (`credential.helper` is `manager`), and `gh` is signed in through the keyring (**Verified** 2026-12-21, in an interactive session and, for HTTPS and `gh`, from a scheduled task that runs only while they are signed in).
- **The stand-in `git.exe` can misbehave on request:** `OZO_TEST_GIT_MODE` is `damage`, `droptag`, `moveref`, `lsfail`, `hang` or `checklock` (`Tests/Support/OZOGitHubTestSupport.ps1`).
- **Classes loaded by dot-sourcing the script in a test can't be passed to each other's constructors** ("Cannot convert the "OZOGitHubTools" value of type "OZOGitHubTools""): **Verified** 2026-12-21; the cause wasn't traced. The clean-up test passes `$null` instead.
