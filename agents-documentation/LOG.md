# Session log

Newest first.

## 2026-12-21 (sixth session: public and released)

Agents: the consultant.
- README: Installation section (install in Windows PowerShell 5.1 for the task). Repo made public (D15); private vulnerability reporting, secret scanning and push protection turned on and read back; immutable releases already on.
- Final runs: unit 110/110 in pwsh 7 and 5.1; live 5/5 in both (first live run since `--git-dir=`, D11).
- PR #1 squash-merged as `ae4ab0d`; release v1.0.0 at that commit: https://github.com/onezeroone-dev/OZO-GitHub-Backup/releases/tag/v1.0.0. `development` rebuilt from `main`.
- `-VerifyOnly` on the Gallery copy: Verified. The human installed it for all users; the consultant registered the human's task (07:00 daily, `-Owner "onezeroone-dev,alievertz"`, OneDrive destination); first run `0x0`, 47 bundles, 78 MB. Post 4822 published by the human.

## 2026-12-21 (fifth session)

Agents: the consultant (Pshelly, Contesta and PaulBlart worked in OZO-PowerShell-Module).
- Reran the unit suite against the fixed OZO 1.11.0 working copy (job object, 5.1 input encoding): 110 passed, 0 failed, 0 skipped in pwsh 7 and 5.1; PSScriptAnalyzer 0. No change to this repo's code.

## 2026-12-21 (fourth session: reviews and fixes)
- Agents: the consultant; PaulBlart, Commela, Lawra (reviews); Contesta (audit).
- **PaulBlart:** no critical or high. Medium: the example destination was open to every local account (README now sets permissions, proved on `C:\`). Low, all fixed with tests that failed on the old code: leftover copies in `%TEMP%` (D10), a pasted password logged by the name checks, `-C` with bare repositories (D11). Accepted: D12.
- **Commela:** two must-fix (Git's own SSH can't use the Windows agent; the task needs the modules in 5.1) and all should-fix items applied, except the CHANGELOG date, which a test reads and `merge-release` sets.
- **Lawra:** licence, names, GitHub's terms and history pass. Added personal data, permission to copy, "not your only backup" and the Git trademark sentence.
- Added `SECURITY.md`. Commela, second look: ready to go public.
- **Contesta** (107 passed in both; pwsh 7 mutants): "green and sound for what it checks, with gaps"; no fault in the clean-up. Killed: R01 lock not checked, R02 links not skipped, R03 prefix only, R07 lock shared, R09 no `-Force`, R10 no masking, R14 LFS check with `-C`. Survived, then killed by her two tests, now added: R04 and R05 loose name pattern, R08 lock released early, R11 wrong lock name, R12 wrong folder format. Accepted: R06 (`-WhatIf` is inherited), R13 (tiny window).
- Suite afterwards: 110 passed in 7 and 5.1.

## 2026-12-21 (third session: tests, README, real run)
- Agents: the consultant; Contesta (audit).
- The 46 failures came from the test support and the missing README; the script needed no change. Wrote the README and live tests; ran the real backup, the restores and a scheduled task; drafted the announcement (4822).
- **Contesta's mutants** (pwsh 7, on 81 tests). Killed: M01 proof comparison removed, M07 listing failure not counted, M09 `ls-remote` failure ignored, M13 temporary folder kept. Survived: M02 proof ignores hashes, M03 retention before proof, M04 name pattern without `^`, M05 sorted by file time, M06 unexpected error exits 0, M08 exit code ignored when there was output, M10 no time-out passed, M11 time-out seen only for downloads, M12 shortened before masking, M14 failed removal not reported, M15 shared lock. That is 4 and 11 by her table; her summary said 5 and 10.
- The consultant fixed the credential masking she found (D8), added 17 tests, and reran the 11 survivors plus the old masking: all 12 killed; control 98 passed.

## 2026-12-21 (second session: OZO 1.11.0, first draft)
- Agents: the consultant.
- Built `Invoke-OZOCapturedProcess` in OZO 1.11.0; wrote the script and tests. The only test run gave 35 passed, 46 failed. Stopped at the token limit.

## 2026-12-21 (onboarding and design)
- Agents: the consultant.
- Created the private repo, onboarded it, probed Git bundles and wrote the build plan. No code; stopped at the token limit.
