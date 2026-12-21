#Requires -Version 5.1
#Requires -Modules @{ModuleName="OZO";ModuleVersion="1.11.0"},@{ModuleName="OZOLogger";ModuleVersion="1.2.1"}

<#PSScriptInfo
    .VERSION 1.0.0
    .GUID 8c580052-9eeb-494f-802b-ed8859abbc30
    .AUTHOR Andy Lievertz <alievertz@onezeroone.dev>
    .COMPANYNAME One Zero One
    .COPYRIGHT Copyright (C) 2026 Andy Lievertz. Released under the GNU General Public License, version 3 only (GPL-3.0-only).
    .TAGS Git GitHub Backup Bundle Repository
    .LICENSEURI https://github.com/onezeroone-dev/OZO-GitHub-Backup/blob/main/LICENSE
    .PROJECTURI https://github.com/onezeroone-dev/OZO-GitHub-Backup
    .ICONURI
    .EXTERNALMODULEDEPENDENCIES
    .REQUIREDSCRIPTS
    .EXTERNALSCRIPTDEPENDENCIES
    .RELEASENOTES https://github.com/onezeroone-dev/OZO-GitHub-Backup/blob/main/CHANGELOG.md
    .PRIVATEDATA
#>

<#
    .SYNOPSIS
    Backs up GitHub repositories, archived ones included, to Git bundle files that each restore on their own.
    .DESCRIPTION
    The ozo-github-backup script saves each repository as a Git bundle: one file that holds every branch and tag with its full history, and that Git can clone from without GitHub. Use -Owner to back up every repository of a user or an organization that your GitHub account can see, archived ones included, -Repository to name repositories exactly, or both.

    The script uses the Git access that is already set up for the account running it, and never handles a password or token itself. It never prompts for one either, so it suits a scheduled task. With -Owner it lists the repositories with the GitHub CLI (gh), which must be signed in; with -Repository alone it needs only Git.

    For each repository, it first compares the branches and tags on GitHub with those in the newest bundle. If nothing has changed, it downloads nothing. Otherwise it downloads the repository to a temporary folder, writes a new bundle, and proves the bundle by restoring it to another temporary folder and comparing every branch and tag. Only then does the bundle count as a backup, and only then are the oldest bundles beyond -Keep removed.

    The bundles are saved as <Destination>\<owner>\<name>\<name>_<date and time in UTC>.bundle. A problem with one repository doesn't stop the others. The script writes one OZOGitHubBackupResult object per repository to the pipeline, writes its messages through OZOLogger, and exits with 1 if anything failed.
    .PARAMETER Destination
    Specifies the folder to save the bundles in. It must exist already, so that a drive that isn't connected stops the script.
    .PARAMETER Owner
    Specifies one or more GitHub users or organizations. Every repository of theirs that your account can see is backed up, archived ones and forks included. Needs the GitHub CLI.
    .PARAMETER Repository
    Specifies one or more repositories by their exact names, as owner/name. -Include, -Exclude, -ExcludeArchived and -ExcludeForks don't affect them.
    .PARAMETER Include
    Specifies names, with wildcards, of the repositories from -Owner to back up. The default is all of them. Give the name without the owner.
    .PARAMETER Exclude
    Specifies names, with wildcards, of the repositories from -Owner to leave out. Give the name without the owner. A name that matches both -Include and -Exclude is left out.
    .PARAMETER ExcludeArchived
    Leaves out the archived repositories from -Owner.
    .PARAMETER ExcludeForks
    Leaves out the forks from -Owner.
    .PARAMETER Protocol
    Specifies how Git connects to GitHub: HTTPS (the default) or SSH.
    .PARAMETER Keep
    Specifies how many bundles to keep for each repository, the new one included. Each is a different version, because an unchanged repository gets no new bundle. The default is 10; 0 keeps them all.
    .PARAMETER TimeoutMinutes
    Specifies how many minutes each Git or GitHub CLI command may take before it is stopped, from 1 to 10080 (a week). The default is 60.
    .PARAMETER WhatIf
    Shows which repositories would be backed up. The script still contacts GitHub to compare them, but writes nothing to the destination.
    .PARAMETER Confirm
    Prompts you for confirmation before backing up each repository.
    .EXAMPLE
    ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev"
    Backs up every repository of the onezeroone-dev organization, archived ones included.
    .EXAMPLE
    ozo-github-backup -Destination "D:\GitHub-Backup" -Repository "onezeroone-dev/OZO-Lab","onezeroone-dev/OZO-PowerShell-Module"
    Backs up two repositories, without needing the GitHub CLI.
    .EXAMPLE
    ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev" -Include "OZO-AD-*" -ExcludeArchived -Protocol SSH -Keep 0
    Backs up the repositories whose names start with OZO-AD-, except archived ones, over SSH, and keeps every bundle.
    .EXAMPLE
    ozo-github-backup -Destination "D:\GitHub-Backup" -Owner "onezeroone-dev" -WhatIf | Format-Table -Property Repository,Status
    Shows which repositories have changed since their last backup, without backing them up.
    .EXAMPLE
    git clone "D:\GitHub-Backup\onezeroone-dev\OZO-Lab\OZO-Lab_20261221T170000Z.bundle" "C:\Restore\OZO-Lab"
    Restores a repository from one bundle with Git alone. See the README for restoring to GitHub.
    .INPUTS
    None. You can't pipe objects to this script.
    .OUTPUTS
    PSCustomObject. One OZOGitHubBackupResult object per repository, with the properties Repository, Archived, Status, BundlePath, BundleBytes, Removed and Messages. BundlePath is the new bundle, or the newest one if the repository is unchanged or is now empty on GitHub; it is blank for Declined, and normally for Failed, even if older bundles exist. Status is BackedUp, Unchanged (the newest bundle already matches GitHub), Empty (the repository has no commits), Declined (-WhatIf, or the confirmation was declined) or Failed. Archived is empty for a repository that only -Repository named. An owner whose repositories can't be listed gives one Failed object named owner/*.
    .LINK
    https://github.com/onezeroone-dev/OZO-GitHub-Backup/blob/main/README.md
    .NOTES
    Works in Windows PowerShell 5.1 and PowerShell 7, and needs no elevation. It requires Git, the OZO module (1.11.0 or later) and the OZOLogger module (1.2.1 or later), and the GitHub CLI for -Owner. Exit codes: 1 when a check, a listing or a repository failed, or an unexpected error stopped the run, and 0 otherwise. The bundles hold everything in the repositories, private ones included, so protect the destination folder accordingly. Issues, pull request discussions, releases, wikis, settings and Git LFS files aren't backed up.

    Copyright (C) 2026 Andy Lievertz. SPDX-License-Identifier: GPL-3.0-only. This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 only. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See https://www.gnu.org/licenses/gpl-3.0.html for details.
#>

# Parameters
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact="Medium")]
[OutputType([PSCustomObject])]
Param (
    [Parameter(Mandatory=$true,HelpMessage="Specifies the folder to save the bundles in. It must exist already.")][ValidateNotNullOrEmpty()][String]$Destination,
    [Parameter(Mandatory=$false,HelpMessage="Specifies one or more GitHub users or organizations.")][ValidateNotNullOrEmpty()][String[]]$Owner = @(),
    [Parameter(Mandatory=$false,HelpMessage="Specifies one or more repositories by their exact names, as owner/name.")][ValidateNotNullOrEmpty()][String[]]$Repository = @(),
    [Parameter(Mandatory=$false,HelpMessage="Specifies names, with wildcards, of the repositories from -Owner to back up.")][ValidateNotNullOrEmpty()][String[]]$Include = @("*"),
    [Parameter(Mandatory=$false,HelpMessage="Specifies names, with wildcards, of the repositories from -Owner to leave out.")][ValidateNotNullOrEmpty()][String[]]$Exclude = @(),
    [Parameter(Mandatory=$false,HelpMessage="Leaves out the archived repositories from -Owner.")][Switch]$ExcludeArchived,
    [Parameter(Mandatory=$false,HelpMessage="Leaves out the forks from -Owner.")][Switch]$ExcludeForks,
    [Parameter(Mandatory=$false,HelpMessage="Specifies how Git connects to GitHub: HTTPS or SSH.")][ValidateSet("HTTPS","SSH")][String]$Protocol = "HTTPS",
    [Parameter(Mandatory=$false,HelpMessage="Specifies how many bundles to keep for each repository. 0 keeps them all.")][ValidateRange(0,2147483647)][Int32]$Keep = 10,
    [Parameter(Mandatory=$false,HelpMessage="Specifies how many minutes each Git or GitHub CLI command may take.")][ValidateRange(1,10080)][Int32]$TimeoutMinutes = 60
)
# Use strict mode to catch uninitialized variables and missing properties
Set-StrictMode -Version Latest

# CLASSES
# OZOGitHubTools class; runs Git and the GitHub CLI without ever prompting
Class OZOGitHubTools {
    # PROPERTIES: Hashtables
    [Hashtable] $Environment = @{}
    # PROPERTIES: Int32s
    [Int32] $TimeoutSeconds = 3600
    # PROPERTIES: Strings
    [String] $GitPath = $null
    [String] $GhPath = $null
    [String] $WorkingDirectory = $null
    # METHODS: Constructor method
    OZOGitHubTools([Int32]$TimeoutMinutes) {
        # Set properties; the programs start in the temporary folder, so a repository in the current folder can't affect them
        $this.TimeoutSeconds   = ($TimeoutMinutes * 60)
        $this.WorkingDirectory = (Get-Item -LiteralPath ([System.IO.Path]::GetTempPath()) -Force -ErrorAction Stop).FullName
        $this.GitPath          = $this.FindProgram("git.exe")
        $this.GhPath           = $this.FindProgram("gh.exe")
        $this.Environment      = @{
            # Never prompt: a scheduled task has nobody to answer
            GIT_TERMINAL_PROMPT              = "0"
            GCM_INTERACTIVE                  = "never"
            GH_PROMPT_DISABLED               = "1"
            # List repositories from github.com, where the bundles come from, as plain JSON
            GH_HOST                          = "github.com"
            GH_FORCE_TTY                     = $null
            CLICOLOR_FORCE                   = $null
            # Don't inherit another repository from a Git hook or script that started this one
            GIT_DIR                          = $null
            GIT_WORK_TREE                    = $null
            GIT_INDEX_FILE                   = $null
            GIT_OBJECT_DIRECTORY             = $null
            GIT_ALTERNATE_OBJECT_DIRECTORIES = $null
            GIT_COMMON_DIR                   = $null
            GIT_NAMESPACE                    = $null
        }
        # Determine if no program is set to answer Git's password questions
        If ([String]::IsNullOrEmpty([Environment]::GetEnvironmentVariable("GIT_ASKPASS")) -eq $true) {
            # No program is set; an empty value also stops Git from using core.askPass or SSH_ASKPASS, which can open a window
            $this.Environment["GIT_ASKPASS"] = ""
        }
    }
    # METHODS: FindProgram method; returns a program's full path, or null
    Hidden [String] FindProgram([String]$Name) {
        return (Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $_.Source })
    }
    # METHODS: OpenLock method; returns an open file that no other process can open, or throws when another one has it. Windows deletes the file as it closes, even if this process is killed
    Static [System.IO.FileStream] OpenLock([String]$Path) {
        return [System.IO.FileStream]::new($Path,[System.IO.FileMode]::OpenOrCreate,[System.IO.FileAccess]::ReadWrite,[System.IO.FileShare]::None,1,[System.IO.FileOptions]::DeleteOnClose)
    }
    # METHODS: SetSshCommand method; stops SSH from prompting, unless the account has its own SSH command
    [Void] SetSshCommand() {
        # Determine if the environment sets an SSH command
        If ([String]::IsNullOrEmpty([Environment]::GetEnvironmentVariable("GIT_SSH_COMMAND")) -eq $false -Or [String]::IsNullOrEmpty([Environment]::GetEnvironmentVariable("GIT_SSH")) -eq $false) {
            # Environment sets one; use it
            return
        }
        # Determine if Git's configuration sets no SSH command
        If ($this.Git(@("config","--get","core.sshCommand")).ExitCode -ne 0) {
            # Configuration sets none; use the default with prompts off
            $this.Environment["GIT_SSH_COMMAND"] = "ssh -o BatchMode=yes"
        }
    }
    # METHODS: Run method; runs a program and returns its result
    Hidden [PSCustomObject] Run([String]$FilePath,[String[]]$Arguments) {
        return (Invoke-OZOCapturedProcess -FilePath $FilePath -Arguments (@($Arguments | ConvertTo-OZOQuotedArgument) -join " ") -WorkingDirectory $this.WorkingDirectory -Environment $this.Environment -TimeoutSeconds $this.TimeoutSeconds)
    }
    # METHODS: Git method; runs Git and returns its result, whatever the exit code; automatic maintenance is off, because it would outlive the command
    [PSCustomObject] Git([String[]]$Arguments) {
        return $this.Run($this.GitPath,(@("-c","core.longpaths=true","-c","gc.auto=0","-c","maintenance.auto=false") + $Arguments))
    }
    # METHODS: GitOrThrow method; runs Git and returns its standard output, or throws with Git's own message
    [String] GitOrThrow([String]$Action,[String[]]$Arguments) {
        $Result = $this.Git($Arguments)
        $this.ThrowOnFailure($Action,$Result)
        return $Result.StandardOutput
    }
    # METHODS: GhOrThrow method; runs the GitHub CLI and returns its standard output, or throws with its own message
    [String] GhOrThrow([String]$Action,[String[]]$Arguments) {
        $Result = $this.Run($this.GhPath,$Arguments)
        $this.ThrowOnFailure($Action,$Result)
        return $Result.StandardOutput
    }
    # METHODS: ThrowOnFailure method
    Hidden [Void] ThrowOnFailure([String]$Action,[PSCustomObject]$Result) {
        # Determine if the program ran out of time
        If ($Result.TimedOut -eq $true) {
            # Program ran out of time
            throw ("Unable to " + $Action + ": stopped after " + ($this.TimeoutSeconds / 60) + " minutes (-TimeoutMinutes).")
        }
        # Determine if the program failed
        If ($Result.ExitCode -ne 0) {
            # Program failed
            throw ("Unable to " + $Action + " (exit code " + $Result.ExitCode + "): " + $this.CleanMessage($Result.StandardError))
        }
    }
    # METHODS: CleanMessage method; returns a program's message on one line, without any credentials in URLs, and not too long for a log
    [String] CleanMessage([String]$Text) {
        # Mask up to the last @ in the word, because a password can hold an @ or a / that should have been encoded
        $Clean = [Regex]::Replace($Text,'(?i)\b([a-z][a-z0-9+.-]*://)\S+@','$1***@')
        $Clean = [Regex]::Replace($Clean,'\s+',' ').Trim()
        # Determine if the message is too long
        If ($Clean.Length -gt 1000) {
            # Message is too long; keep the end, where the error is
            $Clean = ("..." + $Clean.Substring($Clean.Length - 1000))
        }
        return $Clean
    }
}

# OZOGitHubRepository class; one repository and its backup
Class OZOGitHubRepository {
    # PROPERTIES: Hidden PSCustomObjects
    Hidden [PSCustomObject] $ozoLogger = $null
    # PROPERTIES: Hidden OZOGitHubTools
    Hidden [OZOGitHubTools] $Tools = $null
    # PROPERTIES: Int32s
    [Int32] $Removed = 0
    # PROPERTIES: Objects; Archived is a Boolean, or null when it isn't known
    [Object] $Archived = $null
    [Object] $BundleBytes = $null
    # PROPERTIES: Strings
    [String] $BundlePath = $null
    [String] $Directory = $null
    [String] $FileBase = $null
    [String] $FullName = $null
    [String] $Status = "Failed"
    [String] $Url = $null
    # PROPERTIES: String Lists
    [System.Collections.Generic.List[String]] $Messages = @()
    # METHODS: Constructor method
    OZOGitHubRepository([String]$FullName,[Object]$Archived,[String]$Destination,[String]$Protocol,[OZOGitHubTools]$Tools,[PSCustomObject]$Logger) {
        # Set properties
        $this.FullName  = $FullName
        $this.Archived  = $Archived
        $this.Tools     = $Tools
        $this.ozoLogger = $Logger
        $OwnerName,$Name = $FullName.Split("/")
        $this.FileBase  = [OZOGitHubRepository]::GetSafeName($Name)
        $this.Directory = [System.IO.Path]::Combine($Destination,[OZOGitHubRepository]::GetSafeName($OwnerName),$this.FileBase)
        $this.Url       = ("https://github.com/" + $FullName + ".git")
        # Determine if Git should connect over SSH
        If ($Protocol -eq "SSH") {
            # Git should connect over SSH
            $this.Url = ("git@github.com:" + $FullName + ".git")
        }
    }
    # METHODS: TestFullName method; returns whether a name follows GitHub's rules, so it is safe in a path, a URL and a command line
    Static [Boolean] TestFullName([String]$FullName) {
        return ($FullName -match '^[A-Za-z0-9][A-Za-z0-9_-]*/[A-Za-z0-9._-]{1,100}\z' -And $FullName -notmatch '/\.{1,2}\z')
    }
    # METHODS: GetSafeName method; returns a name that Windows accepts for a folder; GitHub names can't contain a tilde, so a wrapped name can't match another repository's
    Static [String] GetSafeName([String]$Name) {
        # Determine if Windows reserves the name, or would drop its last dot
        If ($Name -match '^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|\z)' -Or $Name.EndsWith(".") -eq $true) {
            # Windows wouldn't accept the name as it is
            return ("~" + $Name + "~")
        }
        return $Name
    }
    # METHODS: ReadRefs method; returns the branches and tags in a Git listing as "hash name", compared exactly, because names can differ only in case
    Static [System.Collections.Generic.HashSet[String]] ReadRefs([String]$Listing) {
        $Refs = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::Ordinal)
        # Iterate over the lines
        ForEach ($Line in $Listing.Split("`n")) {
            # Determine if the line names a ref, other than a tag's target (^{}) or a pull request's test merge, which GitHub makes again by itself
            If ($Line.TrimEnd("`r") -match '^([0-9a-f]{40,64})[ \t]+(.+)\z' -And $Matches[2].EndsWith("^{}") -eq $false -And $Matches[2] -notmatch '^refs/pull/[0-9]+/merge\z') {
                # Line names a ref; add it
                $null = $Refs.Add($Matches[1] + " " + $Matches[2])
            }
        }
        return $Refs
    }
    # METHODS: AddMessage method; keeps a message for the result, and logs it
    [Void] AddMessage([String]$Message,[String]$Level) {
        $this.Messages.Add($Message)
        $this.ozoLogger.Write(($this.FullName + ": " + $Message),$Level)
    }
    # METHODS: GetBundles method; returns this script's own bundles, newest first; any other file is left alone
    [System.IO.FileInfo[]] GetBundles() {
        # Determine if the repository has no folder yet
        If ([System.IO.Directory]::Exists($this.Directory) -eq $false) {
            # No folder yet, so no bundles
            return @()
        }
        $Pattern = ('^' + [Regex]::Escape($this.FileBase) + '_[0-9]{8}T[0-9]{6}Z\.bundle\z')
        return @(Get-ChildItem -LiteralPath $this.Directory -File -Force -ErrorAction Stop | Where-Object { $_.Name -match $Pattern } | Sort-Object -Property Name -Descending)
    }
    # METHODS: Run method; backs up the repository and never throws
    [Void] Run([Int32]$Keep,[System.Management.Automation.PSCmdlet]$Cmdlet) {
        # Try to back up the repository
        Try {
            # Determine if a backup is needed
            If ($this.NeedsBackup() -eq $true) {
                # Backup is needed; determine if the operator allows it
                If ($Cmdlet.ShouldProcess($this.FullName,"Back up") -eq $true) {
                    # Operator allows it
                    $this.Backup()
                    $this.RemoveOldBundles($Keep)
                } Else {
                    # -WhatIf, or the operator declined
                    $this.Status = "Declined"
                }
            }
        } Catch {
            # Failure; record it, so the other repositories are still backed up
            $this.Status = "Failed"
            $this.AddMessage($_.Exception.Message,"Error")
        }
    }
    # METHODS: NeedsBackup method; compares GitHub with the newest bundle, and sets the status when there's nothing to do
    Hidden [Boolean] NeedsBackup() {
        $Listing = $this.Tools.GitOrThrow("read the repository from GitHub",@("ls-remote",$this.Url))
        $Bundles = $this.GetBundles()
        # Determine if the repository has no commits
        If ([String]::IsNullOrWhiteSpace($Listing) -eq $true) {
            # Repository has no commits
            $this.Status = "Empty"
            # Determine if it had some at an earlier backup
            If ($Bundles.Count -gt 0) {
                # It had some; keep the bundles and say so
                $this.SetBundle($Bundles[0])
                $this.AddMessage("The repository is now empty on GitHub. Its earlier bundles are kept.","Warning")
            }
            return $false
        }
        # Determine if there is no bundle to compare with
        If ($Bundles.Count -eq 0) {
            # No bundle yet
            return $true
        }
        # Read the newest bundle's branches and tags
        $Heads = $this.Tools.Git(@("bundle","list-heads",$Bundles[0].FullName))
        # Determine if the bundle can't be read
        If ($Heads.ExitCode -ne 0) {
            # Bundle can't be read; make a new one
            $this.AddMessage(("Unable to read the newest bundle, " + $Bundles[0].Name + ", so making a new one: " + $this.Tools.CleanMessage($Heads.StandardError)),"Warning")
            return $true
        }
        # Determine if anything has changed
        If ([OZOGitHubRepository]::ReadRefs($Heads.StandardOutput).SetEquals([OZOGitHubRepository]::ReadRefs($Listing)) -eq $false) {
            # Something has changed
            return $true
        }
        # Nothing has changed
        $this.Status = "Unchanged"
        $this.SetBundle($Bundles[0])
        return $false
    }
    # METHODS: SetBundle method; records the bundle that the result names
    Hidden [Void] SetBundle([System.IO.FileInfo]$File) {
        $this.BundlePath  = $File.FullName
        $this.BundleBytes = $File.Length
    }
    # METHODS: GetNewBundlePath method; returns a path whose time is always later than the newest bundle's, even if the clock was set back, so the names stay in order
    Hidden [String] GetNewBundlePath() {
        $Culture = [System.Globalization.CultureInfo]::InvariantCulture
        $Time    = [DateTime]::UtcNow
        $Bundles = $this.GetBundles()
        # Determine if there is a newest bundle
        If ($Bundles.Count -gt 0) {
            $Newest = [DateTime]::MinValue
            $Stamp  = $Bundles[0].BaseName.Substring($Bundles[0].BaseName.Length - 16)
            # Determine if the newest bundle is as new as the clock, to the second
            If ([DateTime]::TryParseExact($Stamp,"yyyyMMdd'T'HHmmss'Z'",$Culture,([System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal),[ref]$Newest) -eq $true -And $Newest.AddSeconds(1) -gt $Time) {
                # It is; use the next second
                $Time = $Newest.AddSeconds(1)
            }
        }
        return [System.IO.Path]::Combine($this.Directory,($this.FileBase + "_" + $Time.ToString("yyyyMMdd'T'HHmmss'Z'",$Culture) + ".bundle"))
    }
    # METHODS: Backup method; downloads the repository, writes the bundle and proves it
    Hidden [Void] Backup() {
        $Temporary = [System.IO.Path]::Combine($this.Tools.WorkingDirectory,("ozo-github-backup-" + [Guid]::NewGuid().ToString("N")))
        $Mirror    = [System.IO.Path]::Combine($Temporary,"mirror.git")
        $Restored  = [System.IO.Path]::Combine($Temporary,"restored.git")
        $null = [System.IO.Directory]::CreateDirectory($this.Directory)
        # Iterate over the files that an interrupted run left behind; the lock proves that no other run is using them
        ForEach ($Leftover in @(Get-ChildItem -LiteralPath $this.Directory -File -Force -ErrorAction Stop | Where-Object { $_.Name -match ('^' + [Regex]::Escape($this.FileBase) + '_[0-9]{8}T[0-9]{6}Z\.bundle\.partial(\.lock)?\z') })) {
            [System.IO.File]::Delete($Leftover.FullName)
        }
        $Final   = $this.GetNewBundlePath()
        $Partial = ($Final + ".partial")
        # Hold a lock beside the temporary folder for as long as the folder exists, so another run can tell that it is in use
        $TemporaryLock = [OZOGitHubTools]::OpenLock($Temporary + ".lock")
        # Try to make the bundle; --git-dir, because -C needs Git to find a bare repository by itself, which safe.bareRepository can forbid
        Try {
            $null = [System.IO.Directory]::CreateDirectory($Temporary)
            $null = $this.Tools.GitOrThrow("download the repository",@("clone","--quiet","--mirror",$this.Url,$Mirror))
            $null = $this.Tools.GitOrThrow("write the bundle",@(("--git-dir=" + $Mirror),"bundle","create","--quiet",$Partial,"--all"))
            # Prove the bundle by restoring it, because "git bundle verify" passes damaged ones
            $null = $this.Tools.GitOrThrow("restore the new bundle to check it",@("clone","--quiet","--mirror",$Partial,$Restored))
            $RefArguments = @("for-each-ref","--format=%(objectname) %(refname)")
            $Expected = $this.Tools.GitOrThrow("read the downloaded repository",(@("--git-dir=" + $Mirror) + $RefArguments))
            $Actual   = $this.Tools.GitOrThrow("read the restored repository",(@("--git-dir=" + $Restored) + $RefArguments))
            # Determine if the restored repository differs, or has nothing in it
            If ([String]::IsNullOrWhiteSpace($Expected) -eq $true -Or $Expected -cne $Actual) {
                # Restored repository differs
                throw "The new bundle doesn't restore to the same branches and tags, so it was discarded."
            }
            # The bundle is good; give it its final name
            [System.IO.File]::Move($Partial,$Final)
            $this.SetBundle([System.IO.FileInfo]::new($Final))
            $this.Status = "BackedUp"
            $this.ozoLogger.Write(($this.FullName + ": backed up to " + $Final + "."),"Information")
            # Determine if the default branch keeps files in Git LFS
            If ($this.Tools.Git(@(("--git-dir=" + $Mirror),"grep","-q","-F","filter=lfs","HEAD","--",":(glob)**/.gitattributes")).ExitCode -eq 0) {
                # Files are in Git LFS
                $this.AddMessage("The repository uses Git LFS. The bundle holds pointers to those files, not the files.","Warning")
            }
            # Success
        } Finally {
            # Remove the unfinished bundle, if there is one, and the temporary folder, then release its lock
            $this.RemoveQuietly($Partial)
            $this.RemoveQuietly($Temporary)
            $TemporaryLock.Dispose()
        }
    }
    # METHODS: RemoveQuietly method; removes a file or folder that this run made, and only warns if it can't
    Hidden [Void] RemoveQuietly([String]$Path) {
        # Determine if there is something to remove
        If ([System.IO.File]::Exists($Path) -eq $true -Or [System.IO.Directory]::Exists($Path) -eq $true) {
            # Try to remove it; -Force, because Git marks its files read-only
            Try {
                Remove-Item -LiteralPath $Path -Recurse -Force -Confirm:$false -WhatIf:$false -ErrorAction Stop
            } Catch {
                # Failure
                $this.AddMessage(("Unable to remove " + $Path + ", which holds a copy of the repository. Remove it by hand: " + $_.Exception.Message),"Warning")
            }
        }
    }
    # METHODS: RemoveOldBundles method; keeps the newest bundles
    Hidden [Void] RemoveOldBundles([Int32]$Keep) {
        # Determine if every bundle should be kept
        If ($Keep -eq 0) {
            # Every bundle should be kept
            return
        }
        # Iterate over the bundles beyond the limit
        ForEach ($File in @($this.GetBundles() | Select-Object -Skip $Keep)) {
            # Try to remove the bundle
            Try {
                [System.IO.File]::Delete($File.FullName)
                $this.Removed++
            } Catch {
                # Failure; the new backup is good, so this is only a warning
                $this.AddMessage(("Unable to remove the old bundle " + $File.Name + ": " + $_.Exception.Message),"Warning")
            }
        }
    }
    # METHODS: GetResult method
    [PSCustomObject] GetResult() {
        return [PSCustomObject]@{
            PSTypeName  = "OZOGitHubBackupResult"
            Repository  = $this.FullName
            Archived    = $this.Archived
            Status      = $this.Status
            BundlePath  = $this.BundlePath
            BundleBytes = $this.BundleBytes
            Removed     = $this.Removed
            Messages    = $this.Messages.ToArray()
        }
    }
}

# Main class
Class Main {
    # PROPERTIES: Booleans
    [Boolean] $Failed = $false
    # PROPERTIES: Hidden PSCustomObjects
    Hidden [PSCustomObject] $ozoLogger = $null
    # PROPERTIES: Hidden OZOGitHubTools
    Hidden [OZOGitHubTools] $Tools = $null
    # PROPERTIES: Hidden FileStreams
    Hidden [System.IO.FileStream] $Lock = $null
    # PROPERTIES: Hidden Strings
    Hidden [String] $DestinationPath = $null
    # PROPERTIES: PSCustomObject Lists
    [System.Collections.Generic.List[PSCustomObject]] $Results = @()
    # METHODS: Constructor method
    Main([Hashtable]$Options,[Boolean]$WhatIfMode,[System.Management.Automation.PSCmdlet]$Cmdlet) {
        # Set properties
        $this.ozoLogger = (New-OZOLogger)
        $this.ozoLogger.Write("Process starting.","Information")
        # powershell.exe -File passes a list as one string, so split every list on commas; no GitHub name contains one
        ForEach ($Name in @("Owner","Repository","Include","Exclude")) {
            $Options[$Name] = [String[]]@($Options[$Name] | ForEach-Object { $_.Split(",") } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
        }
        # Try to back up the repositories
        Try {
            # Determine if every check passes
            If ($this.Validate($Options,$WhatIfMode) -eq $true) {
                # Every check passes; back up the repositories
                $this.BackupAll($Options,$Cmdlet)
            } Else {
                # A check failed, and is logged
                $this.Failed = $true
            }
        } Finally {
            # Determine if this run holds the lock
            If ($null -ne $this.Lock) {
                # Release the lock; Windows deletes the file as it closes
                $this.Lock.Dispose()
            }
        }
        # Report
        $Counts = @($this.Results | Group-Object -Property Status | Sort-Object -Property Name | ForEach-Object { [String]$_.Count + " " + $_.Name })
        # Determine if there is anything to count
        If ($Counts.Count -eq 0) {
            # Nothing to count
            $Counts = @("no repositories processed")
        }
        $Level = "Information"
        # Determine if anything failed
        If ($this.Failed -eq $true) {
            # Something failed
            $Level = "Error"
        }
        $this.ozoLogger.Write(("Process complete: " + ($Counts -join ", ") + "."),$Level)
    }
    # METHODS: Validate method; runs every check and logs each problem
    Hidden [Boolean] Validate([Hashtable]$Options,[Boolean]$WhatIfMode) {
        $Problems = [System.Collections.Generic.List[String]]::new()
        # Determine if there is nothing to back up
        If (($Options.Owner.Count + $Options.Repository.Count) -eq 0) {
            $Problems.Add("Nothing to back up: use -Owner, -Repository or both.")
        }
        # Iterate over the owners
        ForEach ($Name in $Options.Owner) {
            # Determine if the owner isn't a valid name
            If ([OZOGitHubRepository]::TestFullName($Name + "/x") -eq $false) {
                # Owner isn't a valid name; record the problem
                $Problems.Add("Not a valid GitHub user or organization name: " + $Name)
            }
        }
        # Iterate over the repositories
        ForEach ($Name in $Options.Repository) {
            # Determine if the repository isn't a valid name
            If ([OZOGitHubRepository]::TestFullName($Name) -eq $false) {
                # Repository isn't a valid name; record the problem
                $Problems.Add("Not a valid repository name (use the form owner/name): " + $Name)
            }
        }
        # Find the programs
        $this.Tools = [OZOGitHubTools]::new($Options.TimeoutMinutes)
        # Determine if Git is missing
        If ([String]::IsNullOrEmpty($this.Tools.GitPath) -eq $true) {
            # Git is missing; record the problem
            $Problems.Add("Git (git.exe) isn't installed, or isn't in the PATH.")
        }
        # Determine if the GitHub CLI is needed and missing
        If ($Options.Owner.Count -gt 0 -And [String]::IsNullOrEmpty($this.Tools.GhPath) -eq $true) {
            # GitHub CLI is needed and missing; record the problem
            $Problems.Add("The GitHub CLI (gh.exe) isn't installed, or isn't in the PATH. -Owner needs it; -Repository doesn't.")
        }
        # Get the destination
        $Folder = (Get-Item -LiteralPath $Options.Destination -Force -ErrorAction SilentlyContinue)
        # Determine if the destination isn't a folder
        If ($Folder -isnot [System.IO.DirectoryInfo]) {
            # Destination isn't a folder
            $Problems.Add("The destination folder doesn't exist: " + $Options.Destination)
        } Else {
            # Destination is a folder
            $this.DestinationPath = $Folder.FullName
        }
        # Determine if the run would write, and nothing is wrong so far
        If ($WhatIfMode -eq $false -And $Problems.Count -eq 0) {
            # Try to lock the destination
            Try {
                $this.Lock = [OZOGitHubTools]::OpenLock([System.IO.Path]::Combine($this.DestinationPath,".ozo-github-backup.lock"))
                # Success
            } Catch {
                # Failure
                $Problems.Add("Unable to lock the destination folder. Another run may be using it, or this account can't write to it: " + $_.Exception.GetBaseException().Message)
            }
        }
        # Iterate over the problems; mask them, because a name can be a pasted address with a password in it
        ForEach ($Problem in $Problems) {
            $this.ozoLogger.Write($this.Tools.CleanMessage($Problem),"Error")
        }
        return ($Problems.Count -eq 0)
    }
    # METHODS: RemoveLeftovers method; removes the copies of repositories that killed runs left in the temporary folder. Only warns if it can't
    Hidden [Void] RemoveLeftovers() {
        # Iterate over this script's temporary folders, leaving links alone
        ForEach ($Folder in @(Get-ChildItem -LiteralPath $this.Tools.WorkingDirectory -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^ozo-github-backup-[0-9a-f]{32}\z' -And ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0 })) {
            $FolderLock = $null
            # Try to take the lock beside the folder
            Try {
                $FolderLock = [OZOGitHubTools]::OpenLock($Folder.FullName + ".lock")
                # Success; the run that made the folder is gone
            } Catch {
                # Failure; another run is using the folder
                Continue
            }
            # Try to remove the folder; -Force, because Git marks its files read-only
            Try {
                # Determine if the folder still exists, because its own run may just have finished
                If ([System.IO.Directory]::Exists($Folder.FullName) -eq $true) {
                    # Folder still exists; remove it
                    Remove-Item -LiteralPath $Folder.FullName -Recurse -Force -Confirm:$false -ErrorAction Stop
                }
                # Success
            } Catch {
                # Failure
                $this.ozoLogger.Write(("Unable to remove " + $Folder.FullName + ", which holds a copy of a repository from an interrupted run. Remove it by hand: " + $_.Exception.Message),"Warning")
            } Finally {
                # Release the lock
                $FolderLock.Dispose()
            }
        }
    }
    # METHODS: BackupAll method; finds the repositories, then backs up each one
    Hidden [Void] BackupAll([Hashtable]$Options,[System.Management.Automation.PSCmdlet]$Cmdlet) {
        # The names already added; GitHub ignores case
        $Seen         = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $Repositories = [System.Collections.Generic.List[OZOGitHubRepository]]::new()
        # Determine if this run writes; with -WhatIf it holds no lock
        If ($null -ne $this.Lock) {
            # This run writes; clear what killed runs left behind
            $this.RemoveLeftovers()
        }
        # Stop SSH from prompting
        $this.Tools.SetSshCommand()
        # Iterate over the owners, without repeats
        ForEach ($Name in @($Options.Owner | Sort-Object -Unique)) {
            # Try to list the owner's repositories
            Try {
                # Iterate over the owner's repositories
                ForEach ($Item in $this.ListRepositories($Name,$Options)) {
                    # Determine if the repository is new
                    If ($Seen.Add($Item.nameWithOwner) -eq $true) {
                        # Repository is new; add it
                        $Repositories.Add([OZOGitHubRepository]::new($Item.nameWithOwner,[Boolean]$Item.isArchived,$this.DestinationPath,$Options.Protocol,$this.Tools,$this.ozoLogger))
                    }
                }
            } Catch {
                # Failure; record it, and carry on with the other owners
                $Message = $_.Exception.Message
                $this.ozoLogger.Write(($Name + ": " + $Message),"Error")
                $this.Failed = $true
                $this.Results.Add([PSCustomObject]@{ PSTypeName = "OZOGitHubBackupResult"; Repository = ($Name + "/*"); Archived = $null; Status = "Failed"; BundlePath = $null; BundleBytes = $null; Removed = 0; Messages = [String[]]@($Message) })
            }
        }
        # Iterate over the repositories that were named exactly
        ForEach ($Name in $Options.Repository) {
            # Determine if the repository is new
            If ($Seen.Add($Name) -eq $true) {
                # Repository is new; add it
                $Repositories.Add([OZOGitHubRepository]::new($Name,$null,$this.DestinationPath,$Options.Protocol,$this.Tools,$this.ozoLogger))
            }
        }
        # Iterate over the repositories
        ForEach ($Item in $Repositories) {
            $Item.Run($Options.Keep,$Cmdlet)
            $this.Results.Add($Item.GetResult())
            # Determine if the backup failed
            If ($Item.Status -eq "Failed") {
                # Backup failed
                $this.Failed = $true
            }
        }
    }
    # METHODS: ListRepositories method; returns an owner's repositories that pass the filters, or throws when there are none
    Hidden [PSCustomObject[]] ListRepositories([String]$OwnerName,[Hashtable]$Options) {
        # gh lists 30 repositories unless told otherwise; archived ones and forks are included
        $Json = $this.Tools.GhOrThrow("list the repositories",@("repo","list",$OwnerName,"--limit","100000","--json","name,nameWithOwner,isArchived,isFork"))
        # Assign first, because Windows PowerShell passes a JSON array on as one object
        $Parsed = (ConvertFrom-Json -InputObject $Json -ErrorAction Stop)
        $All    = @($Parsed | Where-Object { $null -ne $_ })
        # Determine if the owner has no repositories
        If ($All.Count -eq 0) {
            # A backup of nothing must not look like a success
            throw "The GitHub CLI found no repositories. Check the name, and that gh is signed in to an account that can see them."
        }
        # Iterate over the repositories
        $Selected = @(
            ForEach ($Item in $All) {
                # Determine if the name isn't safe to use
                If ([OZOGitHubRepository]::TestFullName($Item.nameWithOwner) -eq $false) {
                    throw ("The GitHub CLI returned a name that isn't valid: " + $Item.nameWithOwner)
                }
                # Determine if the repository passes the filters
                If (
                    @($Options.Include | Where-Object { $Item.name -like $_ }).Count -gt 0 -And
                    @($Options.Exclude | Where-Object { $Item.name -like $_ }).Count -eq 0 -And
                    ($Options.ExcludeArchived -eq $false -Or $Item.isArchived -eq $false) -And
                    ($Options.ExcludeForks -eq $false -Or $Item.isFork -eq $false)
                ) {
                    # Repository passes
                    $Item
                }
            }
        )
        # Determine if the filters left nothing
        If ($Selected.Count -eq 0) {
            # Filters left nothing, which is more likely a typing error than a wish
            throw ("None of the " + $All.Count + " repositories match -Include, -Exclude, -ExcludeArchived and -ExcludeForks.")
        }
        return @($Selected | Sort-Object -Property nameWithOwner)
    }
}

# MAIN
# Determine if the script was run rather than dot-sourced; the tests dot-source it to load the classes without backing anything up
If ($MyInvocation.InvocationName -ne ".") {
    [Hashtable] $Options = @{
        Destination     = $Destination
        Owner           = $Owner
        Repository      = $Repository
        Include         = $Include
        Exclude         = $Exclude
        ExcludeArchived = [Boolean]$ExcludeArchived
        ExcludeForks    = [Boolean]$ExcludeForks
        Protocol        = $Protocol
        Keep            = $Keep
        TimeoutMinutes  = $TimeoutMinutes
    }
    # Try to back up the repositories; an exception that escapes a class constructor ends only this statement, so without the Catch the script would carry on and exit 0
    Try {
        $Main = [Main]::new($Options,[Boolean]$WhatIfPreference,$PSCmdlet)
        # Success
    } Catch {
        # Failure; set the exit code and stop the script with the error
        $global:LASTEXITCODE = 1
        $PSCmdlet.ThrowTerminatingError($_)
    }
    # Write one result object per repository to the pipeline
    $Main.Results
    # Determine if anything failed
    If ($Main.Failed -eq $true) {
        # Something failed; exit with 1
        exit 1
    }
    # Nothing failed; exit with 0
    exit 0
}
