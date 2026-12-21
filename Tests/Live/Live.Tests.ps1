# Live tests against GitHub; run them with Tests\Invoke-LiveTests.ps1
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSReviewUnusedParameter", "", Justification = "Pester passes the parameters to the BeforeAll and It blocks.")]
Param (
    [Parameter(Mandatory = $true)][String]$Owner,
    [Parameter(Mandatory = $true)][String]$Name,
    [Parameter(Mandatory = $true)][String[]]$Protocol
)

BeforeAll {
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-github-backup.ps1")).ProviderPath
    $script:FullName = $Owner + "/" + $Name
    # Use the development OZO module, cloned beside this repository
    $script:SavedModulePath = $env:PSModulePath
    $env:PSModulePath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\..\OZO-PowerShell-Module")).ProviderPath + ";" + $env:PSModulePath
    # Fail, rather than skip, when something is missing
    ForEach ($Program in @("git.exe", "gh.exe")) { $null = Get-Command -Name $Program -CommandType Application -ErrorAction Stop }
    # Runs the script and returns Results and Code
    Function Invoke-LiveBackup {
        Param ([Hashtable]$Parameters)
        $global:LASTEXITCODE = -999
        $Results = @(& $script:ScriptPath -Destination $script:Destination @Parameters)
        return [PSCustomObject]@{ Results = $Results; Code = $global:LASTEXITCODE }
    }
    # Returns the refs in a listing as sorted "hash name" lines, without HEAD, tag targets and test merges
    Function Get-LiveRef {
        Param ([String[]]$Line)
        return @($Line | ForEach-Object { $_ -replace '\s+', ' ' } | Where-Object { $_ -match '^[0-9a-f]{40,64} refs/' -and $_ -notmatch '\^\{\}$|refs/pull/\d+/merge$' } | Sort-Object -CaseSensitive)
    }
}

AfterAll {
    $env:PSModulePath = $script:SavedModulePath
    # Git marks its object files read-only, and Pester can't delete a read-only file
    Get-ChildItem -LiteralPath (Get-Item -LiteralPath $TestDrive).FullName -Recurse -File -Force | Where-Object { $_.IsReadOnly -eq $true } | ForEach-Object { $_.IsReadOnly = $false }
}

Describe "ozo-github-backup against GitHub" {
    BeforeEach {
        $script:Destination = Join-Path -Path (Get-Item -LiteralPath $TestDrive).FullName -ChildPath ([Guid]::NewGuid().ToString("N"))
        $null = New-Item -ItemType Directory -Path $script:Destination
    }
    It "backs up a repository over <_> to a bundle that restores to what GitHub has, then finds it unchanged" -ForEach $Protocol {
        $Run = Invoke-LiveBackup @{ Repository = $script:FullName; Protocol = $_ }
        $Run.Code | Should -Be 0 -Because ($Run.Results.Messages -join " ")
        $Run.Results[0].Status | Should -Be "BackedUp"
        $Restored = Join-Path -Path $script:Destination -ChildPath "restored.git"
        & git.exe clone --quiet --mirror $Run.Results[0].BundlePath $Restored
        $LASTEXITCODE | Should -Be 0
        $GitHub = Get-LiveRef -Line (& git.exe ls-remote ("https://github.com/" + $script:FullName + ".git"))
        $GitHub.Count | Should -BeGreaterThan 0
        Get-LiveRef -Line (& git.exe -C $Restored for-each-ref "--format=%(objectname) %(refname)") | Should -Be $GitHub
        (Invoke-LiveBackup @{ Repository = $script:FullName; Protocol = $_ }).Results[0].Status | Should -Be "Unchanged"
    }
    It "lists the owner's repositories with the GitHub CLI" {
        $Run = Invoke-LiveBackup @{ Owner = $Owner; Include = $Name; WhatIf = $true }
        $Run.Code | Should -Be 0 -Because ($Run.Results.Messages -join " ")
        $Run.Results.Count | Should -Be 1
        $Run.Results[0].Repository | Should -Be $script:FullName
        $Run.Results[0].Archived | Should -BeOfType [Boolean]
        $Run.Results[0].Status | Should -Be "Declined"
    }
    It "fails without a prompt over <_> when the repository doesn't exist" -ForEach $Protocol {
        $Timer = [Diagnostics.Stopwatch]::StartNew()
        $Run = Invoke-LiveBackup @{ Repository = ($Owner + "/ozotest-zz-no-such-repository"); Protocol = $_; TimeoutMinutes = 1 }
        $Run.Code | Should -Be 1
        $Run.Results[0].Messages | Should -BeLike "Unable to read the repository from GitHub*not found*"
        # A prompt would wait until the time-out
        $Timer.Elapsed.TotalSeconds | Should -BeLessThan 50
    }
}
