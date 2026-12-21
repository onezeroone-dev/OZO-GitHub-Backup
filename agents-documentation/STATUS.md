# Status: resume here

Last handoff: 2026-12-21 (second session, stopped at the token limit)

- **OZO 1.11.0** (`Invoke-OZOCapturedProcess`): done, pushed to `development`, not released. Suite: pwsh 794 passed, 4 skipped; 5.1 795 passed, 3 skipped. It reads in chunks, not `ReadToEndAsync`, so a time-out keeps partial output.
- **Script** `ozo-github-backup.ps1`: written, **never run successfully yet; unverified**.
- **Tests** in `Tests/`: written. The only run (pwsh) gave 35 passed, 46 failed. Causes seen: an empty `GIT_DIR` left by the test support (fixed since, **not rerun**), and the README lacking the parameters. More failures may be hidden behind the first.

## Next steps
1. `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`, fix, then the same in 5.1 (`env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`). Send output to a file and grep it.
2. PSScriptAnalyzer clean, here and in the OZO module (its result wasn't checked). Then `Test-ScriptFileInfo`.
3. README (plan, section 4; a test wants every parameter name in backticks). Put the test command in README and KNOWLEDGE.
4. Opt-in live test (plan, section 3): not written.
5. Real run on onezeroone-dev (45 repositories, 10 archived) to a scratch folder with the development OZO module; run again and expect Unchanged; restore one bundle; then a real scheduled task as the human.
6. **Announcement post** (the human asked, 2026-12-21): draft it directly on onezeroone.dev as an unpublished WordPress draft, no local copy, **in the human's voice** (`onezeroone-wordpress.md`, `onezeroone-voice.md`), like the other release announcements there. They'll add it to the *Publications* page. Do it after step 5.
7. Contesta audits; suggest PaulBlart, Commela and Lawra before it goes public. Tracker row.

## Decided by the human, 2026-12-21
- **The repo can be public.** Still private: it needs `SECURITY.md`, private vulnerability reporting and secret scanning first (rerun `onboard-repo`).
- **Keep 10 bundles** by default (D5 confirmed).
- Don't release or publish anything yet.

## Open question
- **Licence batch:** this script is GPL-3.0-only; OZO and OZOLogger are GPL-2.0-only until their next release. Ask Lawra before releasing OZO 1.11.0.

Scratch files to delete: `C:\Users\aliev\ozo-scratch`.
