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

## Installation
This script is published to the [PowerShell Gallery](https://learn.microsoft.com/powershell/gallery/overview). Install it, and the two modules it needs, for the Windows account that will run it; no Administrator session is needed.

**Install them in Windows PowerShell 5.1**, even if you also use PowerShell 7. The scheduled task runs Windows PowerShell 5.1, which doesn't see modules installed for your account in PowerShell 7.

```powershell
Install-Module -Name OZO, OZOLogger
Install-Script -Name ozo-github-backup
```

To also run it by hand in PowerShell 7.4 or later, install the modules there too, with PSResourceGet:

```powershell
Install-PSResource -Name OZO, OZOLogger
```

## What isn't backed up
- Issues, pull request discussions, releases and their files, wikis and repository settings.
- [Git LFS](https://git-lfs.com) files. The bundle holds only the pointers to them. The script warns about this when it makes a new bundle of a repository whose default branch uses Git LFS.
- The contents of submodules. The bundle records only which commit of the other repository each one points to; back that repository up as well.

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

    An SSH key must work without a passphrase prompt, and GitHub's host key must already be accepted. Git for Windows normally uses its own copy of SSH, which can't use the Windows ssh-agent service. If your key is in that service, tell Git to use the SSH that comes with Windows:

    ```powershell
    git config --global core.sshCommand "C:/Windows/System32/OpenSSH/ssh.exe -o BatchMode=yes"
    ```

3. Create the destination folder, and let only your account, the system and administrators use it. A new folder on an internal drive can otherwise often be read and changed by every account on the computer:

    ```powershell
    $Folder  = "D:\GitHub-Backup"
    $Account = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    New-Item -ItemType Directory -Path $Folder
    icacls.exe $Folder /inheritance:r /grant:r "*${Account}:(OI)(CI)F" "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F"
    ```

    The last two entries are the system account and the Administrators group, which have the same numbers in every language of Windows. This works on drives formatted with NTFS or ReFS. USB drives often use exFAT, which has no permissions; encrypt those instead.

4. Run the script once by hand, as in the [examples](#examples), and check the results before you schedule it.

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
|`Exclude`|Specifies names, with wildcards, of the repositories from `-Owner` to leave out. Give the name without the owner. A name that matches both `-Include` and `-Exclude` is left out.|No|
|`ExcludeArchived`|Leaves out the archived repositories from `-Owner`.|No|
|`ExcludeForks`|Leaves out the forks from `-Owner`.|No|
|`Protocol`|Specifies how Git connects to GitHub: `HTTPS` or `SSH`. Defaults to `HTTPS`.|No|
|`Keep`|Specifies how many bundles to keep for each repository, the new one included. Each is a different version, because an unchanged repository gets no new bundle. Defaults to `10`; `0` keeps them all.|No|
|`TimeoutMinutes`|Specifies how many minutes each Git or GitHub CLI command may take before it is stopped, from 1 to 10080 (a week). Defaults to `60`.|No|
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
|`BundlePath`|The new bundle, or the newest one if the repository is unchanged or is now empty on GitHub. Blank for `Declined`, and normally for `Failed`, even if older bundles exist.|
|`BundleBytes`|The size of that bundle.|
|`Removed`|How many old bundles were removed.|
|`Messages`|The warnings and errors for this repository.|

It sets these exit codes:

|Code|Meaning|
|----|-------|
|`0`|Every repository was backed up, unchanged, empty or declined. There may still be warnings; see `Messages`.|
|`1`|A check, a listing or a repository failed, or an unexpected error stopped the run. The other repositories are still backed up when they can be.|

## Running as a scheduled task
Run the task as the same Windows account that you set up above, not as SYSTEM, which has none of your GitHub sign-ins. The task uses Windows PowerShell 5.1, so the script and both modules must be installed there; modules that you installed for your own account in PowerShell 7 aren't visible to it. These commands, run in Windows PowerShell as that account, back up an organization every day at 18:00:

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
- The task's Last Run Result is the script's exit code. The reasons for a failure are in the Windows Event Log. In Event Viewer, look under Applications and Services Logs, in One Zero One > Operational if the [One Zero One event provider](https://github.com/onezeroone-dev/OZO-Windows-Event-Log-Provider-Setup) is installed, and otherwise in Microsoft > Windows > PowerShell > Operational, as event 4100. If there's nothing there, the script didn't start: check that both modules are installed.

## Restoring
To get a repository back as a normal working copy, clone the bundle:

```powershell
git clone "D:\GitHub-Backup\onezeroone-dev\OZO-Lab\OZO-Lab_20261221T170000Z.bundle" "C:\Restore\OZO-Lab"
```

A bundle doesn't record which branch is the default, so Git may check out a different one that holds the same commit. To see every branch, run `git branch --all` in the new folder, then `git switch <branch>` to change to the one you want. The copy's `origin` is the bundle file, not GitHub; to connect it to GitHub again, run `git remote set-url origin https://github.com/<owner>/<repository>.git`.

To put a repository back on GitHub, create a new, empty repository there, then push every branch and tag to it:

```powershell
git clone --mirror "D:\GitHub-Backup\onezeroone-dev\OZO-Lab\OZO-Lab_20261221T170000Z.bundle" "C:\Restore\OZO-Lab.git"
git -C "C:\Restore\OZO-Lab.git" push "https://github.com/<owner>/<new repository>.git" "refs/heads/*" "refs/tags/*"
```

Then check the default branch in the new repository's settings. Don't use `git push --mirror`: the bundle also holds the commits of pull requests (`refs/pull/*`), and GitHub refuses those.

A repository that uses Git LFS needs its LFS files from somewhere else, because the bundle holds only the pointers. Without them, the clone can stop when it writes the files, and GitHub can refuse the push.

Check the results of the backups regularly, and try a restore now and then, before you need one. Don't let these bundles be your only backup of anything you can't afford to lose.

## Protecting the backups
### Who can read them
The bundles hold everything in the repositories, private ones included, and they aren't encrypted. They take the permissions of the destination folder, so choose one that only the right people can read or change, on an encrypted drive if you can. Someone who can change a bundle can put their own code into what you restore. If a secret was ever committed to a repository, it's in the bundles too, even after you remove it on GitHub.

The names of the repositories, private ones included, are written to the Windows Event Log, which other accounts on the computer can read.

While it works, the script keeps up to two more copies of a repository in your account's temporary folder, so that drive needs enough free space for them. It removes them when it finishes with that repository. If a run is cut off, for example by a power failure, the next run removes what it left behind.

### Keeping a copy elsewhere
A copy on the same computer doesn't protect you from losing that computer. Keep the destination, or a copy of it, somewhere else.

### Your responsibilities
The bundles also hold personal data: at least the names and email addresses in the commits, including those of people who opened pull requests. The script sends nothing to its author. Whoever runs it is responsible for the backups, including any privacy laws and policies that apply. Decide how long to keep them: `-Keep` limits the bundles of repositories that are still being backed up, but those of a repository deleted from GitHub stay until you delete them.

Back up only repositories that you're allowed to copy. Being able to see a repository on GitHub doesn't by itself give you that right: check its license, and your organization's rules for private repositories.

## Notes
- `Unchanged` means that the newest bundle's list of branches, tags and pull request commits still matches GitHub, so a new or updated pull request also makes a new bundle. The script proves a bundle by restoring it when it makes it, and doesn't restore it again later.
- Every bundle is complete, so a repository that changed is downloaded whole.
- Two runs can't use the same destination at once; the second stops with an error.
- If a repository is deleted or renamed on GitHub, its bundles stay where they are. If you named it with `-Repository`, a deleted repository makes every run fail until you take the name out.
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
See [the OZO GitHub Backup change log](CHANGELOG.md). To report a security problem, follow the [security policy](SECURITY.md).

## License
Copyright (C) 2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 15 and 16 of the license.

## Trademarks
Git is either a registered trademark or trademark of Software Freedom Conservancy, Inc., corporate home of the Git Project, in the United States and/or other countries. GitHub is a trademark of GitHub, Inc. Microsoft, PowerShell and Windows are trademarks of the Microsoft group of companies. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organizations; their names are used only to identify the software and services that the script works with or was built with.

## Acknowledgements
This project was developed with Claude (Anthropic) through Claude Code. The maintainer, Andy Lievertz, directed this work and remains responsible for it.
