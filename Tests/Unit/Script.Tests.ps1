# Tests of the script file and of its classes alone
BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOGitHubTestSupport.ps1")
    $script:RepositoryRoot = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..")).ProviderPath
    $script:ScriptPath = Join-Path -Path $script:RepositoryRoot -ChildPath "ozo-github-backup.ps1"
    Initialize-OZOTestWorld -Root (Get-Item -LiteralPath $TestDrive).FullName
    Initialize-OZOTestCase
    # Load the classes without running anything
    . $script:ScriptPath -Destination $script:Destination
    $script:Tools = [OZOGitHubTools]::new(2)
}

AfterAll { Restore-OZOTestWorld }

Describe "The script file" {
    It "is ASCII, so Windows PowerShell reads it correctly" {
        @([System.IO.File]::ReadAllBytes($script:ScriptPath) | Where-Object { $_ -gt 126 -or ($_ -lt 32 -and $_ -notin 9, 10, 13) }).Count | Should -Be 0
    }
    It "has valid script information, with the newest change log version" {
        $Text = [System.IO.File]::ReadAllText($script:ScriptPath)
        $Text -match '(?m)^\s+\.VERSION (\S+)' | Should -BeTrue
        $Version = $Matches[1]
        $Newest = Get-Content -LiteralPath (Join-Path -Path $script:RepositoryRoot -ChildPath "CHANGELOG.md") | Where-Object { $_ -match '^\|\d{4}-' } | Select-Object -First 1
        ($Newest -split '\|')[2] | Should -Be $Version
    }
    It "documents every parameter in the help and the README" {
        $Text = [System.IO.File]::ReadAllText($script:ScriptPath)
        $Readme = [System.IO.File]::ReadAllText((Join-Path -Path $script:RepositoryRoot -ChildPath "README.md"))
        $Ast = [System.Management.Automation.Language.Parser]::ParseFile($script:ScriptPath, [ref]$null, [ref]$null)
        $Names = @($Ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
        $Names.Count | Should -Be 10
        ForEach ($Name in $Names) {
            $Text | Should -Match ('(?m)^\s+\.PARAMETER ' + $Name + '\r?$')
            $Readme | Should -Match ('`' + $Name + '`')
        }
    }
}

Describe "OZOGitHubTools" {
    It "never lets Git or gh prompt, and drops an inherited repository" {
        $script:Tools.Environment["GIT_TERMINAL_PROMPT"] | Should -BeExactly "0"
        $script:Tools.Environment["GCM_INTERACTIVE"] | Should -BeExactly "never"
        $script:Tools.Environment["GH_PROMPT_DISABLED"] | Should -BeExactly "1"
        $script:Tools.Environment["GIT_ASKPASS"] | Should -BeExactly ""
        ForEach ($Name in @("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR", "GIT_NAMESPACE")) {
            $script:Tools.Environment.ContainsKey($Name) | Should -BeTrue -Because $Name
            $null -eq $script:Tools.Environment[$Name] | Should -BeTrue -Because $Name
        }
    }
    It "lists repositories from github.com, whatever server gh is set to use" {
        $script:Tools.Environment["GH_HOST"] | Should -BeExactly "github.com"
    }
    It "keeps an askpass program that is already set" {
        $env:GIT_ASKPASS = "C:\my\askpass.exe"
        Try { [OZOGitHubTools]::new(1).Environment.ContainsKey("GIT_ASKPASS") | Should -BeFalse } Finally { $env:GIT_ASKPASS = $null }
    }
    It "turns SSH prompts off only when no SSH command is set" {
        $Tools = [OZOGitHubTools]::new(1)
        $Tools.SetSshCommand()
        $Tools.Environment["GIT_SSH_COMMAND"] | Should -BeExactly "ssh -o BatchMode=yes"
        $env:GIT_SSH_COMMAND = "mine"
        Try {
            $Tools = [OZOGitHubTools]::new(1)
            $Tools.SetSshCommand()
            $Tools.Environment.ContainsKey("GIT_SSH_COMMAND") | Should -BeFalse
        } Finally { $env:GIT_SSH_COMMAND = $null }
        $null = Invoke-TestGit config --global core.sshCommand mine
        Try {
            $Tools = [OZOGitHubTools]::new(1)
            $Tools.SetSshCommand()
            $Tools.Environment.ContainsKey("GIT_SSH_COMMAND") | Should -BeFalse
        } Finally { $null = Invoke-TestGit config --global --unset core.sshCommand }
    }
    It "says so when a command runs out of time" {
        { $script:Tools.ThrowOnFailure("download", [PSCustomObject]@{ TimedOut = $true; ExitCode = $null; StandardError = "" }) } | Should -Throw "*stopped after 2 minutes*"
    }
    It "stops a command that hangs while it tries to <_>" -ForEach @("download the repository", "write the bundle") {
        $Tools = [OZOGitHubTools]::new(2)
        $Tools.TimeoutSeconds | Should -Be 120
        $Tools.TimeoutSeconds = 2
        $env:OZO_TEST_GIT_MODE = "hang"
        $Timer = [Diagnostics.Stopwatch]::StartNew()
        Try { { $Tools.GitOrThrow($_, @("version")) } | Should -Throw ("Unable to " + $_ + ": stopped after*") } Finally { $env:OZO_TEST_GIT_MODE = $null }
        $Timer.Elapsed.TotalSeconds | Should -BeLessThan 20
    }
    It "masks credentials before it shortens a message" {
        # Shortening first would cut the address between :// and the password, and nothing would be masked
        $Tail = "er:s3cret@github.com/"
        $Clean = $script:Tools.CleanMessage("x https://us" + $Tail + ("b" * (1000 - $Tail.Length)))
        $Clean | Should -Not -Match "s3cret"
    }
    It "masks credentials in <Text>" -ForEach @(
        @{ Text = "fatal: https://user:p@ss@github.com/a"; Expected = "fatal: https://***@github.com/a" }
        @{ Text = "fatal: https://u:p/w@github.com/a"; Expected = "fatal: https://***@github.com/a" }
        @{ Text = "fatal: https://user:tok@github.com/a/b"; Expected = "fatal: https://***@github.com/a/b" }
        @{ Text = "x https://ghp_abc@github.com y"; Expected = "x https://***@github.com y" }
        @{ Text = "git@github.com:a/b https://github.com/a/b"; Expected = "git@github.com:a/b https://github.com/a/b" }
    ) {
        $script:Tools.CleanMessage($Text) | Should -BeExactly $Expected
    }
    It "shortens a long message to its end" {
        $Clean = $script:Tools.CleanMessage(("a" * 5000) + " the error")
        $Clean.Length | Should -Be 1003
        $Clean | Should -BeLike "...*the error"
    }
}

Describe "OZOGitHubRepository clean-up" {
    It "says so when it can't remove a copy of the repository" {
        $Logger = New-OZOLogger
        # No tools: the clean-up doesn't use them, and classes loaded by dot-sourcing twice don't convert to each other
        $Repository = [OZOGitHubRepository]::new("ozotest-zz/one", $null, $script:Destination, "HTTPS", $null, $Logger)
        $Folder = Join-Path -Path $script:Destination -ChildPath "held"
        $null = New-Item -ItemType Directory -Path $Folder
        $Handle = [System.IO.File]::Open((Join-Path -Path $Folder -ChildPath "file"), [System.IO.FileMode]::Create, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        Try { $Repository.RemoveQuietly($Folder) } Finally { $Handle.Dispose() }
        $Repository.Messages.Count | Should -Be 1
        $Repository.Messages[0] | Should -BeLike "Unable to remove*Remove it by hand*"
    }
}

Describe "OZOGitHubRepository names" {
    It "accepts <_>" -ForEach @("a/b", "onezeroone-dev/OZO-Lab", "user_corp/.github", "a/b.c_d-e") {
        [OZOGitHubRepository]::TestFullName($_) | Should -BeTrue
    }
    It "refuses '<_>'" -ForEach @("a", "a/", "/b", "-a/b", "a/..", "a/.", "a/b/c", "a/b c", "a\b/c", "a/b`n", "a/b:c") {
        [OZOGitHubRepository]::TestFullName($_) | Should -BeFalse
    }
    It "leaves the ordinary name <_> as it is" -ForEach @("console", "auxiliary", "com10", ".github", "x.con") {
        [OZOGitHubRepository]::GetSafeName($_) | Should -BeExactly $_
    }
    It "wraps <_>" -ForEach @("CON", "nul.txt", "com1", "LPT9.x", "name.") {
        [OZOGitHubRepository]::GetSafeName($_) | Should -BeExactly ("~" + $_ + "~")
    }
}
