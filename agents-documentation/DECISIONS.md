# Decisions

All 2026-12-21, by the consultant under the human's "use your best reasoning", unless noted.

- **D1 (the human): GPL-3.0-only, OZO Systems Automation, Windows, scheduled task, Git access already set up.** Private for now: the undoable choice.
- **D2: `gh` lists repositories; Git copies them.** `gh` is needed only for `-Owner`. Calling the API ourselves would mean handling a token, and PowerShell's module logging could write it to the event log. This script never touches one.
- **D3: no JSON configuration file.** A few parameters cover the need, stay visible in the task, and leave no file to protect. `-File` passes `A,B` as one string, so the script splits lists on commas (names can't contain one). Revisit if per-repository settings are ever needed.
- **D4: full bundles, no local mirror cache, and skip unchanged repositories** by comparing `git ls-remote` with the newest bundle's refs. Every bundle restores alone. Cost: a changed repository is downloaded whole.
- **D5: test-restore every new bundle before it counts,** because `git bundle verify` passes damaged ones. Only then remove older ones, keeping 10 distinct versions by default (`-Keep 0` keeps all).
- **D6: the process helper goes in the OZO module,** by `reusable-code.md`: capture with a time limit is general purpose and no module has it. Cost: OZO 1.11.0 must be published before this script.
- **D7: the task runs as the human, not SYSTEM.** SYSTEM has none of their GitHub credentials, so OZOTaskScheduler (which uses SYSTEM) doesn't fit; the README will use `Register-ScheduledTask`.
- **D8: mask everything up to the last `@` in a URL,** not up to the first `@` or `/`, because an unencoded password can hold either. Cost: an address with an `@` later in it is masked too far, which is harmless; GitHub names can't contain one.
- **D9: test helpers were renamed, not suppressed,** to satisfy `PSUseShouldProcessForStateChangingFunctions` (`Add-TestRemote`, `Write-TestListing`, `Initialize-OZOTestCase`).
- **D10: a later run clears what a killed run left in `%TEMP%`** (PaulBlart). Each temporary folder has a lock file beside it, held open for as long as the folder exists, because the destination's lock doesn't cover a run with another destination. A run that writes removes only folders whose lock it can take, and leaves links alone. Rejected: working in the destination (slow and exposed on shares), clearing by age (a run has no longest time), and only documenting it.
- **D11: Git gets `--git-dir=`, not `-C`, for the temporary bare repositories.** `-C` needs Git to find the repository by itself, which `safe.bareRepository=explicit` forbids, and Git has announced that as the default in 3.0 (PaulBlart proved the failure on 2.56.1).
- **D12: accepted, not fixed (PaulBlart, informational):** someone who can write to the destination can stop backups quietly, for example with a bundle cut down to its header, which still looks `Unchanged`. The folder's permissions are the control, and the README sets them.
- **D13 (the human): the README credit says the maintainer "directed this work and remains responsible for it",** not "directed and reviewed all of this work", because it's more accurate. It's the standard for every repo from now on.
- **D14 (the human): `agents-documentation/` and its history may be public as they are.** Nothing in them is sensitive, and removing it would delete history we may need.
- **D15 (the human): the repo goes public together with the release,** not before.
