<# : Run-TestBundle.cmd - double-click to start RuneLite with the pinned test-bundle plugins loaded.
@echo off
setlocal
rem This file is both a batch file and a PowerShell script. cmd runs the lines
rem down to the closing marker below and hands the whole file to PowerShell,
rem which skips them as a comment. Nothing here needs admin rights, and
rem nothing changes system settings or PATH.
rem
rem TEMPLATE: scripts/build-test-bundle.sh replaces the two @@...@@ pins below
rem for each release. A copy that still has them refuses to run.
set "TB_SELF=%~f0"
rem Started from a PowerShell 7 window, Windows PowerShell would inherit
rem PowerShell 7's module path and fail to load Get-FileHash. Left empty, it
rem uses its own defaults.
set "PSModulePath="
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:TB_SELF))"
set "TB_EXIT=%ERRORLEVEL%"
if not "%TB_EXIT%"=="0" (
  echo.
  echo The test bundle did not start. The reason is printed above.
  echo Take a screenshot of this window if you need help.
  pause
)
exit /b %TB_EXIT%
#>

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

# ---- Pins, filled in by scripts/build-test-bundle.sh ----
$ReleaseTag = '@@TAG@@'
# SHA-256 of the SHA256SUMS file itself, so this launcher is the trust root:
# a swapped release asset cannot slip a different jar list past it.
$SumsSha256 = '@@SUMS_SHA256@@'
$BaseUrl    = "https://github.com/VinnyVanGogh/runelite-plugin-dev/releases/download/$ReleaseTag"

# Only this folder is written. RuneLite loads *.jar from it in developer mode.
# Normal Hub plugins, settings and profiles (including sidebar order) are never
# opened, read or changed.
$UserHome  = if ($env:TB_HOME) { $env:TB_HOME } else { $env:USERPROFILE }
$Sideload  = Join-Path (Join-Path $UserHome '.runelite') 'sideloaded-plugins'

# BEGIN Assert-Sha256
function Assert-Sha256 {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Expected
    )
    if ($Expected -notmatch '^[0-9a-fA-F]{64}$') {
        throw "Pinned SHA-256 is not 64 hex characters: '$Expected'"
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "File to verify does not exist: $Path"
    }
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if ($actual.ToLowerInvariant() -ne $Expected.ToLowerInvariant()) {
        throw "Checksum mismatch for $Path. Expected $($Expected.ToLowerInvariant()), got $($actual.ToLowerInvariant()). The download is refused."
    }
}
# END Assert-Sha256

function Say([string]$text) { Write-Host $text }

function Test-Sha256([string]$Path, [string]$Expected) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    try { Assert-Sha256 -Path $Path -Expected $Expected; return $true } catch { return $false }
}

function Test-FileLockError($ErrorRecord) {
    $ex = $ErrorRecord.Exception
    while ($ex) {
        if ($ex -is [System.Management.Automation.ActionPreferenceStopException] -and $ex.ErrorRecord -and $ex.ErrorRecord.Exception -ne $ex) {
            $ex = $ex.ErrorRecord.Exception
            continue
        }
        $code = $ex.HResult -band 0xFFFF
        if ($ex -is [System.IO.IOException] -and ($code -eq 32 -or $code -eq 33 -or $ex.Message -match 'being used by another process|sharing violation')) {
            return $true
        }
        if ($ex -is [System.UnauthorizedAccessException] -and (Get-Process -Name 'RuneLite', 'javaw' -ErrorAction SilentlyContinue)) {
            return $true
        }
        $ex = $ex.InnerException
    }
    return $false
}

# Windows PowerShell 5.1 can fail Move-Item -Force with "Cannot create a file
# when that file already exists" when the destination exists (re-runs). Remove
# the destination first, then move.
function Move-Replace([string]$From, [string]$To) {
    try {
        if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }
        Move-Item -LiteralPath $From -Destination $To
    } catch {
        if (Test-FileLockError $_) {
            throw 'Close RuneLite first (a jar in sideloaded-plugins is still open). If no RuneLite window is visible, close javaw.exe in Task Manager and run this again.'
        }
        throw
    }
}

# Download to a .part file, verify, then move into place. A bad file is deleted
# and the launcher stops; nothing unverified is ever left under its real name.
function Get-Verified([string]$Url, [string]$Dest, [string]$Expected) {
    $part = "$Dest.part"
    if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force }
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $part
    } catch {
        throw "Could not download $Url ($($_.Exception.Message)). If it says 404, the release $ReleaseTag does not exist or is not public."
    }
    try {
        Assert-Sha256 -Path $part -Expected $Expected
    } catch {
        Remove-Item -LiteralPath $part -Force
        throw
    }
    Move-Replace $part $Dest
}

# BEGIN Read-Sums
# Parses `sha256sum` output: "<64 hex>  <name>" or "<64 hex> *<name>".
function Read-Sums([string]$Path) {
    $entries = @()
    foreach ($line in (Get-Content -LiteralPath $Path)) {
        if (-not $line.Trim()) { continue }
        if ($line -notmatch '^([0-9a-fA-F]{64}) [ *]([A-Za-z0-9._-]+\.jar)\s*$') {
            throw "SHA256SUMS has a line this launcher does not accept: '$line'"
        }
        $entries += [pscustomobject]@{ Hash = $Matches[1].ToLowerInvariant(); Name = $Matches[2] }
    }
    if ($entries.Count -eq 0) { throw 'SHA256SUMS lists no jars.' }
    return $entries
}
# END Read-Sums

function Find-RuneLite {
    $candidates = @()
    if ($env:TB_RUNELITE_EXE) { $candidates += $env:TB_RUNELITE_EXE }
    if ($env:LOCALAPPDATA)   { $candidates += (Join-Path $env:LOCALAPPDATA 'RuneLite\RuneLite.exe') }
    if ($env:ProgramFiles)   { $candidates += (Join-Path $env:ProgramFiles 'RuneLite\RuneLite.exe') }
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'RuneLite\RuneLite.exe') }
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
    return $null
}

# RuneLite.exe starts the client through its launcher, and a client started by
# the launcher ignores --developer-mode, so sideloaded-plugins would never load.
# Start the client class directly instead: the JRE that ships with the install,
# and the client jars the launcher already downloaded to .runelite\repository2.
# This only reads those two places; nothing in them is changed.
function Find-Java([string]$ExePath) {
    $candidates = @()
    if ($env:TB_JAVA) { $candidates += $env:TB_JAVA }
    $installDir = Split-Path -Parent $ExePath
    foreach ($rel in 'jre\bin\javaw.exe', 'jre\bin\java.exe') {
        $candidates += (Join-Path $installDir $rel)
    }
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
    return $null
}

function Find-ClientJars {
    $repo = Join-Path (Join-Path $UserHome '.runelite') 'repository2'
    $jars = @()
    if (Test-Path -LiteralPath $repo -PathType Container) {
        $jars = @(Get-ChildItem -LiteralPath $repo -Filter '*.jar' -File)
    }
    return [pscustomobject]@{ Dir = $repo; Count = $jars.Count }
}

# RuneLite's JagexAuthService checks -Drunelite.jagexauth=<path> first (it must
# be a filesystem path to the native executable, which RuneLite copies to a temp
# file and runs with --prompt=login), and otherwise loads
# /net/runelite/jagexauth/JagexAuth-Win-<arch>.exe from the classpath.
function Find-JagexAuth([string]$ExePath) {
    if ($env:TB_JAGEXAUTH -and (Test-Path -LiteralPath $env:TB_JAGEXAUTH -PathType Leaf)) {
        $kind = if ($env:TB_JAGEXAUTH -like '*.jar') { 'jar' } else { 'exe' }
        return [pscustomobject]@{ Kind = $kind; Path = $env:TB_JAGEXAUTH }
    }
    $installDir = Split-Path -Parent $ExePath
    $exact = Join-Path $installDir 'jagexauth.exe'
    if (Test-Path -LiteralPath $exact -PathType Leaf) {
        return [pscustomobject]@{ Kind = 'exe'; Path = $exact }
    }
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'aarch64' } else { 'amd64' }
    foreach ($d in @($installDir, (Join-Path $installDir 'bin'))) {
        if (-not (Test-Path -LiteralPath $d -PathType Container)) { continue }
        $found = @(Get-ChildItem -LiteralPath $d -Filter 'JagexAuth*.exe' -File)
        if ($found.Count -gt 0) {
            $pick = $found | Where-Object { $_.Name -like "*$arch*" } | Select-Object -First 1
            if (-not $pick) { $pick = $found | Select-Object -First 1 }
            return [pscustomobject]@{ Kind = 'exe'; Path = $pick.FullName }
        }
    }
    $repo = Join-Path (Join-Path $UserHome '.runelite') 'repository2'
    if (Test-Path -LiteralPath $repo -PathType Container) {
        $jar = Get-ChildItem -LiteralPath $repo -Filter 'jagexauth*.jar' -File | Select-Object -First 1
        if ($jar) {
            return [pscustomobject]@{ Kind = 'jar'; Path = $jar.FullName }
        }
    }
    return $null
}

try {
    if ($ReleaseTag -like '*@@*' -or $SumsSha256 -like '*@@*') {
        throw 'This is the unfilled template. Use the Run-TestBundle.cmd that scripts/build-test-bundle.sh puts in the release.'
    }
    if ($ReleaseTag -notmatch '^[A-Za-z0-9._-]+$') { throw "Release tag '$ReleaseTag' has characters this launcher does not accept." }

    Say "RuneLite test bundle $ReleaseTag"
    Say "Plugins go in $Sideload"
    Say 'Your normal RuneLite plugins, settings and sidebar order are not touched.'
    Say ''

    Say '[1/4] Looking for RuneLite...'
    $exe = Find-RuneLite
    if (-not $exe) {
        throw 'RuneLite.exe was not found. Install RuneLite from https://runelite.net first, start it once, then run this again.'
    }
    Say "      Found $exe"

    Say '[2/4] Fetching the checksum list...'
    New-Item -ItemType Directory -Force -Path $Sideload | Out-Null
    $work = Join-Path $Sideload '.bundle'
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $sumsPath = Join-Path $work 'SHA256SUMS'
    Get-Verified "$BaseUrl/SHA256SUMS" $sumsPath $SumsSha256
    $entries = Read-Sums $sumsPath
    Say "      $($entries.Count) plugins in this bundle."

    Say '[3/4] Downloading plugins (only the ones that changed)...'
    foreach ($e in $entries) {
        $target = Join-Path $Sideload $e.Name
        if (Test-Sha256 $target $e.Hash) {
            Say "      up to date   $($e.Name)"
            continue
        }
        $staged = Join-Path $work $e.Name
        Get-Verified "$BaseUrl/$($e.Name)" $staged $e.Hash
        $existed = Test-Path -LiteralPath $target -PathType Leaf
        if ($existed) {
            Copy-Item -LiteralPath $target -Destination "$target.bak" -Force
        }
        Move-Replace $staged $target
        if ($existed) {
            Say "      updated      $($e.Name)  (old one kept as $($e.Name).bak)"
        } else {
            Say "      installed    $($e.Name)"
        }
    }
    # Final check of everything on disk, before RuneLite is allowed to open.
    foreach ($e in $entries) {
        Assert-Sha256 -Path (Join-Path $Sideload $e.Name) -Expected $e.Hash
    }
    Say '      All checksums verified.'

    Say '[4/4] Starting RuneLite in developer mode...'
    $java = Find-Java $exe
    if (-not $java) {
        throw "RuneLite's bundled Java was not found next to $exe. Reinstall RuneLite from https://runelite.net, start it once, then run this again."
    }
    $client = Find-ClientJars
    if ($client.Count -eq 0) {
        throw "No RuneLite client files in $($client.Dir). Start RuneLite normally once (it downloads them), close it, then run this again."
    }
    $jagexAuth = Find-JagexAuth $exe
    Say "      Java   $java"
    Say "      Client $($client.Count) jars in $($client.Dir)"
    if ($jagexAuth -and $jagexAuth.Kind -eq 'exe') {
        Say "      Auth   $($jagexAuth.Path)"
    } elseif ($jagexAuth -and $jagexAuth.Kind -eq 'jar') {
        Say "      Auth   $($jagexAuth.Path) (classpath)"
    } else {
        Say '      Note: jagexauth.exe not found; if Add Jagex Account fails, add your account once in normal RuneLite first.'
    }
    Say '      If you also installed GIM Utilities from the Plugin Hub, turn one copy off'
    Say '      in the plugin list; two copies at once will fight over the same settings.'
    if ($env:TB_NO_LAUNCH -eq '1') {
        Say '      TB_NO_LAUNCH=1: not starting RuneLite.'
    } else {
        # Started directly (not through RuneLite.exe) so --developer-mode takes effect.
        $classPath = (Join-Path $client.Dir '*')
        $javaArgs = @('-ea', '-Xmx768m', '-Xss2m')
        if ($jagexAuth -and $jagexAuth.Kind -eq 'exe') {
            $javaArgs += "`"-Drunelite.jagexauth=$($jagexAuth.Path)`""
        } elseif ($jagexAuth -and $jagexAuth.Kind -eq 'jar' -and (Split-Path -Parent $jagexAuth.Path) -ne $client.Dir) {
            $classPath = "$classPath;$($jagexAuth.Path)"
        }
        $javaArgs += @('-cp', "`"$classPath`"", 'net.runelite.client.RuneLite', '--developer-mode')
        Start-Process -FilePath $java -ArgumentList $javaArgs
    }
    exit 0
} catch {
    Write-Host ''
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
