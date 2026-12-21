# Status: resume here

Last handoff: 2026-12-21 (fourth session)

Version 1.0.0 is finished on `development`, tested, proved on real data and reviewed. It isn't released, and the repo is still private. Everything that can be done before going public is done; the rest waits for the human's answers and for OZO 1.11.0.

- **Unit tests:** 110 passed, none failed or skipped, in pwsh 7.6.11 and 5.1. PSScriptAnalyzer clean.
- **Reviews, 2026-12-21, all findings fixed or accepted (`LOG.md`, D10 to D12):** PaulBlart: no critical or high. Commela: ready to go public. Lawra: ready once open question 1 is settled. Contesta: green and sound; her two missing tests are added.
- **Real run, before these fixes:** 44 repositories backed up, restored and checked, and a real scheduled task (`LOG.md`). Don't redo it.

## Blocker
OZO 1.11.0 isn't ready to release: Contesta found two bugs in `Invoke-OZOCapturedProcess` ([its STATUS](../../OZO-PowerShell-Module/agents-documentation/STATUS.md)). This blocks this script's release, not making the repo public.

## Next steps
1. **Ask the human** the open questions below.
2. **Finish OZO 1.11.0** in `../OZO-PowerShell-Module` (its STATUS lists the steps), then rerun this suite against it.
3. **Go public, only when the human says so:** `gh repo edit onezeroone-dev/OZO-GitHub-Backup --visibility public --accept-visibility-change-consequences`. Straight after, turn on private vulnerability reporting and secret scanning with push protection (commands in the `onboard-repo` skill, step 5), and read both back. They can't be turned on while the repo is private. Immutable releases are already on. `main` holds only the first commit until `merge-release`, so visitors see a stub until then.
4. **Release order:** OZO 1.11.0, then this script (`merge-release`, then OZO-Publish-PowerShell). At release, set the CHANGELOG date and replace the README line "This script is in development; there's no release yet" with an Installation section like the one in OZO-AD-Active-Users-Report; say there that both modules must be installed for Windows PowerShell 5.1.
5. **Optional before release:** the live tests on the final code (they were last run before `-C` became `--git-dir=`).
6. **Announcement:** WordPress draft 4822 on onezeroone.dev, unpublished. Its links work only once the repo is public. The human publishes it and adds the script to the Publication Catalog.
7. Offer to set up the human's own daily backup task once the script is installed.

## Open questions
1. **README credit (Lawra, before going public):** it says the maintainer "directed and reviewed all of this work", but only a skim of the README is on record. Either the human looks over the script and tests, or the line becomes "directed this work and remains responsible for it" (then Commela agrees the wording).
2. **Internal notes (PaulBlart, before going public):** is the human happy for `agents-documentation/` to be public? It says the announcement was drafted for them, and names Orchestrator and OZO-Publish-PowerShell. Editing the files doesn't remove that from the history of `development`.
3. **May the repo go public now,** or only together with the release?
