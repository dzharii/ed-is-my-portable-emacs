#Requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../lib/Ed.Common.ps1')

function Assert-Ed {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "ASSERTION FAILED: $Message" }
    Write-Host "  [ OK ] $Message" -ForegroundColor Green
}

$testRoot = [IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot ('../temp/launcher ' + [guid]::NewGuid().ToString('N'))))
$originalWindows = $script:EdIsWindows
try {
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
    foreach ($windows in @($true, $false)) {
        $script:EdIsWindows = $windows
        $runtime = Join-Path $testRoot "runtime-$windows"
        $bin = Join-Path $runtime 'selected runtime/bin'
        New-Item -ItemType Directory -Path $bin -Force | Out-Null
        $selected = Join-Path $bin $(if ($windows) { 'runemacs.exe' } else { 'AppRun' })
        $foreign = Join-Path $runtime $(if ($windows) { 'AppRun' } else { 'runemacs.exe' })
        Set-Content -LiteralPath $foreign -Value 'not for this platform'
        $record = Join-Path $runtime 'current-bin.txt'
        Assert-Ed ($null -eq (Resolve-EdEmacsExecutable $runtime $record -SkipSystemPath)) "platform Windows=$windows ignores the other platform's runtime"
        Set-Content -LiteralPath $selected -Value 'fixture'
        Set-Content -LiteralPath $record -Value 'selected runtime/bin'
        Assert-Ed ((Resolve-EdEmacsExecutable $runtime $record -SkipSystemPath) -eq $selected) "platform Windows=$windows resolves the recorded runtime with spaces"
        Set-Content -LiteralPath $record -Value 'missing runtime/bin'
        Assert-Ed ((Resolve-EdEmacsExecutable $runtime $record -SkipSystemPath) -eq $selected) "platform Windows=$windows recovers from a stale runtime record"
    }
    $script:EdIsWindows = $originalWindows
    if ($script:EdIsLinux) {
        $repo = Join-Path $testRoot 'checkout with spaces'
        $bin = Join-Path $testRoot 'user bin'
        New-Item -ItemType Directory -Path $repo, $bin -Force | Out-Null
        foreach ($name in @('ed', 'ed-typos')) {
            Set-Content -LiteralPath (Join-Path $repo "$name.sh") -Value "#!/bin/sh`nexit 0"
        }
        Install-EdUserLaunchers -RepositoryRoot $repo -BinDirectory $bin -WhatIf
        Assert-Ed (-not (Test-Path -LiteralPath (Join-Path $bin 'ed'))) '-WhatIf creates no user command'
        $conflict = Join-Path $bin 'ed-typos'
        Set-Content -LiteralPath $conflict -Value 'existing command'
        $rejected = $false
        try { Install-EdUserLaunchers -RepositoryRoot $repo -BinDirectory $bin }
        catch { $rejected = $_.Exception.Message -like '*Refusing to replace*' }
        Assert-Ed ($rejected -and (Get-Content -LiteralPath $conflict) -ceq 'existing command') 'existing commands are preserved'
        Assert-Ed (-not (Test-Path -LiteralPath (Join-Path $bin 'ed'))) 'a conflict is found before installing either command'
        Remove-Item -LiteralPath $conflict
        Install-EdUserLaunchers -RepositoryRoot $repo -BinDirectory $bin
        Install-EdUserLaunchers -RepositoryRoot $repo -BinDirectory $bin
        $link = Get-Item -LiteralPath (Join-Path $bin 'ed')
        Assert-Ed ($link.LinkType -eq 'SymbolicLink' -and
            $link.ResolveLinkTarget($false).FullName -ceq (Join-Path $repo 'ed.sh')) 'repeated user setup preserves the correct shell entry point'
        & $link.FullName
        Assert-Ed ($LASTEXITCODE -eq 0) 'the user command is executable'
    }
    Write-Host 'All launcher tests passed.' -ForegroundColor Cyan
}
finally {
    $script:EdIsWindows = $originalWindows
    Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
}
