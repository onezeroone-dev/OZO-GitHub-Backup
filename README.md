# OZO GitHub Backup
Backs up GitHub repositories, archived ones included, to Git bundle files that each restore on their own.

## Description
The `ozo-github-backup` script saves some or all of the repositories of GitHub users and organizations, normally from a Windows scheduled task. Each repository becomes a [Git bundle](https://git-scm.com/docs/git-bundle): one file that holds every branch and tag with its full history. Git can clone from a bundle without GitHub, and without this script.

For each repository, the script:

1. Compares the branches and tags on GitHub with those in the newest bundle. If nothing has changed, it downloads nothing.
2. Otherwise downloads the repository to a temporary folder and writes a new bundle.
3. Proves the bundle by restoring it to another temporary folder and comparing every branch and tag. A bundle that doesn't restore is discarded, and the older ones are kept.
4. Removes the oldest bundles beyond the number set with `-Keep`.

A problem with one repository doesn't stop the others. The script uses the GitHub access already set up for the account that runs it. It never handles a password or token itself, and never prompts for one. Messages go to the Windows Event Log, and in an interactive session also to the console.

This script is in development; there's no release yet.

## What isn't backed up
- Issues, pull request discussions, releases and their files, wikis and repository settings.
- [Git LFS](https://git-lfs.com) files. The bundle holds only the pointers to them. The script warns when a repository's default branch uses Git LFS.

## Prerequisites
- Windows, with Windows PowerShell 5.1 or PowerShell 7. The script needs no Administrator rights.
- [Git for Windows](https://git-scm.com/download/win), signed in to GitHub over HTTPS or SSH if any repository is private.
- The [GitHub CLI](https://cli.github.com) (`gh`), signed in, if you use `-Owner`. Naming repositories with `-Repository` needs only Git.
- The [OZO](https://github.com/onezeroone-dev/OZO-PowerShell-Module) module, version 1.11.0 or later, and the [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module) module, version 1.2.1 or later.

## Setting up access to GitHub
Do this once, signed in to Windows as the account that will run the script.

1. Sign in with the GitHub CLI, and let it set up Git too when it offers to:

    ```powershell
    gh auth login
    ```

2. Check that Git can read one of your private repositories without asking for anything. For HTTPS, the default:

    ```powershell
    git ls-remote https://github.com/<owner>/<repository>.git
    ```

    For SSH, which you choose with `-Protocol SSH`:

    ```powershell
    git ls-remote git@github.com:<owner>/<repository>.git
    ```

    An SSH key must work without a passphrase prompt, for example through the Windows ssh-agent service, and GitHub's host key must already be accepted.

3. Run the script once by hand and check the results before you schedule it.

If an organization uses SAML single sign-on, authorize your GitHub CLI sign-in and your SSH key for that organization. GitHub may otherwise leave the organization's private repositories out of the list without an error. Compare the number of results with the number of repositories you expect.

## Syntax
```powershell
ozo-github-backup
    [-Destination] <String>
    [[-Owner] <String[]>]
    [[-Repository] <String[]>]
    [[-Include] <String[]>]
    [[-Exclude] <String[]>]
    [-ExcludeArchived]
    [-ExcludeForks]
    [[-Protocol] <String>]
    [[-Keep] <Int32>]
    [[-TimeoutMinutes] <Int32>]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Parameters
|Parameter|Description|Required|
|---------|-----------|--------|
|`Destination`|Specifies the folder to save the bundles in. It must exist already, so that a drive that isn't connected stops the script.|Yes|
|`Owner`|Specifies one or more GitHub users or organizations. Every repository of theirs that your account can see is backed up, archived ones and forks included. Needs the GitHub CLI.|`Owner`, `Repository` or both|
|`Repository`|Specifies one or more repositories by their exact names, as `owner/name`. The filters below don't apply to them.|`Owner`, `Repository` or both|
|`Include`|Specifies names, with wildcards, of the repositories from `-Owner` to back up. Give the name without the owner. Defaults to all of them.|No|
|`Exclude`|Specifies names, with wildcards, of the repositories from `-Owner` to leave out. Give the name without the owner.|No|
|`ExcludeArchived`|Leaves out the archived repositories from `-Owner`.|No|
|`ExcludeForks`|Leaves out the forks from `-Owner`.|No|
|`Protocol`|Specifies how Git connects to GitHub: `HTTPS` or `SSH`. Defaults to `HTTPS`.|No|
|`Keep`|Specifies how many bundles to keep for each repository, the new one included. Each is a different version, because an unchanged repository gets no new bundle. Defaults to `10`; `0` keeps them all.|No|
|`TimeoutMinutes`|Specifies how many minutes each Git or GitHub CLI command may take before it is stopped. Defaults to `60`.|No|
|`WhatIf`|Shows which repositories would be backed up. The script still contacts GitHub to compare them, but writes nothing to the destination.|No|
|`Confirm`|Prompts you for confirmation before backing up each repository.|No|

## Examples
### Example 1: Back up an organization
```powershell
ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev"
```

This command backs up every repository of the onezeroone-dev organization, archived ones included.

### Example 2: Back up repositories by name
```powershell
ozo-github-backup -Destination "D:\GitHub-Backup" -Repository "onezeroone-dev/OZO-Lab","onezeroone-dev/OZO-PowerShell-Module"
```

This command backs up two repositories, without needing the GitHub CLI.

### Example 3: Choose repositories with wildcards
```powershell
ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev" -Include "OZO-AD-*" -ExcludeArchived -Protocol SSH -Keep 0
```

This command backs up the repositories whose names start with `OZO-AD-`, except archived ones, over SSH, and keeps every bundle.

### Example 4: See what has changed since the last backup
```powershell
ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev" -WhatIf | Format-Table -Property Repository,Status
```

This command lists the repositories without backing them up. A status of `Unchanged` means that the newest bundle matches GitHub, and `Declined` means that a backup is needed.

## Outputs
The script saves each bundle as `<Destination>\<owner>\<name>\<name>_<date and time in UTC>.bundle`. If Windows reserves the repository's name, such as `aux`, the script puts a tilde on each side of it: `~aux~`.

It writes one `OZOGitHubBackupResult` object per repository to the pipeline:

|Property|Description|
|--------|-----------|
|`Repository`|The repository, as `owner/name`. If an owner's repositories can't be listed, one `Failed` object names `owner/*`.|
|`Archived`|Whether the repository is archived. Empty for a repository that only `-Repository` named.|
|`Status`|`BackedUp`, `Unchanged` (the newest bundle already matches GitHub), `Empty` (the repository has no commits), `Declined` (`-WhatIf`, or you answered no at the `-Confirm` prompt) or `Failed`.|
|`BundlePath`|The newest bundle.|
|`BundleBytes`|The size of that bundle.|
|`Removed`|How many old bundles were removed.|
|`Messages`|The warnings and errors for this repository.|

It sets these exit codes:

|Code|Meaning|
|----|-------|
|`0`|Every repository was backed up, unchanged, empty or declined.|
|`1`|A check, a listing or a repository failed, or an unexpected error stopped the run. The other repositories are still backed up when they can be.|

## Running as a scheduled task
Run the task as the same Windows account that you set up above, not as SYSTEM, which has none of your GitHub sign-ins. These commands, run in PowerShell as that account, back up an organization every day at 18:00:

```powershell
$Script    = (Get-Command -Name "ozo-github-backup").Source
$Arguments = ('-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $Script + '" -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev"')
$Action    = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $Arguments
$Trigger   = New-ScheduledTaskTrigger -Daily -At "18:00"
$Settings  = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName "OZO GitHub Backup" -Action $Action -Trigger $Trigger -Settings $Settings
```

- The task runs only while that account is signed in to Windows (a locked screen is fine), and a missed run starts at the next opportunity. This is the simplest setup, because the saved GitHub sign-ins are available. A console window opens while it runs.
- To pass several names in a task, separate them with commas inside one pair of quotes: `-Exclude "Test-*,Old-*"`.
- The task's Last Run Result is the script's exit code. The reasons for a failure are in the Windows Event Log.

## Restoring
To get a repository back as a normal working copy, clone the bundle:

```powershell
git clone "D:\GitHub-Backup\onezeroone-dev\OZO-Lab\OZO-Lab_20261221T170000Z.bundle" "C:\Restore\OZO-Lab"
```

To put it back on GitHub, create a new, empty repository there, then push every branch and tag to it:

```powershell
git clone --mirror "D:\GitHub-Backup\onezeroone-dev\OZO-Lab\OZO-Lab_20261221T170000Z.bundle" "C:\Restore\OZO-Lab.git"
git -C "C:\Restore\OZO-Lab.git" push "https://github.com/<owner>/<new repository>.git" "refs/heads/*" "refs/tags/*"
```

Then check the default branch in the new repository's settings. Don't use `git push --mirror`: the bundle also holds the commits of pull requests (`refs/pull/*`), and GitHub refuses those.

Try a restore now and then, before you need one.

## Protecting the backups
The bundles hold everything in the repositories, private ones included, and they aren't encrypted. They take the permissions of the destination folder, so choose one that only the right people can read, on an encrypted drive if you can. If a secret was ever committed to a repository, it's in the bundles too, even after you remove it on GitHub.

A copy on the same computer doesn't protect you from losing that computer. Keep the destination, or a copy of it, somewhere else.

## Notes
- `Unchanged` means that the newest bundle's list of branches and tags still matches GitHub. The script proves a bundle by restoring it when it makes it, and doesn't restore it again later.
- Every bundle is complete, so a repository that changed is downloaded whole.
- Two runs can't use the same destination at once; the second stops with an error.
- If a repository is deleted or renamed on GitHub, its bundles stay where they are.
- Branches, tags and pull request commits that were removed from GitHub aren't in new bundles, but they stay in the older ones until `-Keep` removes those.

## Running the tests
The unit tests are in the `Tests` folder and use [Pester](https://pester.dev) 5.5 or later. They run real Git against local stand-ins for GitHub, the GitHub CLI and OZOLogger, so they never use the network, and they refuse to run in an elevated session. The development copy of the [OZO module](https://github.com/onezeroone-dev/OZO-PowerShell-Module) must be cloned beside this repository. From the repository root, run them in both PowerShell 7 and Windows PowerShell 5.1:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
```

The live tests are separate, and run only when you ask for them. They back up one real repository to a temporary folder, over HTTPS and SSH, and only read from GitHub:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-LiveTests.ps1 -Owner "<owner>" -Name "<repository>"
```

To check the code with [PSScriptAnalyzer](https://learn.microsoft.com/powershell/utility-modules/psscriptanalyzer/overview), run:

```powershell
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

## Changelog
See [the OZO GitHub Backup change log](CHANGELOG.md).

## License
Copyright (C) 2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 15 and 16 of the license.

## Trademarks
Git is a trademark of Software Freedom Conservancy, Inc. GitHub is a trademark of GitHub, Inc. Microsoft, PowerShell and Windows are trademarks of the Microsoft group of companies. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organizations; their names are used only to identify the software that the script works with or was built with.

## Acknowledgements
This project was developed with Claude (Anthropic) through Claude Code. The maintainer, Andy Lievertz, directed and reviewed all of this work and remains responsible for it.
