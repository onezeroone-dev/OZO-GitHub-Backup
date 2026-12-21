# Tests of whole runs, with real Git and local stand-ins for GitHub
BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOGitHubTestSupport.ps1")
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-github-backup.ps1")).ProviderPath
    Initialize-OZOTestWorld -Root (Get-Item -LiteralPath $TestDrive).FullName
    $script:One = Add-TestRemote -FullName "ozotest-zz/one"
    $null = Add-TestRemote -FullName "ozotest-zz/two"
    $null = Add-TestRemote -FullName "ozotest-zz/empty" -Empty
}

AfterAll { Restore-OZOTestWorld }

Describe "ozo-github-backup" {
    BeforeEach { Initialize-OZOTestCase }
    AfterEach {
        # Every test must leave no copy of a repository in the temporary folder, and no unfinished bundle or lock
        @(Get-ChildItem -LiteralPath $script:Temp -Filter "ozo-github-backup-*" -Force).Count | Should -Be 0
        @(Get-TestBundle | Where-Object { $_.Name -like "*.partial*" -or $_.Name -like "*.lock" }).Count | Should -Be 0
    }

    Context "The safety net" {
        It "refuses a network address, so no test can reach GitHub" {
            { Invoke-TestGit ls-remote "https://example.com/x.git" } | Should -Throw "*not allowed*"
        }
    }

    Context "Backing up" {
        It "makes a bundle that restores every branch and tag, and reports it" {
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Run.Code | Should -Be 0
            $Run.Results.Count | Should -Be 1
            $Result = $Run.Results[0]
            $Result.PSObject.TypeNames | Should -Contain "OZOGitHubBackupResult"
            @($Result.PSObject.Properties.Name) | Should -Be @("Repository", "Archived", "Status", "BundlePath", "BundleBytes", "Removed", "Messages")
            $Result.Status | Should -Be "BackedUp"
            $Result.Archived | Should -BeNullOrEmpty
            $Result.BundlePath | Should -Match ([Regex]::Escape($script:Destination) + '\\ozotest-zz\\one\\one_\d{8}T\d{6}Z\.bundle$')
            $Result.BundleBytes | Should -Be (Get-Item -LiteralPath $Result.BundlePath).Length
            $Restored = Join-Path -Path $script:Work -ChildPath ([Guid]::NewGuid().ToString("N"))
            $null = Invoke-TestGit clone --quiet --mirror $Result.BundlePath $Restored
            Get-TestRef -Path $Restored | Should -BeExactly (Get-TestRef -Path $script:One)
        }
        It "backs up over SSH" {
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one"; Protocol = "SSH" }
            $Run.Results[0].Status | Should -Be "BackedUp"
            [System.IO.File]::ReadAllText($env:OZO_TEST_CALLS) | Should -Match "clone --quiet --mirror git@github\.com:ozotest-zz/one\.git"
        }
        It "downloads nothing when nothing has changed" {
            $First = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            [System.IO.File]::WriteAllText($env:OZO_TEST_CALLS, "")
            $Second = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Second.Code | Should -Be 0
            $Second.Results[0].Status | Should -Be "Unchanged"
            $Second.Results[0].BundlePath | Should -Be $First.Results[0].BundlePath
            (Get-TestBundle).Count | Should -Be 1
            $Calls = [System.IO.File]::ReadAllText($env:OZO_TEST_CALLS)
            $Calls | Should -Match "ls-remote"
            $Calls | Should -Not -Match "clone"
        }
        It "sees a new commit, a new tag, a deleted branch and a new default branch" {
            $Remote = Add-TestRemote -FullName "ozotest-zz/changes"
            $Splat = @{ Repository = "ozotest-zz/changes" }
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
            Add-TestCommit -Remote $Remote -Text "second" -Branch "other"
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
            $null = Invoke-TestGit -C $Remote tag v2 main
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
            $null = Invoke-TestGit -C $Remote symbolic-ref HEAD refs/heads/other
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
            $null = Invoke-TestGit -C $Remote update-ref -d refs/heads/main
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "Unchanged"
            (Get-TestBundle).Count | Should -Be 5
        }
        It "keeps branches that differ only in case, and pull requests, but ignores a pull request's test merge" {
            $Remote = Add-TestRemote -FullName "ozotest-zz/case"
            $null = Invoke-TestGit -C $Remote update-ref refs/heads/Topic main
            $null = Invoke-TestGit -C $Remote pack-refs --all --prune
            Add-TestCommit -Remote $Remote -Text "second"
            $null = Invoke-TestGit -C $Remote update-ref refs/heads/topic main
            $null = Invoke-TestGit -C $Remote pack-refs --all --prune
            $null = Invoke-TestGit -C $Remote update-ref refs/pull/1/head main
            $null = Invoke-TestGit -C $Remote update-ref refs/pull/1/merge main
            $Splat = @{ Repository = "ozotest-zz/case" }
            $Result = (Invoke-Backup $Splat).Results[0]
            $Result.Status | Should -Be "BackedUp"
            $Heads = Invoke-TestGit bundle list-heads $Result.BundlePath
            @($Heads | Where-Object { $_ -clike "* refs/heads/Topic" }).Count | Should -Be 1
            @($Heads | Where-Object { $_ -clike "* refs/heads/topic" }).Count | Should -Be 1
            @($Heads | Where-Object { $_ -clike "* refs/pull/1/head" }).Count | Should -Be 1
            $null = Invoke-TestGit -C $Remote update-ref -d refs/pull/1/merge
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "Unchanged"
            $null = Invoke-TestGit -C $Remote update-ref -d refs/pull/1/head
            (Invoke-Backup $Splat).Results[0].Status | Should -Be "BackedUp"
        }
        It "wraps the reserved name <Name> so Windows accepts it" -ForEach @(@{ Name = "aux"; Folder = "~aux~" }, @{ Name = "con.x"; Folder = "~con.x~" }, @{ Name = "dot."; Folder = "~dot.~" }) {
            If ($Name -ne "dot.") {
                # The stand-in remote needs a reserved name itself, so map this one name elsewhere
                $null = Add-TestRemote -FullName ("ozotest-zz/mapped-" + $Name.Replace(".", "-"))
            } Else { $null = Add-TestRemote -FullName "ozotest-zz/mapped-dot-" }
            $Base = "file:///" + $script:Remotes.Replace("\", "/") + "/ozotest-zz/mapped-" + $Name.Replace(".", "-") + ".git"
            $null = Invoke-TestGit config --global ("url." + $Base + ".insteadOf") ("https://github.com/ozotest-zz/" + $Name + ".git")
            $Run = Invoke-Backup @{ Repository = ("ozotest-zz/" + $Name) }
            $Run.Results[0].Status | Should -Be "BackedUp"
            $Run.Results[0].BundlePath | Should -BeLike ("*\ozotest-zz\" + $Folder + "\" + $Folder + "_*.bundle")
            (Invoke-Backup @{ Repository = ("ozotest-zz/" + $Name) }).Results[0].Status | Should -Be "Unchanged"
        }
        It "warns about Git LFS" {
            $Remote = Add-TestRemote -FullName "ozotest-zz/lfs"
            Add-TestCommit -Remote $Remote -Text "*.bin filter=lfs diff=lfs merge=lfs -text" -File ".gitattributes"
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/lfs" }
            $Run.Code | Should -Be 0
            $Run.Results[0].Status | Should -Be "BackedUp"
            $Run.Results[0].Messages | Should -BeLike "*Git LFS*"
            $Run.Log | Should -BeLike "*Warning|ozotest-zz/lfs: *Git LFS*"
        }
        It "works when Git refuses to find a bare repository by itself, as Git 3.0 will by default" {
            $Remote = Add-TestRemote -FullName "ozotest-zz/explicit"
            Add-TestCommit -Remote $Remote -Text "*.bin filter=lfs diff=lfs merge=lfs -text" -File ".gitattributes"
            $Setting = @{ GIT_CONFIG_COUNT = "1"; GIT_CONFIG_KEY_0 = "safe.bareRepository"; GIT_CONFIG_VALUE_0 = "explicit" }
            Try {
                ForEach ($Name in $Setting.Keys) { [Environment]::SetEnvironmentVariable($Name, $Setting[$Name], "Process") }
                $Run = Invoke-Backup @{ Repository = "ozotest-zz/explicit" }
            } Finally {
                ForEach ($Name in $Setting.Keys) { Remove-Item -Path ("Env:\" + $Name) -ErrorAction SilentlyContinue }
            }
            $Run.Results[0].Status | Should -Be "BackedUp" -Because $Run.Log
            $Run.Results[0].Messages | Should -BeLike "*Git LFS*"
        }
        It "reports an empty repository, and keeps the bundles of one that became empty" {
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/empty" }
            $Run.Code | Should -Be 0
            $Run.Results[0].Status | Should -Be "Empty"
            $Run.Results[0].Messages.Count | Should -Be 0
            (Get-TestBundle).Count | Should -Be 0
            $Remote = Add-TestRemote -FullName "ozotest-zz/emptied"
            $null = Invoke-Backup @{ Repository = "ozotest-zz/emptied" }
            $null = Invoke-TestGit -C $Remote update-ref -d refs/heads/main
            $null = Invoke-TestGit -C $Remote update-ref -d refs/tags/v1
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/emptied" }
            $Run.Results[0].Status | Should -Be "Empty"
            $Run.Results[0].Messages | Should -BeLike "*now empty*"
            (Get-TestBundle).Count | Should -Be 1
        }
        It "ignores a repository that the environment points Git at" {
            $env:GIT_DIR = Join-Path -Path $script:Root -ChildPath "nowhere.git"
            Try { (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Status | Should -Be "BackedUp" } Finally { $env:GIT_DIR = $null }
        }
        It "works with a destination whose name has brackets and spaces" {
            $script:Destination = Join-Path -Path $script:Destination -ChildPath "My [1] backups"
            $null = [System.IO.Directory]::CreateDirectory($script:Destination)
            (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Status | Should -Be "BackedUp"
            (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Status | Should -Be "Unchanged"
        }
    }

    Context "Proving the bundle" {
        It "discards a bundle when <Mode> happens, and keeps every older one" -ForEach @(@{ Mode = "damage"; Text = "*restore the new bundle*" }, @{ Mode = "droptag"; Text = "*same branches and tags*" }, @{ Mode = "moveref"; Text = "*same branches and tags*" }) {
            $Remote = Add-TestRemote -FullName ("ozotest-zz/proof-" + $Mode)
            $Splat = @{ Repository = ("ozotest-zz/proof-" + $Mode); Keep = 1 }
            $First = Invoke-Backup $Splat
            # Older bundles that -Keep 1 would remove, if it removed anything before the new bundle is proved
            $Older = @("20200101", "20210101" | ForEach-Object { Join-Path -Path (Split-Path -Path $First.Results[0].BundlePath -Parent) -ChildPath ("proof-" + $Mode + "_" + $_ + "T000000Z.bundle") })
            ForEach ($Path in $Older) { [System.IO.File]::WriteAllText($Path, "x") }
            Add-TestCommit -Remote $Remote -Text "second"
            $env:OZO_TEST_GIT_MODE = $Mode
            $Run = Invoke-Backup $Splat
            $Run.Code | Should -Be 1
            $Run.Results[0].Status | Should -Be "Failed"
            $Run.Results[0].Messages | Should -BeLike $Text
            $Run.Results[0].BundlePath | Should -BeNullOrEmpty
            $Run.Results[0].Removed | Should -Be 0
            @(Get-TestBundle | ForEach-Object { $_.FullName }) | Should -Be ($Older + $First.Results[0].BundlePath)
        }
        It "replaces a newest bundle that can't be read, with a warning" {
            $First = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            [System.IO.File]::WriteAllText($First.Results[0].BundlePath, "not a bundle")
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Run.Code | Should -Be 0
            $Run.Results[0].Status | Should -Be "BackedUp"
            $Run.Results[0].Messages | Should -BeLike "*Unable to read the newest bundle*"
        }
    }

    Context "Keeping bundles" {
        BeforeEach {
            # Three old bundles, and files that aren't this repository's bundles
            $script:Folder = Join-Path -Path $script:Destination -ChildPath "ozotest-zz\one"
            $null = New-Item -ItemType Directory -Path $script:Folder -Force
            $script:Old = @("one_20200101T000000Z.bundle", "one_20210101T000000Z.bundle", "one_20220101T000000Z.bundle")
            $script:Others = @("notes.txt", "one_20200101T000000Z.bundle.txt", "one_mine.bundle", "one_two_20190101T000000Z.bundle", "my-one_20190101T000000Z.bundle")
            ForEach ($Name in ($script:Old + $script:Others)) { [System.IO.File]::WriteAllText((Join-Path -Path $script:Folder -ChildPath $Name), "x") }
        }
        It "removes only the oldest of its own bundles beyond -Keep, by the date in the name" {
            # Copying bundles to another drive can change their file times, so give them the opposite order
            0..2 | ForEach-Object { (Get-Item -LiteralPath (Join-Path -Path $script:Folder -ChildPath $script:Old[$_])).LastWriteTimeUtc = [DateTime]::UtcNow.AddDays(1 - $_) }
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one"; Keep = 2 }
            $Run.Results[0].Removed | Should -Be 2
            $Names = @(Get-TestBundle | ForEach-Object { $_.Name })
            $Names.Count | Should -Be 7
            $Names | Should -Contain "one_20220101T000000Z.bundle"
            $Names | Should -Contain (Split-Path -Path $Run.Results[0].BundlePath -Leaf)
            ForEach ($Name in $script:Others) { $Names | Should -Contain $Name }
        }
        It "only warns when an old bundle can't be removed" {
            $Handle = [System.IO.File]::Open((Join-Path -Path $script:Folder -ChildPath $script:Old[0]), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
            Try { $Run = Invoke-Backup @{ Repository = "ozotest-zz/one"; Keep = 1 } } Finally { $Handle.Dispose() }
            $Run.Code | Should -Be 0
            $Run.Results[0].Status | Should -Be "BackedUp"
            $Run.Results[0].Removed | Should -Be 2
            @($Run.Results[0].Messages | Where-Object { $_ -like ("Unable to remove the old bundle " + $script:Old[0] + "*") }).Count | Should -Be 1
        }
        It "keeps them all with -Keep 0" {
            (Invoke-Backup @{ Repository = "ozotest-zz/one"; Keep = 0 }).Results[0].Removed | Should -Be 0
            (Get-TestBundle).Count | Should -Be 9
        }
        It "keeps ten by default" {
            4..15 | ForEach-Object { [System.IO.File]::WriteAllText((Join-Path -Path $script:Folder -ChildPath ("one_202301{0:00}T000000Z.bundle" -f $_)), "x") }
            (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Removed | Should -Be 6
            @(Get-TestBundle | Where-Object { $_.Name -match '^one_\d{8}T\d{6}Z\.bundle$' }).Count | Should -Be 10
        }
        It "never removes the new bundle, even when an older one is dated in the future" {
            [System.IO.File]::WriteAllText((Join-Path -Path $script:Folder -ChildPath "one_20990101T000000Z.bundle"), "x")
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one"; Keep = 1 }
            Split-Path -Path $Run.Results[0].BundlePath -Leaf | Should -Be "one_20990101T000001Z.bundle"
            Test-Path -LiteralPath $Run.Results[0].BundlePath | Should -BeTrue
            $Run.Results[0].Removed | Should -Be 4
        }
        It "clears what an interrupted run left behind" {
            ForEach ($Name in @("one_20230101T000000Z.bundle.partial", "one_20230101T000000Z.bundle.partial.lock")) { [System.IO.File]::WriteAllText((Join-Path -Path $script:Folder -ChildPath $Name), "x") }
            (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Status | Should -Be "BackedUp"
        }
    }

    Context "Copies that a killed run left in the temporary folder" {
        BeforeEach {
            $script:Dead = Join-Path -Path $script:Temp -ChildPath ("ozo-github-backup-" + [Guid]::NewGuid().ToString("N"))
            $script:DeadFile = Join-Path -Path $script:Dead -ChildPath "mirror.git\object"
            $null = New-Item -ItemType Directory -Path (Split-Path -Path $script:DeadFile -Parent)
            [System.IO.File]::WriteAllText($script:DeadFile, "x")
        }
        It "removes one, read-only files included, <Case>" -ForEach @(@{ Case = "without a lock file"; Stale = $false }, @{ Case = "with the lock file that a power cut left"; Stale = $true }) {
            Set-ItemProperty -LiteralPath $script:DeadFile -Name IsReadOnly -Value $true
            If ($Stale -eq $true) { [System.IO.File]::WriteAllText(($script:Dead + ".lock"), "") }
            # Nothing has to be downloaded for the clean-up to happen
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/empty" }
            $Run.Code | Should -Be 0
            Test-Path -LiteralPath $script:Dead | Should -BeFalse
            Test-Path -LiteralPath ($script:Dead + ".lock") | Should -BeFalse
        }
        It "leaves the copy of a run that is still working" {
            $Lock = [System.IO.FileStream]::new(($script:Dead + ".lock"), [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None, 1, [System.IO.FileOptions]::DeleteOnClose)
            Try {
                $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
                $Run.Results[0].Status | Should -Be "BackedUp"
                $Run.Log | Should -Not -Match "Warning"
                Test-Path -LiteralPath $script:DeadFile | Should -BeTrue
            } Finally { $Lock.Dispose(); Remove-Item -LiteralPath $script:Dead -Recurse -Force }
        }
        It "removes nothing with -WhatIf" {
            $null = Invoke-Backup @{ Repository = "ozotest-zz/one"; WhatIf = $true }
            Test-Path -LiteralPath $script:DeadFile | Should -BeTrue
            Remove-Item -LiteralPath $script:Dead -Recurse -Force
        }
        It "leaves links and other names alone" {
            $Target = Join-Path -Path $script:Work -ChildPath ([Guid]::NewGuid().ToString("N"))
            $Link = Join-Path -Path $script:Temp -ChildPath ("ozo-github-backup-" + [Guid]::NewGuid().ToString("N"))
            $Other = Join-Path -Path $script:Temp -ChildPath "ozo-github-backup-notes"
            ForEach ($Folder in @($Target, $Other)) { $null = New-Item -ItemType Directory -Path $Folder; [System.IO.File]::WriteAllText((Join-Path -Path $Folder -ChildPath "keep"), "x") }
            $null = New-Item -ItemType Junction -Path $Link -Target $Target
            $null = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            Test-Path -LiteralPath $Link | Should -BeTrue
            Test-Path -LiteralPath (Join-Path -Path $Target -ChildPath "keep") | Should -BeTrue
            Test-Path -LiteralPath (Join-Path -Path $Other -ChildPath "keep") | Should -BeTrue
            Test-Path -LiteralPath $script:Dead | Should -BeFalse
            [System.IO.Directory]::Delete($Link)
            Remove-Item -LiteralPath $Other -Recurse -Force
        }
        It "only warns when it can't remove one" {
            $Handle = [System.IO.File]::Open($script:DeadFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
            Try { $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" } } Finally { $Handle.Dispose(); Remove-Item -LiteralPath $script:Dead -Recurse -Force }
            $Run.Code | Should -Be 0
            $Run.Results[0].Status | Should -Be "BackedUp"
            $Run.Log | Should -Match ("Warning\|Unable to remove " + [Regex]::Escape($script:Dead))
        }
        It "holds the lock beside a folder while it removes it" {
            Function global:Remove-Item {
                [CmdletBinding(SupportsShouldProcess = $true)] Param ([String]$LiteralPath, [Switch]$Recurse, [Switch]$Force)
                If ($LiteralPath -match 'ozo-github-backup-[0-9a-f]{32}\z') {
                    $Outcome = "missing"
                    If ([System.IO.File]::Exists($LiteralPath + ".lock")) {
                        Try { [System.IO.File]::Open(($LiteralPath + ".lock"), "Open", "ReadWrite", "ReadWrite, Delete").Dispose(); $Outcome = "opened" } Catch { $Outcome = "refused" }
                    }
                    [System.IO.File]::AppendAllText($env:OZO_TEST_CALLS, ("removal " + $Outcome + "`n"))
                }
                Microsoft.PowerShell.Management\Remove-Item @PSBoundParameters
            }
            Try { $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" } } Finally { Microsoft.PowerShell.Management\Remove-Item -LiteralPath "Function:\Remove-Item" }
            $Run.Results[0].Status | Should -Be "BackedUp"
            # The leftover, then this run's own folder
            @([System.IO.File]::ReadAllLines($env:OZO_TEST_CALLS) | Where-Object { $_ -like "removal *" }) | Should -Be @("removal refused", "removal refused")
        }
        It "leaves <_> alone" -ForEach @("ozo-github-backup-0123456789abcdef0123456789abcdef-old", "my-ozo-github-backup-0123456789abcdef0123456789abcdef") {
            $Other = Join-Path -Path $script:Temp -ChildPath $_
            $null = New-Item -ItemType Directory -Path $Other
            [System.IO.File]::WriteAllText((Join-Path -Path $Other -ChildPath "keep"), "x")
            Try {
                $null = Invoke-Backup @{ Repository = "ozotest-zz/empty" }
                Test-Path -LiteralPath (Join-Path -Path $Other -ChildPath "keep") | Should -BeTrue
                Test-Path -LiteralPath $script:Dead | Should -BeFalse
            } Finally { Remove-Item -LiteralPath $Other -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    Context "Listing an owner's repositories" {
        It "backs up archived repositories and forks, and says which are archived" {
            Write-TestListing @{ FullName = "ozotest-zz/one"; Archived = $true }, @{ FullName = "ozotest-zz/two"; Fork = $true }
            $Run = Invoke-Backup @{ Owner = "ozotest-zz" }
            $Run.Code | Should -Be 0
            @($Run.Results | ForEach-Object { $_.Repository + "=" + $_.Archived + "=" + $_.Status }) | Should -Be @("ozotest-zz/one=True=BackedUp", "ozotest-zz/two=False=BackedUp")
            [System.IO.File]::ReadAllText($env:OZO_TEST_CALLS) | Should -Match "gh repo list ozotest-zz --limit 100000 --json"
        }
        It "applies <Name>" -ForEach @(
            @{ Name = "-Include"; Splat = @{ Include = "ONE", "x*" }; Expected = @("one") }
            @{ Name = "-Exclude"; Splat = @{ Exclude = "o*" }; Expected = @("two", "zed") }
            @{ Name = "-ExcludeArchived"; Splat = @{ ExcludeArchived = $true }; Expected = @("two", "zed") }
            @{ Name = "-ExcludeForks"; Splat = @{ ExcludeForks = $true }; Expected = @("one", "zed") }
        ) {
            Write-TestListing @{ FullName = "ozotest-zz/one"; Archived = $true }, @{ FullName = "ozotest-zz/two"; Fork = $true }, @{ FullName = "ozotest-zz/zed" }
            $Run = Invoke-Backup (@{ Owner = "ozotest-zz"; WhatIf = $true } + $Splat)
            @($Run.Results | ForEach-Object { $_.Repository.Split("/")[1] }) | Should -Be $Expected
        }
        It "backs up a repository once when -Owner and -Repository both name it, in any case, whatever the filters" {
            Write-TestListing @{ FullName = "ozotest-zz/one" }, @{ FullName = "ozotest-zz/two" }
            $Run = Invoke-Backup @{ Owner = "ozotest-zz"; Exclude = "two"; Repository = "OZOTEST-ZZ/One", "ozotest-zz/two" }
            @($Run.Results | ForEach-Object { $_.Repository }) | Should -Be @("ozotest-zz/one", "ozotest-zz/two")
        }
        It "fails, not quietly succeeds, when <Case>" -ForEach @(
            @{ Case = "there are no repositories"; Items = @(); Splat = @{}; Text = "*found no repositories*" }
            @{ Case = "the filters leave none"; Items = @(@{ FullName = "ozotest-zz/one" }); Splat = @{ Include = "typo*" }; Text = "*None of the 1 repositories*" }
            @{ Case = "a name isn't safe"; Items = @(@{ FullName = "ozotest-zz/..\..\evil" }); Splat = @{}; Text = "*isn't valid*" }
        ) {
            If ($Items.Count -gt 0) { Write-TestListing $Items }
            $Run = Invoke-Backup (@{ Owner = "ozotest-zz"; Repository = "ozotest-zz/two" } + $Splat)
            $Run.Code | Should -Be 1
            $Run.Results[0].Repository | Should -Be "ozotest-zz/*"
            $Run.Results[0].Status | Should -Be "Failed"
            $Run.Results[0].Messages | Should -BeLike $Text
            # The repository named exactly is still backed up
            $Run.Results[1].Status | Should -Be "BackedUp"
        }
        It "backs up nothing from a listing that <Case>" -ForEach @(@{ Case = "gh didn't finish"; Code = "4"; Json = $null }, @{ Case = "is cut off"; Code = $null; Json = '[{"name":"one","nameWithOwner":"ozotest-zz/one","isArch' }) {
            Write-TestListing @{ FullName = "ozotest-zz/one" }
            If ($null -ne $Json) { [System.IO.File]::WriteAllText($env:OZO_TEST_GH_JSON, $Json) }
            If ($null -ne $Code) { $env:OZO_TEST_GH_CODE = $Code; $env:OZO_TEST_GH_PARTIAL = "1" }
            $Run = Invoke-Backup @{ Owner = "ozotest-zz" }
            $Run.Code | Should -Be 1
            @($Run.Results | ForEach-Object { $_.Repository + "=" + $_.Status }) | Should -Be @("ozotest-zz/*=Failed")
            (Get-TestBundle).Count | Should -Be 0
        }
        It "carries on with the other owners when one can't be listed" {
            Write-TestListing @{ FullName = "ozotest-zz/one" }
            $env:OZO_TEST_GH_FAIL_OWNER = "ozotest-bad"
            $Run = Invoke-Backup @{ Owner = "ozotest-bad", "ozotest-zz" }
            $Run.Code | Should -Be 1
            @($Run.Results | ForEach-Object { $_.Repository + "=" + $_.Status }) | Should -Be @("ozotest-bad/*=Failed", "ozotest-zz/one=BackedUp")
        }
        It "reports gh's error without the credentials in it" {
            $env:OZO_TEST_GH_CODE = "4"
            $Run = Invoke-Backup @{ Owner = "ozotest-zz" }
            $Run.Code | Should -Be 1
            $Run.Results[0].Messages | Should -BeLike "*exit code 4*https://`*`*`*@api.github.com*"
            $Run.Log | Should -Not -Match "s3cret"
        }
    }

    Context "Failures and checks" {
        It "carries on after one repository fails, and exits with 1" {
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/missing", "ozotest-zz/one" }
            $Run.Code | Should -Be 1
            @($Run.Results | ForEach-Object { $_.Status }) | Should -Be @("Failed", "BackedUp")
            $Run.Log | Should -Match "Error\|ozotest-zz/missing: Unable to read the repository from GitHub"
            $Run.Log | Should -Match "Error\|Process complete: 1 BackedUp, 1 Failed\."
        }
        It "stops before any work when <Case>" -ForEach @(
            @{ Case = "nothing is named"; Splat = @{}; Text = "Nothing to back up" }
            @{ Case = "an owner isn't valid"; Splat = @{ Owner = "--help" }; Text = "Not a valid GitHub user" }
            @{ Case = "a repository has no owner"; Splat = @{ Repository = "one" }; Text = "Not a valid repository name" }
            @{ Case = "a repository climbs folders"; Splat = @{ Repository = "ozotest-zz/.." }; Text = "Not a valid repository name" }
        ) {
            $Run = Invoke-Backup $Splat
            $Run.Code | Should -Be 1
            $Run.Results.Count | Should -Be 0
            $Run.Log | Should -Match ("Error\|" + $Text)
            [System.IO.File]::ReadAllText($env:OZO_TEST_CALLS) | Should -BeNullOrEmpty
        }
        It "masks a password that was pasted into -<Name>" -ForEach @(@{ Name = "Repository" }, @{ Name = "Owner" }) {
            $Run = Invoke-Backup @{ $Name = "https://user:s3cret@github.com/ozotest-zz/one.git" }
            $Run.Code | Should -Be 1
            $Run.Log | Should -Match "Error\|Not a valid"
            $Run.Log | Should -Not -Match "s3cret"
        }
        It "stops when the destination doesn't exist, and doesn't create it" {
            $script:Destination = Join-Path -Path $script:Destination -ChildPath "unplugged"
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Run.Code | Should -Be 1
            $Run.Log | Should -Match "destination folder doesn't exist"
            Test-Path -LiteralPath $script:Destination | Should -BeFalse
            # For AfterEach
            $script:Destination = Split-Path -Path $script:Destination -Parent
        }
        It "fails when Git lists some branches and then fails" {
            $env:OZO_TEST_GIT_MODE = "lsfail"
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Run.Code | Should -Be 1
            $Run.Results[0].Status | Should -Be "Failed"
            (Get-TestBundle).Count | Should -Be 0
        }
        It "needs git, and needs gh only for -Owner" {
            $Path = $env:PATH
            $Folder = Join-Path -Path $script:Root -ChildPath "gitonly"
            $null = New-Item -ItemType Directory -Path $Folder -Force
            Try {
                # Keep what the real Git needs, but no folder that has git or gh
                $env:PATH = $Folder + ";" + (@($Path.Split(";") | Where-Object { $_ -ne "" -and (Test-Path -LiteralPath (Join-Path -Path $_ -ChildPath "git.exe")) -eq $false -and (Test-Path -LiteralPath (Join-Path -Path $_ -ChildPath "gh.exe")) -eq $false }) -join ";")
                $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
                $Run.Code | Should -Be 1
                $Run.Log | Should -Match "git\.exe\) isn't installed"
                Copy-Item -LiteralPath (Join-Path -Path $script:Bin -ChildPath "git.exe") -Destination $Folder
                [System.IO.File]::WriteAllText($env:OZO_TEST_LOG, "")
                $Run = Invoke-Backup @{ Owner = "ozotest-zz" }
                $Run.Code | Should -Be 1
                $Run.Log | Should -Match "gh\.exe\) isn't installed"
                # The real Git finds its own helpers through the PATH, so put its folder back after the stand-ins; gh stays missing
                $env:PATH = $env:PATH + ";" + (Split-Path -Path $env:OZO_TEST_GIT_REAL -Parent)
                Get-Command -Name "gh.exe" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
                $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
                $Run.Results[0].Status | Should -Be "BackedUp" -Because ($Run.Results[0].Messages -join " ")
            } Finally { $env:PATH = $Path }
        }
        It "keeps every other run out of the destination while it works" {
            $env:OZO_TEST_LOCK = Join-Path -Path $script:Destination -ChildPath ".ozo-github-backup.lock"
            $env:OZO_TEST_GIT_MODE = "checklock"
            (Invoke-Backup @{ Repository = "ozotest-zz/one" }).Results[0].Status | Should -Be "BackedUp"
            $Calls = [System.IO.File]::ReadAllText($env:OZO_TEST_CALLS)
            $Calls | Should -Match "(?m)^lock refused"
            $Calls | Should -Not -Match "(?m)^lock (opened|missing)"
            # Once while downloading and once while checking the bundle
            [Regex]::Matches($Calls, "(?m)^templock refused").Count | Should -Be 2
            $Calls | Should -Not -Match "(?m)^templock (opened|missing)"
        }
        It "stops when another run holds the lock" {
            $Lock = [System.IO.FileStream]::new((Join-Path -Path $script:Destination -ChildPath ".ozo-github-backup.lock"), [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None, 1, [System.IO.FileOptions]::DeleteOnClose)
            Try {
                $Run = Invoke-Backup @{ Repository = "ozotest-zz/one" }
                $Run.Code | Should -Be 1
                $Run.Log | Should -Match "Unable to lock"
                (Get-TestBundle | Where-Object { $_.Name -like "*.bundle*" }) | Should -BeNullOrEmpty
            } Finally { $Lock.Dispose() }
        }
        It "writes nothing with -WhatIf, but says what has changed" {
            $null = Invoke-Backup @{ Repository = "ozotest-zz/one" }
            $Before = @(Get-TestBundle | ForEach-Object { $_.FullName })
            $Run = Invoke-Backup @{ Repository = "ozotest-zz/one", "ozotest-zz/two"; WhatIf = $true }
            $Run.Code | Should -Be 0
            @($Run.Results | ForEach-Object { $_.Status }) | Should -Be @("Unchanged", "Declined")
            @(Get-TestBundle | ForEach-Object { $_.FullName }) | Should -Be $Before
            Test-Path -LiteralPath (Join-Path -Path $script:Destination -ChildPath "ozotest-zz\two") | Should -BeFalse
        }
    }
}

Describe "ozo-github-backup in a new process with -File" {
    BeforeAll {
        # Runs the script in a child of the given edition and returns its exit code
        Function Invoke-Child {
            Param ([String]$Edition, [String[]]$Arguments)
            $Exe = Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\powershell.exe"
            $Saved = $env:PSModulePath
            Try {
                If ($Edition -eq "7") {
                    $Exe = (Get-Command -Name "pwsh.exe" -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
                } Else {
                    # Windows PowerShell must not load PowerShell 7's own modules
                    $env:PSModulePath = (@($env:PSModulePath.Split(";") | Select-Object -First 2) + @((Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\Modules"))) -join ";"
                }
                $ErrorActionPreference = "Continue"
                $Output = @(& $Exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $script:ScriptPath @Arguments 2>&1 | ForEach-Object { [String]$_ })
                return [PSCustomObject]@{ Code = $LASTEXITCODE; Output = ($Output -join "`n") }
            } Finally { $env:PSModulePath = $Saved }
        }
    }
    BeforeEach { Initialize-OZOTestCase }
    It "exits with 0 and splits a comma-joined list, in PowerShell <_>" -ForEach @("5.1", "7") {
        $Child = Invoke-Child -Edition $_ -Arguments @("-Destination", $script:Destination, "-Repository", "ozotest-zz/one,ozotest-zz/two")
        $Child.Code | Should -Be 0 -Because $Child.Output
        (Get-TestBundle).Count | Should -Be 2
        [System.IO.File]::ReadAllText($env:OZO_TEST_LOG) | Should -Match "Process complete: 2 BackedUp"
    }
    It "exits with 1 when a repository fails, in PowerShell <_>" -ForEach @("5.1", "7") {
        $Child = Invoke-Child -Edition $_ -Arguments @("-Destination", $script:Destination, "-Repository", "ozotest-zz/missing")
        $Child.Code | Should -Be 1
        [System.IO.File]::ReadAllText($env:OZO_TEST_LOG) | Should -Match "1 Failed"
    }
    It "exits with 1 when -Confirm can't prompt, in PowerShell <_>" -ForEach @("5.1", "7") {
        # -File can't pass -Confirm to a prompt in a non-interactive session; the repository fails instead of hanging
        $Child = Invoke-Child -Edition $_ -Arguments @("-Destination", $script:Destination, "-Repository", "ozotest-zz/one", "-Confirm")
        $Child.Code | Should -Be 1
        (Get-TestBundle).Count | Should -Be 0
        [System.IO.File]::ReadAllText($env:OZO_TEST_LOG) | Should -Match "Error\|ozotest-zz/one:"
    }
    It "exits with 1 on an unexpected error, in PowerShell <_>" -ForEach @("5.1", "7") {
        $env:OZO_TEST_LOGGER_THROW = "1"
        $Child = Invoke-Child -Edition $_ -Arguments @("-Destination", $script:Destination, "-Repository", "ozotest-zz/one")
        $Child.Code | Should -Be 1
        $Child.Output | Should -Match "the logger broke"
    }
}
