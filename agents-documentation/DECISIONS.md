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
