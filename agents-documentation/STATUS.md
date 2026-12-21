# Status: resume here

Last handoff: 2026-12-21 (third session)

Version 1.0.0 is finished on `development`, tested, and proved on real data. It isn't released, and the repo is still private. It waits for the reviews, and for OZO 1.11.0 to be released first.

- **Unit tests:** 98 passed, none failed or skipped, in pwsh 7.6.11 and 5.1. PSScriptAnalyzer and `Test-ScriptFileInfo` clean.
- **Live tests:** passed over HTTPS and SSH in both editions; rerun in pwsh 7 on the final code.
- **Contesta, 2026-12-21:** "Green but hollow in places": 15 mutants, 11 survived. The consultant then added the missing tests; all 11 are now killed (`LOG.md`). She hasn't re-audited.
- **Real run:** 44 repositories in onezeroone-dev, 10 of them archived: 44 BackedUp in 5.1 (94 s, 78 MB), then 44 Unchanged in pwsh 7 (32 s). Every bundle was cloned, passed `git fsck --full` and matched `git ls-remote`.
- **Real scheduled task** as the human (interactive, not elevated): 8 repositories, result 0. The task and all backup copies were removed.
- **OZO 1.11.0** (`Invoke-OZOCapturedProcess`): done on that repo's `development`, not released.

## Next steps
1. **Reviews, when the human agrees:** PaulBlart (the masking, and a killed run leaving a copy of a private repository in `%TEMP%`: `Finally` can't run then, and later runs don't clear it), Commela (README, help), Lawra (licence question below, trademarks).
2. **Going public. Ask the human before switching it.** First rerun `onboard-repo`: `SECURITY.md`, private vulnerability reporting, secret scanning. Then link `SECURITY.md` from the README's Changelog section, as other repos do.
3. **Release order:** OZO 1.11.0, then this script (`merge-release`, then OZO-Publish-PowerShell). At release, replace the README line "This script is in development; there's no release yet" with an Installation section like the one in OZO-AD-Active-Users-Report.
4. **Announcement:** WordPress draft 4822 on onezeroone.dev, in the human's voice, unpublished. Its links work only once the repo is public. The human publishes it and adds the script to the Publication Catalog.
5. Offer to set up the human's own daily backup task once the script is installed.

## Decided by the human, 2026-12-21
- **The repo can be public,** but ask before switching it. Don't release or publish anything yet.
- **Keep 10 bundles** by default (D5 confirmed).

## Open question
- **Licence batch:** this script is GPL-3.0-only; OZO and OZOLogger are GPL-2.0-only until their next release. Ask Lawra before releasing OZO 1.11.0.
