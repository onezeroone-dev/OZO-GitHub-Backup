<#
    .SYNOPSIS
    Test support for ozo-github-backup: local stand-ins for GitHub, gh and OZOLogger.
    .DESCRIPTION
    Dot-source this file in a BeforeAll block, then call Initialize-OZOTestWorld, and call Restore-OZOTestWorld in AfterAll. It keeps the tests away from GitHub in three ways:

    - Git's global configuration is a test file that maps GitHub's HTTPS and SSH addresses to bare repositories in the TestDrive, and refuses every protocol but local files. Git's system configuration is off.
    - gh.exe and git.exe are found first in a TestDrive folder. gh.exe prints a file; git.exe passes everything to the real Git, and can damage its work on request (OZO_TEST_GIT_MODE).
    - The OZO module is the development one, cloned beside this repository, and OZOLogger is a fake that writes to a file.
#>

# Initialize-OZOTestWorld function
Function Initialize-OZOTestWorld {
    <#
        .SYNOPSIS
        Builds the stand-ins under Root and points this process's environment at them.
    #>
    Param ([Parameter(Mandatory = $true)][String]$Root)
    # Save the environment
    $script:SavedEnvironment = @{}
    ForEach ($Name in @("PATH", "PSModulePath", "GIT_CONFIG_GLOBAL", "GIT_CONFIG_NOSYSTEM", "GIT_ASKPASS", "GIT_SSH_COMMAND", "GIT_SSH", "GIT_DIR", "OZO_TEST_GIT_REAL", "OZO_TEST_GIT_MODE", "OZO_TEST_GH_JSON", "OZO_TEST_GH_CODE", "OZO_TEST_GH_PARTIAL", "OZO_TEST_GH_FAIL_OWNER", "OZO_TEST_LOCK", "OZO_TEST_LOGGER_THROW", "OZO_TEST_CALLS", "OZO_TEST_LOG", "TEMP", "TMP")) {
        $script:SavedEnvironment[$Name] = [Environment]::GetEnvironmentVariable($Name, "Process")
    }
    $script:Root = $Root
    $script:Remotes = Join-Path -Path $Root -ChildPath "remotes"
    $script:Work = Join-Path -Path $Root -ChildPath "work"
    $script:Bin = Join-Path -Path $Root -ChildPath "bin"
    $script:Temp = Join-Path -Path $Root -ChildPath "temp"
    ForEach ($Folder in @($script:Remotes, $script:Work, $script:Bin, $script:Temp)) { $null = New-Item -ItemType Directory -Path $Folder -Force }
    # Find the development OZO module
    $OZORepository = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\..\OZO-PowerShell-Module")).ProviderPath
    # Write the fake OZOLogger; nothing runs while it loads
    $Logger = Join-Path -Path $Root -ChildPath "modules\OZOLogger"
    $null = New-Item -ItemType Directory -Path $Logger -Force
    [System.IO.File]::WriteAllText((Join-Path -Path $Logger -ChildPath "OZOLogger.psm1"), 'Function New-OZOLogger { If ($env:OZO_TEST_LOGGER_THROW) { throw "the logger broke" }; $Logger = [PSCustomObject]@{}; $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ($Message, $Level) [System.IO.File]::AppendAllText($env:OZO_TEST_LOG, ($Level + "|" + $Message + "`r`n")) }; $Logger }')
    [System.IO.File]::WriteAllText((Join-Path -Path $Logger -ChildPath "OZOLogger.psd1"), "@{ RootModule = 'OZOLogger.psm1'; ModuleVersion = '1.2.1'; GUID = 'bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3'; FunctionsToExport = 'New-OZOLogger' }")
    $env:PSModulePath = (Split-Path -Path $Logger -Parent) + ";" + $OZORepository + ";" + $env:PSModulePath
    # Compile the stand-in programs with the compiler that comes with Windows
    $Compiler = Join-Path -Path ([Environment]::GetFolderPath("Windows")) -ChildPath "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
    $Source = Join-Path -Path $Root -ChildPath "fake.cs"
    [System.IO.File]::WriteAllText($Source, @'
using System; using System.Diagnostics; using System.IO;
static class Fake {
    static string E(string n) { return Environment.GetEnvironmentVariable(n) ?? ""; }
    static int Real(string a) {
        var i = new ProcessStartInfo(E("OZO_TEST_GIT_REAL"), a); i.UseShellExecute = false;
        using (var p = Process.Start(i)) { p.WaitForExit(); return p.ExitCode; }
    }
    static int Main(string[] args) {
        string self = Path.GetFileNameWithoutExtension(Process.GetCurrentProcess().MainModule.FileName).ToLowerInvariant();
        string all = string.Join(" ", args);
        File.AppendAllText(E("OZO_TEST_CALLS"), self + " " + all + "\r\n");
        if (self == "gh") {
            int code = 0; int.TryParse(E("OZO_TEST_GH_CODE"), out code);
            string bad = E("OZO_TEST_GH_FAIL_OWNER");
            if (bad != "" && Array.IndexOf(args, bad) >= 0) { code = 4; }
            if (code != 0 && E("OZO_TEST_GH_PARTIAL") != "") { Console.Out.Write(File.ReadAllText(E("OZO_TEST_GH_JSON"))); }
            if (code != 0) { Console.Error.WriteLine("HTTP 401 at https://someone:s3cret@api.github.com/graphql"); return code; }
            Console.Out.Write(File.ReadAllText(E("OZO_TEST_GH_JSON"))); return 0;
        }
        string mode = E("OZO_TEST_GIT_MODE");
        if (mode == "hang") { System.Threading.Thread.Sleep(60000); return 0; }
        if (mode == "checklock" && all.Contains("clone")) {
            // A second run would open the lock like this; a lock that shares would let it in
            string outcome = "opened";
            try { using (new FileStream(E("OZO_TEST_LOCK"), FileMode.Open, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete)) { } }
            catch (FileNotFoundException) { outcome = "missing"; } catch (IOException) { outcome = "refused"; }
            File.AppendAllText(E("OZO_TEST_CALLS"), "lock " + outcome + "\r\n");
            // The same for the lock beside the temporary folder
            string[] beside = Directory.GetFiles(Path.GetTempPath(), "ozo-github-backup-*.lock");
            outcome = beside.Length == 1 ? "opened" : "missing";
            if (beside.Length == 1) {
                try { using (new FileStream(beside[0], FileMode.Open, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete)) { } }
                catch (IOException) { outcome = "refused"; }
            }
            File.AppendAllText(E("OZO_TEST_CALLS"), "templock " + outcome + "\r\n");
        }
        string line = Environment.CommandLine;
        int end = line[0] == '"' ? line.IndexOf('"', 1) + 1 : line.IndexOf(' ');
        int result = Real(line.Substring(end).TrimStart());
        if (mode == "lsfail" && all.Contains("ls-remote")) { return 128; }
        if (mode == "damage" && all.Contains("bundle create")) {
            string file = Array.Find(args, x => x.EndsWith(".partial"));
            byte[] b = File.ReadAllBytes(file); int at = b.Length - 40; b[at] ^= 0xFF; b[at + 1] ^= 0xFF; File.WriteAllBytes(file, b);
        }
        if (mode == "droptag" && all.Contains("clone") && args[args.Length - 1].EndsWith("restored.git")) {
            Real("-C \"" + args[args.Length - 1] + "\" update-ref -d refs/tags/v1");
        }
        if (mode == "moveref" && all.Contains("clone") && args[args.Length - 1].EndsWith("restored.git")) {
            Real("-C \"" + args[args.Length - 1] + "\" update-ref refs/tags/v1 refs/heads/main");
        }
        return result;
    }
}
'@)
    $env:OZO_TEST_GIT_REAL = (Get-Command -Name "git.exe" -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    ForEach ($Name in @("git", "gh")) {
        $Output = & $Compiler /nologo ("/out:" + (Join-Path -Path $script:Bin -ChildPath ($Name + ".exe"))) $Source
        If ($LASTEXITCODE -ne 0) { throw ("Unable to compile the stand-in " + $Name + ": " + ($Output -join " ")) }
    }
    $env:PATH = $script:Bin + ";" + $env:PATH
    # Write Git's configuration
    $Base = "file:///" + $script:Remotes.Replace("\", "/") + "/"
    $env:GIT_CONFIG_GLOBAL = Join-Path -Path $Root -ChildPath "gitconfig"
    $env:GIT_CONFIG_NOSYSTEM = "1"
    [System.IO.File]::WriteAllText($env:GIT_CONFIG_GLOBAL, @"
[protocol]
	allow = never
[protocol "file"]
	allow = always
[url "$Base"]
	insteadOf = https://github.com/
	insteadOf = git@github.com:
[safe]
	directory = *
[user]
	name = OZO Test
	email = test@example.invalid
[init]
	defaultBranch = main
[commit]
	gpgSign = false
[core]
	autocrlf = false
"@)
    $env:OZO_TEST_LOG = Join-Path -Path $Root -ChildPath "log.txt"
    $env:OZO_TEST_CALLS = Join-Path -Path $Root -ChildPath "calls.txt"
    $env:OZO_TEST_GH_JSON = Join-Path -Path $Root -ChildPath "gh.json"
    $env:TEMP = $script:Temp
    $env:TMP = $script:Temp
    ForEach ($Name in @("GIT_ASKPASS", "GIT_SSH_COMMAND", "GIT_SSH", "GIT_DIR", "OZO_TEST_GIT_MODE", "OZO_TEST_GH_CODE", "OZO_TEST_GH_PARTIAL", "OZO_TEST_GH_FAIL_OWNER", "OZO_TEST_LOCK", "OZO_TEST_LOGGER_THROW")) { Remove-Item -Path ("Env:\" + $Name) -ErrorAction SilentlyContinue }
}

# Restore-OZOTestWorld function
Function Restore-OZOTestWorld {
    <#
        .SYNOPSIS
        Puts this process's environment back, and lets Pester remove the TestDrive.
    #>
    # Git marks its object files read-only, and Pester can't delete a read-only file
    Get-ChildItem -LiteralPath $script:Root -Recurse -File -Force | Where-Object { $_.IsReadOnly -eq $true } | ForEach-Object { $_.IsReadOnly = $false }
    ForEach ($Name in $script:SavedEnvironment.Keys) { If ($null -eq $script:SavedEnvironment[$Name]) { Remove-Item -Path ("Env:\" + $Name) -ErrorAction SilentlyContinue } Else { [Environment]::SetEnvironmentVariable($Name, $script:SavedEnvironment[$Name], "Process") } }
}

# Initialize-OZOTestCase function
Function Initialize-OZOTestCase {
    <#
        .SYNOPSIS
        Gives a test an empty destination, log and call list, and normal stand-ins.
    #>
    $script:Destination = Join-Path -Path $script:Root -ChildPath ("dest-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
    $null = New-Item -ItemType Directory -Path $script:Destination
    [System.IO.File]::WriteAllText($env:OZO_TEST_LOG, "")
    [System.IO.File]::WriteAllText($env:OZO_TEST_CALLS, "")
    [System.IO.File]::WriteAllText($env:OZO_TEST_GH_JSON, "[]")
    ForEach ($Name in @("OZO_TEST_GIT_MODE", "OZO_TEST_GH_CODE", "OZO_TEST_GH_PARTIAL", "OZO_TEST_GH_FAIL_OWNER", "OZO_TEST_LOCK", "OZO_TEST_LOGGER_THROW")) { Remove-Item -Path ("Env:\" + $Name) -ErrorAction SilentlyContinue }
    # Clear what a failed test left, so it can't fail the tests after it
    Get-ChildItem -LiteralPath $script:Temp -Filter "ozo-github-backup-*" -Force | Remove-Item -Recurse -Force
}

# Invoke-TestGit function
Function Invoke-TestGit {
    <#
        .SYNOPSIS
        Runs the real Git and returns its output lines, or throws.
    #>
    $ErrorActionPreference = "Continue"
    $Lines = @(& $env:OZO_TEST_GIT_REAL @args 2>&1 | ForEach-Object { [String]$_ })
    If ($LASTEXITCODE -ne 0) { throw ("git " + ($args -join " ") + ": " + ($Lines -join " ")) }
    return $Lines
}

# Add-TestRemote function
Function Add-TestRemote {
    <#
        .SYNOPSIS
        Creates a stand-in GitHub repository with one commit and the tag v1, or an empty one, and returns its folder.
    #>
    Param ([Parameter(Mandatory = $true)][String]$FullName, [Switch]$Empty)
    $Remote = Join-Path -Path $script:Remotes -ChildPath ($FullName.Replace("/", "\") + ".git")
    $null = Invoke-TestGit init --bare --quiet $Remote
    If ($Empty -eq $false) {
        Add-TestCommit -Remote $Remote -Text "first"
        $null = Invoke-TestGit -C $Remote tag -a v1 -m v1 main
    }
    return $Remote
}

# Add-TestCommit function
Function Add-TestCommit {
    <#
        .SYNOPSIS
        Adds a commit to a branch of a stand-in repository.
    #>
    Param ([String]$Remote, [String]$Text, [String]$Branch = "main", [String]$File = "file.txt")
    $Clone = Join-Path -Path $script:Work -ChildPath ([Guid]::NewGuid().ToString("N"))
    $null = Invoke-TestGit clone --quiet $Remote $Clone
    $null = Invoke-TestGit -C $Clone checkout --quiet -B $Branch
    [System.IO.File]::WriteAllText((Join-Path -Path $Clone -ChildPath $File), $Text)
    $null = Invoke-TestGit -C $Clone add --all
    $null = Invoke-TestGit -C $Clone commit --quiet -m $Text
    $null = Invoke-TestGit -C $Clone push --quiet origin $Branch
}

# Write-TestListing function
Function Write-TestListing {
    <#
        .SYNOPSIS
        Sets what gh lists: hashtables with FullName and, optionally, Archived and Fork.
    #>
    Param ([Hashtable[]]$Item)
    $Objects = @($Item | ForEach-Object { [PSCustomObject]@{ name = $_.FullName.Split("/")[1]; nameWithOwner = $_.FullName; isArchived = [Boolean]$_["Archived"]; isFork = [Boolean]$_["Fork"] } })
    [System.IO.File]::WriteAllText($env:OZO_TEST_GH_JSON, (ConvertTo-Json -InputObject $Objects -Compress))
}

# Invoke-Backup function
Function Invoke-Backup {
    <#
        .SYNOPSIS
        Runs the script in this process and returns Results, Code and Log.
    #>
    Param ([Hashtable]$Parameters)
    $global:LASTEXITCODE = -999
    $Splat = @{ Destination = $script:Destination } + $Parameters
    $Results = @(& $script:ScriptPath @Splat)
    return [PSCustomObject]@{ Results = $Results; Code = $global:LASTEXITCODE; Log = [System.IO.File]::ReadAllText($env:OZO_TEST_LOG) }
}

# Get-TestBundle function
Function Get-TestBundle {
    <#
        .SYNOPSIS
        Returns every file in the destination, in name order.
    #>
    return @(Get-ChildItem -LiteralPath $script:Destination -Recurse -File -Force | Sort-Object -Property Name)
}

# Get-TestRef function
Function Get-TestRef {
    <#
        .SYNOPSIS
        Returns a repository's refs as one string.
    #>
    Param ([String]$Path)
    return ((Invoke-TestGit -C $Path for-each-ref "--format=%(objectname) %(refname)") -join "`n")
}
