# Status: resume here

Last handoff: 2026-12-21

The repo is created (private) and onboarded; the design is finished and probed. **No script code or tests exist yet.** The first session stopped at the token limit before writing code. The human asked for independent work: best reasoning, best practices, fix now rather than later.

## Blocker
None for building. Running from Gallery modules will need OZO 1.11.0 published first (step 1).

## Next steps
1. **OZO module:** in `~/Git/Orchestrator/OZO-PowerShell-Module` on `development` (clean, level with origin; nothing changed there yet), add `Invoke-OZOCapturedProcess` as version 1.11.0. Contract and the list of files to touch: plan, section 1.
2. **Script:** write `ozo-github-backup.ps1` from the plan, section 2, following `claude/knowledge/powershell-new-script.md`.
3. **Tests:** plan, section 3, in 5.1 and 7. PSScriptAnalyzer clean.
4. **README, CHANGELOG, `PSScriptAnalyzerSettings.psd1`:** plan, section 4.
5. **Real run:** back up a few onezeroone-dev repos, archived ones included, to a scratch folder; restore one bundle; then a real scheduled task running as the human.
6. Contesta audits the suite (standing practice). Suggest PaulBlart, Commela and Lawra before it goes public.
7. Handoff, tracker row, commit and push both repos and Orchestrator.

## Done but unverified
Nothing.

## Open questions for the human
- Public or private? Created private because that can be undone. Going public adds `SECURITY.md`, private vulnerability reporting and secret scanning (rerun `onboard-repo`).
- **Licence batch:** this script is GPL-3.0-only, but the OZO and OZOLogger modules it will require are GPL-2.0-only until their next release, and the house rule switches a module and the scripts that require it together. Releasing OZO 1.11.0 therefore raises that switch. Ask Lawra before releasing.
- Default of 10 kept bundles per repository (D5): agree?
