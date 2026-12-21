# OZO GitHub Backup: build plan 1

Status: **In progress** 2026-12-21. Design by the consultant; the human delegated the choices. Nothing built; section 1 is next.

## 1. OZO module 1.11.0: `Invoke-OZOCapturedProcess`
Runs a program without a window, returns its output, and stops it after a time limit. Put it before `Invoke-OZOProcess` in `OZO.psm1`.

- Parameters: `FilePath` and `Arguments` and `WorkingDirectory` as in `Invoke-OZOProcess` (same positions and folder checks); `Environment` (hashtable; a `$null` value removes the variable); `TimeoutSeconds` (0, the default, means none).
- Returns one object: `ExitCode` (`$null` on time-out), `StandardOutput`, `StandardError`, `TimedOut`. Throws only when the program can't start.
- Read both streams with `ReadToEndAsync` (UTF-8) before waiting, or a full pipe deadlocks. Close standard input so a prompt sees end of file. Wait in short polls so Ctrl+C reaches a `Finally` that stops the whole process tree (`taskkill.exe /T /F` by full System32 path). Bound the wait for the streams too: a grandchild can hold the pipe open.
- Also update: the manifest (version, export list), the psm1 export list, `CHANGELOG.md`, the README function table, `Documentation/Invoke-OZOCapturedProcess.md`, and the four name lists in `Tests/Unit/Module.Tests.ps1`. The files are ASCII with CRLF. Leave the licence alone (STATUS, open questions).
- Tests: exit codes, both streams, more than 64 KB on both at once, UTF-8, time-out stops a grandchild, environment set, emptied and removed, closed input, missing program.

## 2. The script
`ozo-github-backup.ps1`, PowerShell 5.1 and 7, no elevation. Requires OZO 1.11.0 and OZOLogger 1.2.1.

**Parameters:** `-Destination` (required; must exist, so an unmounted drive fails instead of filling the wrong disk), `-Owner`, `-Repository` (exact `owner/name`), `-Include` and `-Exclude` (wildcards on names from `-Owner`), `-ExcludeArchived`, `-ExcludeForks`, `-Protocol` (HTTPS default, or SSH), `-Keep` (10; 0 keeps all), `-TimeoutMinutes` (60, per Git command), `-WhatIf`, `-Confirm`. At least one of `-Owner` and `-Repository`; remove duplicates.

**Checks first:** `git.exe` found (and `gh.exe` with `-Owner`), destination exists, and an exclusive lock file in it, so two runs can't collide and leftover `.partial` files are safe to remove.

**Listing:** `gh repo list <owner> --limit 100000 --json name,nameWithOwner,isArchived,isFork`. Zero repositories is a failure, not a quiet success. Check every name against GitHub's character rules before using it in a path; wrap reserved Windows names (`aux`, `con.x`, a trailing dot) as `~name~`.

**Each repository** (one failure never stops the others):
1. `git ls-remote <url>`. No refs means Empty: keep any older bundles, and warn if there are some.
2. Compare with `git bundle list-heads` of the newest bundle, ignoring `^{}` lines and `refs/pull/*/merge` (GitHub recreates those). Same means Unchanged. An unreadable bundle counts as changed, with a warning.
3. `ShouldProcess`, then `git clone --mirror` into a new GUID-named temp folder.
4. `git bundle create <destination>\<owner>\<name>\<name>_<yyyyMMddTHHmmssZ>.bundle.partial --all`.
5. Test restore: `git clone --mirror` from the `.partial` file, and compare its refs with the mirror's. Then rename it.
6. Remove bundles beyond `-Keep`, matching only this script's exact name pattern.
7. Warn if `.gitattributes` uses `filter=lfs`: a bundle holds LFS pointers, not the files. Always remove the temp folder.

**Never prompt:** `GIT_TERMINAL_PROMPT=0`, `GCM_INTERACTIVE=never`, `GH_PROMPT_DISABLED=1`; `GIT_ASKPASS` empty unless already set; `GIT_SSH_COMMAND="ssh -o BatchMode=yes"` unless the environment or `core.sshCommand` sets one. Remove inherited `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE` and `GIT_OBJECT_DIRECTORY`. Mask `user:secret@` in any URL before logging Git's errors.

**Output:** one `OZOGitHubBackupResult` per repository: Repository, Archived, Status (BackedUp, Unchanged, Empty, Declined, Failed), BundlePath, BundleBytes, Removed, Messages. A failed listing is a Failed result for `owner/*`. Exit 1 on any failure, otherwise 0.

## 3. Tests
- Real Git, no network: `GIT_CONFIG_GLOBAL` points at a test file that maps the GitHub HTTPS and SSH URLs to bare repos in TestDrive (`url.<base>.insteadOf`), with `protocol.allow=never` and `protocol.file.allow=always` as the guard. Fake `gh`. Names like `ozotest-zz-*`.
- Cover: each status, archived repos, a damaged bundle, refs that differ only in case, a default-branch change, retention that leaves other files alone, the lock, one failure among several, `-WhatIf` writing nothing, comma-joined lists and exit codes through `-File` in both editions.
- Opt-in live test against GitHub that fails, not skips, when a requirement is missing.

## 4. README
House sections, plus: setting up GitHub access (`gh auth login`, HTTPS or SSH, a first run as the task's account); the task (`Register-ScheduledTask` as the user; "only when signed in" is simplest because S4U can't reach saved credentials); restoring (`git clone x.bundle`; to push to a new repository, push only `refs/heads/*` and `refs/tags/*`, since GitHub refuses `refs/pull/*`); protecting the folder, because bundles hold private code. Known limitations: issues, pull request discussions, releases, wikis, settings and LFS files aren't included; an organization that requires SSO hides private repositories from an unauthorized token without an error; Unchanged doesn't recheck an old bundle.
