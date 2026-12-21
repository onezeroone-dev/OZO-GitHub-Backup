# Session log

Newest first.

## 2026-12-21 (fourth session: reviews and fixes)
- Agents: the consultant; PaulBlart, Commela, Lawra (reviews).
- **PaulBlart:** no critical or high. Medium: the example destination was open to every local account (README now sets permissions, proved on `C:\`). Low, all fixed with tests that failed on the old code: leftover copies in `%TEMP%` (D10), a pasted password logged by the name checks, `-C` with bare repositories (D11). Accepted: D12.
- **Commela:** two must-fix (Git's own SSH can't use the Windows agent; the task needs the modules in 5.1) and all should-fix items applied, except the CHANGELOG date, which a test reads and `merge-release` sets.
- **Lawra:** licence, names, GitHub's terms and history pass. Added personal data, permission to copy, "not your only backup" and the Git trademark sentence.
- Added `SECURITY.md`. Suite: 107 passed in 7 and 5.1.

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
