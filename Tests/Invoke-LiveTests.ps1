<#
    .SYNOPSIS
    Runs the opt-in live tests of ozo-github-backup against GitHub.
    .DESCRIPTION
    Runs Tests\Live\Live.Tests.ps1, which backs up one real repository to a temporary folder over HTTPS and SSH, compares the bundle with GitHub, and checks that a repository that doesn't exist fails without a prompt. It only reads from GitHub, with the access of the account that runs it. Invoke-UnitTests.ps1 never runs these tests.

    The tests need Git, the GitHub CLI signed in, the OZOLogger module, and the development OZO module cloned beside this repository. They fail, rather than skip, when something is missing. The script exits with 0 only when the whole run passed; otherwise with the number of failed tests, containers and blocks (at least 1).
    .PARAMETER Owner
    Specifies the GitHub user or organization. The default is onezeroone-dev.
    .PARAMETER Name
    Specifies the repository to back up, without the owner. A small one is best. The default is OZOLogger-PowerShell-Module.
    .PARAMETER Protocol
    Specifies the protocols to test. The default is HTTPS and SSH.
    .PARAMETER Output
    Specifies the Pester output verbosity: None, Normal, Detailed or Diagnostic. The default is Detailed.
    .EXAMPLE
    pwsh -NoProfile -File .\Tests\Invoke-LiveTests.ps1
    Runs the live tests in PowerShell 7.
    .EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-LiveTests.ps1 -Protocol HTTPS
    Runs the live tests in Windows PowerShell 5.1, over HTTPS only.
#>

# Parameters
[CmdletBinding()]
Param (
    [Parameter(Mandatory = $false)][ValidateNotNullOrEmpty()][String]$Owner = "onezeroone-dev",
    [Parameter(Mandatory = $false)][ValidateNotNullOrEmpty()][String]$Name = "OZOLogger-PowerShell-Module",
    [Parameter(Mandatory = $false)][ValidateSet("HTTPS", "SSH")][String[]]$Protocol = @("HTTPS", "SSH"),
    [Parameter(Mandatory = $false)][ValidateSet("None", "Normal", "Detailed", "Diagnostic")][String]$Output = "Detailed"
)
# Import Pester 5.5 or later; Windows PowerShell 5.1 ships with Pester 3.4
Import-Module -Name Pester -MinimumVersion 5.5.0 -ErrorAction Stop
# Pass the settings to the test file as container data
$Configuration = New-PesterConfiguration
$Configuration.Run.Container = New-PesterContainer -Path (Join-Path -Path $PSScriptRoot -ChildPath "Live\Live.Tests.ps1") -Data @{ Owner = $Owner; Name = $Name; Protocol = $Protocol }
$Configuration.Run.PassThru = $true
$Configuration.Output.Verbosity = $Output
# Run the tests
$Result = Invoke-Pester -Configuration $Configuration
# Determine if the run did not pass
If ($Result.Result -ne "Passed") {
    # Run did not pass; exit with the number of failed tests, containers and blocks, and at least 1
    exit ([Math]::Max(1, ($Result.FailedCount + $Result.FailedContainersCount + $Result.FailedBlocksCount)))
}
# Run passed; exit with 0
exit 0
