#Requires -Version 5.1
# Version pins: change a version AND each platform's release archive SHA-256.
# Sources: github.com/iquiw/hunspell-binary and github.com/crate-ci/typos/releases.
# DictionaryCommit selects LibreOffice/dictionaries' en_US revision.
# URLs, archive names and install folders follow these pins; no other edits needed.
$script:EdHunspellVersion = '1.7.3'
$script:EdHunspellSha256 = 'b2bbdb6dc13a99b099b1efef966be6badca4d197e8ab0537e2f07a645aa9562f'
$script:EdTyposVersion = '1.47.0'
$script:EdTyposSha256 = '8773b1b3029b1e149b7bd676785b065b236173a7509bc9ab19fa64e638ae989a'
$script:EdDictionaryCommit = 'a4473e06b56bfe35187e302754f6baaa8d75e54f'

Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'Ed.Common.ps1')

$script:EdHunspellArchive = "hunspell-v$script:EdHunspellVersion.7z"
$script:EdTyposArchive = "typos-v$script:EdTyposVersion-x86_64-pc-windows-msvc.zip"
$script:EdHunspellBinary = 'Hunspell\bin\hunspell.exe'
$script:EdTyposBinary = 'typos.exe'
if ($script:EdIsLinux) {
    $script:EdHunspellArchive = "hunspell-$script:EdHunspellVersion.tar.gz"
    $script:EdHunspellSha256 = '433274dac0619cb00c2e18b43a3dd3a9d50da5b5613fa9b5c21781e35dd76bc1'
    $script:EdHunspellBinary = 'bin/hunspell'
    $script:EdTyposBinary = 'typos'
    $script:EdSpellingArchitecture = [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString()
    switch ($script:EdSpellingArchitecture) {
        'X64' {
            $script:EdTyposArchive = "typos-v$script:EdTyposVersion-x86_64-unknown-linux-musl.tar.gz"
            $script:EdTyposSha256 = '6f8a935cea6c60b060082b862a7e777bfd92d939a4fd4194d8085b086dfe24e4'
        }
        'Arm64' {
            $script:EdTyposArchive = "typos-v$script:EdTyposVersion-aarch64-unknown-linux-musl.tar.gz"
            $script:EdTyposSha256 = '0349ec65605216136b57c3ea6f1a02034e7e8bc128788474b635396997015d54'
        }
        default { throw "Unsupported Linux spelling architecture: $script:EdSpellingArchitecture" }
    }
}

function Get-EdSpellingPaths {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryRoot)
    $runtime = Join-Path $RepositoryRoot 'runtime'
    $platformSuffix = if ($script:EdIsLinux) { "-linux-$script:EdSpellingArchitecture" } else { '' }
    $hunspell = Join-Path $runtime "hunspell-v$script:EdHunspellVersion$platformSuffix"
    $typos = Join-Path $runtime "typos-v$script:EdTyposVersion$platformSuffix"
    return [pscustomobject]@{
        Runtime = $runtime
        Downloads = Join-Path $RepositoryRoot 'downloads'
        Hunspell = $hunspell
        HunspellExe = Join-Path $hunspell $script:EdHunspellBinary
        Dictionary = Join-Path $hunspell "dictionaries/$script:EdDictionaryCommit"
        Typos = $typos
        TyposExe = Join-Path $typos $script:EdTyposBinary
    }
}

function Test-EdSpellingTool {
    param([Parameter(Mandatory)]$Paths, [Parameter(Mandatory)][ValidateSet('Hunspell','Typos')][string]$Tool)
    if ($Tool -eq 'Hunspell') {
        return [bool]((Test-Path -LiteralPath $Paths.HunspellExe -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $Paths.Dictionary 'en_US.aff') -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $Paths.Dictionary 'en_US.dic') -PathType Leaf))
    }
    return (Test-Path -LiteralPath $Paths.TyposExe -PathType Leaf)
}

function Get-EdVerifiedArchive {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$ArchivePath,
        [Parameter(Mandatory)][string]$Sha256
    )
    if (Test-Path -LiteralPath $ArchivePath -PathType Leaf) {
        if ((Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash -ieq $Sha256) {
            Write-Host "ed: using cached $(Split-Path $ArchivePath -Leaf)"
            return
        }
        Remove-Item -LiteralPath $ArchivePath -Force
    }
    $partial = "$ArchivePath.partial"
    try {
        Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue
        Write-Host "ed: downloading $Url"
        Invoke-WebRequest -Uri $Url -OutFile $partial -UseBasicParsing -TimeoutSec 300
        $actual = (Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash
        if ($actual -ine $Sha256) {
            throw "SHA-256 verification failed for $(Split-Path $ArchivePath -Leaf): $actual"
        }
        Move-Item -LiteralPath $partial -Destination $ArchivePath -Force
    }
    finally {
        Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue
    }
}

function Save-EdDictionaryFile {
    param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Folder)
    $url = "https://raw.githubusercontent.com/LibreOffice/dictionaries/$script:EdDictionaryCommit/en/$Name"
    $file = Join-Path $Folder $Name
    Write-Host "ed: downloading LibreOffice $Name ($script:EdDictionaryCommit)"
    Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing -TimeoutSec 120
    $size = (Get-Item -LiteralPath $file).Length
    $minimumSize = if ($Name -eq 'en_US.dic') { 100000 } else { 500 }
    if ($size -lt $minimumSize) { throw "Downloaded dictionary $Name is unexpectedly small ($size bytes)." }
}

function Install-EdHunspell {
    param([Parameter(Mandatory)]$Paths)
    if (Test-EdSpellingTool -Paths $Paths -Tool Hunspell) { return }
    $archive = Join-Path $Paths.Downloads $script:EdHunspellArchive
    $stage = Join-Path $Paths.Runtime ('.staging-hunspell-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        if ($script:EdIsLinux) {
            $systemHunspell = Get-Command hunspell -CommandType Application -ErrorAction SilentlyContinue |
                Select-Object -First 1
            New-Item -ItemType Directory -Path (Join-Path $stage 'bin') -Force | Out-Null
            if ($systemHunspell) {
                New-Item -ItemType SymbolicLink -Path (Join-Path $stage $script:EdHunspellBinary) -Target $systemHunspell.Source | Out-Null
            }
            else {
                foreach ($tool in @('make', 'g++', 'tar')) {
                    if (-not (Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue)) {
                        throw "Linux Hunspell needs an installed hunspell or build tools (make, g++, tar). Missing: $tool."
                    }
                }
                Get-EdVerifiedArchive -Url "https://github.com/hunspell/hunspell/releases/download/v$script:EdHunspellVersion/$script:EdHunspellArchive" -ArchivePath $archive -Sha256 $script:EdHunspellSha256
                & tar -xzf $archive -C $stage
                if ($LASTEXITCODE -ne 0) { throw 'Hunspell source extraction failed.' }
                $source = Join-Path $stage "hunspell-$script:EdHunspellVersion"
                $buildLog = Join-Path $Paths.Downloads 'hunspell-build.log'
                Push-Location -LiteralPath $source
                try {
                    Write-Host "ed: building portable Hunspell; log: $buildLog"
                    & ./configure --disable-shared --disable-nls --with-ui=no --with-readline=no *> $buildLog
                    if ($LASTEXITCODE -ne 0) { throw "Hunspell configure failed. See $buildLog" }
                    & make -j2 >> $buildLog 2>&1
                    if ($LASTEXITCODE -ne 0) { throw "Hunspell build failed. See $buildLog" }
                    Copy-Item -LiteralPath (Join-Path $source 'src/tools/hunspell') -Destination (Join-Path $stage $script:EdHunspellBinary)
                }
                finally { Pop-Location }
                Remove-Item -LiteralPath $source -Recurse -Force
            }
        }
        else {
            Get-EdVerifiedArchive -Url "https://github.com/iquiw/hunspell-binary/releases/download/v$script:EdHunspellVersion/$script:EdHunspellArchive" -ArchivePath $archive -Sha256 $script:EdHunspellSha256
            $tar = Get-Command tar.exe -ErrorAction SilentlyContinue
            if (-not $tar) { throw 'Windows tar.exe (7z extraction support) is required to unpack Hunspell.' }
            & $tar.Source -xf $archive -C $stage
            if ($LASTEXITCODE -ne 0) { throw "Hunspell archive extraction failed (tar exit code $LASTEXITCODE)." }
        }
        if (-not (Test-Path -LiteralPath (Join-Path $stage $script:EdHunspellBinary) -PathType Leaf)) {
            throw "Hunspell archive did not contain $script:EdHunspellBinary."
        }
        $dictFolder = Join-Path $stage "dictionaries/$script:EdDictionaryCommit"
        New-Item -ItemType Directory -Path $dictFolder -Force | Out-Null
        Save-EdDictionaryFile -Name 'en_US.aff' -Folder $dictFolder
        Save-EdDictionaryFile -Name 'en_US.dic' -Folder $dictFolder
        if (Test-Path -LiteralPath $Paths.Hunspell) {
            Remove-Item -LiteralPath $Paths.Hunspell -Recurse -Force
        }
        Move-Item -LiteralPath $stage -Destination $Paths.Hunspell
        Write-Host "ed: Hunspell $script:EdHunspellVersion and en_US installed"
    }
    finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
}

function Install-EdTypos {
    param([Parameter(Mandatory)]$Paths)
    if (Test-EdSpellingTool -Paths $Paths -Tool Typos) { return }
    $archive = Join-Path $Paths.Downloads $script:EdTyposArchive
    Get-EdVerifiedArchive -Url "https://github.com/crate-ci/typos/releases/download/v$script:EdTyposVersion/$script:EdTyposArchive" -ArchivePath $archive -Sha256 $script:EdTyposSha256
    $stage = Join-Path $Paths.Runtime ('.staging-typos-' + [guid]::NewGuid().ToString('N'))
    try {
        if ($script:EdIsLinux) {
            New-Item -ItemType Directory -Path $stage -Force | Out-Null
            & tar -xzf $archive -C $stage
            if ($LASTEXITCODE -ne 0) { throw "typos archive extraction failed (exit code $LASTEXITCODE)." }
        }
        else {
            Expand-Archive -LiteralPath $archive -DestinationPath $stage -Force
        }
        $binary = Get-ChildItem -LiteralPath $stage -Recurse -File -Filter $script:EdTyposBinary |
            Select-Object -First 1
        if (-not $binary) { throw "typos archive did not contain $script:EdTyposBinary." }
        # Normalize the archive layout so the caller always knows the executable location.
        if ($binary.DirectoryName -ne $stage) {
            Copy-Item -LiteralPath $binary.FullName -Destination (Join-Path $stage $script:EdTyposBinary) -Force
        }
        if (Test-Path -LiteralPath $Paths.Typos) {
            Remove-Item -LiteralPath $Paths.Typos -Recurse -Force
        }
        Move-Item -LiteralPath $stage -Destination $Paths.Typos
        Write-Host "ed: typos $script:EdTyposVersion installed"
    }
    finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
}

function Install-EdSpelling {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$RepositoryRoot,
        [ValidateSet('All','Hunspell','Typos')][string]$Tool = 'All'
    )
    if (-not $script:EdIsWindows -and -not $script:EdIsLinux) { throw 'Portable spelling supports Windows and Linux only.' }
    if (-not [Environment]::Is64BitOperatingSystem) { throw 'Portable spelling installation requires a 64-bit OS.' }
    $paths = Get-EdSpellingPaths -RepositoryRoot $RepositoryRoot
    $tools = if ($Tool -eq 'All') { @('Hunspell', 'Typos') } else { @($Tool) }
    $missing = @($tools | Where-Object { -not (Test-EdSpellingTool -Paths $paths -Tool $_) })
    if ($missing.Count -eq 0) { return }

    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    New-Item -ItemType Directory -Path $paths.Runtime -Force | Out-Null
    New-Item -ItemType Directory -Path $paths.Downloads -Force | Out-Null
    # Serialize simultaneous launcher starts against the same repository directory.
    $lockPath = [IO.Path]::GetFullPath($RepositoryRoot)
    if ($script:EdIsWindows) { $lockPath = $lockPath.ToLowerInvariant() }
    $bytes = [Text.Encoding]::UTF8.GetBytes($lockPath)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { $key = ([BitConverter]::ToString($hasher.ComputeHash($bytes))).Replace('-', '').Substring(0, 24) }
    finally { $hasher.Dispose() }
    $mutex = [System.Threading.Mutex]::new($false, "Local\ed-spelling-$key")
    $acquired = $false
    try {
        try { $acquired = $mutex.WaitOne(300000) }
        catch [System.Threading.AbandonedMutexException] { $acquired = $true }
        if (-not $acquired) { throw 'Timed out waiting for another ed spelling installer.' }
        $failures = New-Object 'System.Collections.Generic.List[string]'
        foreach ($name in $missing) {
            try {
                if ($name -eq 'Hunspell') { Install-EdHunspell -Paths $paths }
                else { Install-EdTypos -Paths $paths }
            }
            catch { $failures.Add("${name}: $($_.Exception.Message)") }
        }
        if ($failures.Count -gt 0) { throw ($failures -join [Environment]::NewLine) }
    }
    finally {
        if ($acquired) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

function Set-EdSpellingEnvironment {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryRoot)
    $paths = Get-EdSpellingPaths -RepositoryRoot $RepositoryRoot
    $prepend = @()
    if (Test-EdSpellingTool -Paths $paths -Tool Hunspell) {
        $prepend += (Split-Path -Parent $paths.HunspellExe)
        $env:DICPATH = $paths.Dictionary
        # Emacs probes hunspell -D before selecting a dictionary; Windows may lack LANG.
        $env:DICTIONARY = 'en_US'
    }
    if (Test-EdSpellingTool -Paths $paths -Tool Typos) {
        $prepend += $paths.Typos
    }
    if ($prepend.Count -gt 0) {
        $env:PATH = (($prepend + @($env:PATH)) -join [IO.Path]::PathSeparator)
    }
}
