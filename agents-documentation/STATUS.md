# Status: resume here

Last handoff: 2026-12-21 (fifth session: suite rerun against the fixed OZO 1.11.0)

Version 1.0.0 is finished on `development`, tested, proved on real data and reviewed. It isn't released, and the repo is still private. Everything that can be done before going public is done. OZO 1.11.0 is fixed and ready to release, waiting only for the human's approval.

- **Unit tests:** 110 passed, none failed or skipped, in pwsh 7.6.11 and 5.1, rerun 2026-12-21 by the consultant against the fixed OZO 1.11.0 working copy (both exit 0). PSScriptAnalyzer clean.
- **Reviews, 2026-12-21, all findings fixed or accepted (`LOG.md`, D10 to D12):** PaulBlart: no critical or high. Commela: ready to go public. Lawra: ready (her credit wording question is settled, D13). Contesta: green and sound; her two missing tests are added.
- **Real run, before these fixes:** 44 repositories backed up, restored and checked, and a real scheduled task (`LOG.md`). Don't redo it.

## Blocker
OZO 1.11.0 must be released first; it's ready and waits for the human's approval ([its STATUS](../../OZO-PowerShell-Module/agents-documentation/STATUS.md)). This blocks this script's release, not making the repo public.

## Next steps
1. **Release OZO 1.11.0** (`../OZO-PowerShell-Module`, its STATUS step 1, after the human approves). Its fixes are already tested with this suite.
2. **Go public together with the release (D15), after asking the human:** `gh repo edit onezeroone-dev/OZO-GitHub-Backup --visibility public --accept-visibility-change-consequences`. Straight after, turn on private vulnerability reporting and secret scanning with push protection (commands in the `onboard-repo` skill, step 5), and read both back. They can't be turned on while the repo is private. Immutable releases are already on. `main` holds only the first commit until `merge-release`, so visitors see a stub until then.
3. **Release order:** OZO 1.11.0, then this script (`merge-release`, then OZO-Publish-PowerShell). At release, set the CHANGELOG date and replace the README line "This script is in development; there's no release yet" with an Installation section like the one in OZO-AD-Active-Users-Report; say there that both modules must be installed for Windows PowerShell 5.1.
4. **Optional before release:** the live tests on the final code (they were last run before `-C` became `--git-dir=`).
5. **Announcement:** WordPress draft 4822 on onezeroone.dev, unpublished. Its links work only once the repo is public. The human publishes it and adds the script to the Publication Catalog.
6. Offer to set up the human's own daily backup task once the script is installed.

## Open questions
None. Answered by the human, 2026-12-21: D13 to D15.
