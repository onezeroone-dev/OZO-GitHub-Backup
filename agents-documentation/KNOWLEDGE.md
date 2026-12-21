# Knowledge

**Test command:** no suite yet: **Critical** under the testing standard. It will be `Tests\Invoke-UnitTests.ps1`, as in OZO-Lab-Create-VMs.

General pitfalls are in `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md`; Git bundle behaviour is in `git-workflow.md` there ("Git bundles").

- **Archived repos need no special handling to back up.** `gh repo list <owner>` includes them unless told otherwise (**Verified** 2026-12-21: it listed onezeroone-dev's 8). Archiving makes a repo read-only, so cloning still works (**Inferred**; confirm in the real run).
- **An SSH key can't list repositories;** only GitHub's API can. So listing uses `gh`, and naming repositories exactly needs only Git (D2).
- On the human's machine, `git ls-remote` works without prompting over SSH and HTTPS (`credential.helper` is `manager`), and `gh` is signed in through the keyring (**Verified** 2026-12-21, interactive session; not yet from a scheduled task).
