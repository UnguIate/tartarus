#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidatePattern('^10\.0\.\d+$')][string]$RuntimeVersion = '10.0.15',
    [string]$BuildDirectory = [IO.Path]::GetTempPath(),
    [string]$InnoCompiler,
    [string]$DriverInstaller
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Use a Windows x64 packaging host.' }
$out = [IO.Path]::GetFullPath($OutputDirectory)
$base = [IO.Path]::GetFullPath($BuildDirectory)
$tmp = Join-Path $base ('TartarusDeck-' + [guid]::NewGuid().ToString('N'))
$assets = Join-Path $tmp 'artifacts'
$publish = Join-Path $tmp 'publish'
$stage = Join-Path $tmp 'zip'
$verification = Join-Path $tmp 'verify'
[IO.Directory]::CreateDirectory($out) | Out-Null
[IO.Directory]::CreateDirectory($stage) | Out-Null
try {
    if (-not $InnoCompiler) {
        $InnoCompiler = (Get-Command ISCC.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
        if (-not $InnoCompiler) {
            $locations = @(
                (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
                (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')
            )
            $InnoCompiler = $locations | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
        }
    }
    if (-not $InnoCompiler -or -not (Test-Path -LiteralPath $InnoCompiler -PathType Leaf)) {
        throw 'Inno Setup 6 is required. Install it or pass -InnoCompiler with the path to ISCC.exe.'
    }
    # The hash is also published in Microsoft's ViGEm.ViGEmBus 1.22.0 WinGet manifest.
    $driverName = 'ViGEmBus_1.22.0_x64_x86_arm64.exe'
    $driver = Join-Path $tmp $driverName
    if ($DriverInstaller) {
        Copy-Item -LiteralPath $DriverInstaller -Destination $driver
    } else {
        Invoke-WebRequest -Uri "https://github.com/nefarius/ViGEmBus/releases/download/v1.22.0/$driverName" -OutFile $driver -MaximumRetryCount 2 -RetryIntervalSec 2
    }
    if ((Get-FileHash -LiteralPath $driver).Hash -ne '89220A7865076B342892F98865F3499FB7C4CFD673159E89D352C360FD014C6A') {
        throw 'ViGEmBus 1.22.0 does not match its published SHA-256.'
    }
    $signature = Get-AuthenticodeSignature -LiteralPath $driver
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne 'Nefarius Software Solutions e.U.') {
        throw "Expected a valid ViGEmBus signature from Nefarius Software Solutions e.U. (status: $($signature.Status))."
    }
    $project = Join-Path $PSScriptRoot 'Windows\TartarusDeckCompanion.csproj'
    dotnet publish $project -c Release -r win-x64 --self-contained true --artifacts-path $assets -o $publish --nologo "-p:RuntimeFrameworkVersion=$RuntimeVersion" -p:PublishSingleFile=true -p:EnableCompressionInSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true
    if ($LASTEXITCODE) { throw "Publish failed with exit code $LASTEXITCODE." }
    Copy-Item -LiteralPath (Join-Path $publish 'TartarusDeckCompanion.exe'),(Join-Path $PSScriptRoot 'README.md'),(Join-Path $PSScriptRoot 'forward-guide.png') -Destination $stage
    Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'LICENSE') -Destination $stage
    $lic = Join-Path $stage 'licenses'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'licenses') -Destination $lic -Recurse
    $json = Get-ChildItem -LiteralPath $assets -Recurse -Filter 'project.assets.json' -File | Select-Object -First 1
    $folders = (Get-Content -LiteralPath $json.FullName -Raw | ConvertFrom-Json -AsHashtable).packageFolders.Keys
    function Copy-PackageNotice($package,$name,$as) {
        foreach ($folder in $folders) {
            $file = Join-Path $folder "$package/$RuntimeVersion/$name"
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                Copy-Item -LiteralPath $file -Destination (Join-Path $lic $as)
                return
            }
        }
        throw "Missing runtime license file $package/$RuntimeVersion/$name"
    }
    Copy-PackageNotice 'microsoft.netcore.app.runtime.win-x64' 'LICENSE.TXT' 'dotnet-runtime.txt'
    Copy-PackageNotice 'microsoft.netcore.app.runtime.win-x64' 'THIRD-PARTY-NOTICES.TXT' 'dotnet-third-party.txt'
    Copy-PackageNotice 'microsoft.windowsdesktop.app.runtime.win-x64' 'LICENSE' 'dotnet-windowsdesktop.txt'
    $archive = Join-Path $tmp 'TartarusDeckCompanion-Windows-x64.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($stage,$archive)
    [IO.Compression.ZipFile]::ExtractToDirectory($archive,$verification)
    $exe = Join-Path $verification 'TartarusDeckCompanion.exe'
    if ((Get-FileHash -LiteralPath $exe).Hash -ne (Get-FileHash -LiteralPath (Join-Path $stage 'TartarusDeckCompanion.exe')).Hash) { throw 'Executable failed ZIP verification.' }
    $report = Join-Path $tmp 'offline-check.txt'
    $check = Start-Process -FilePath $exe -ArgumentList @('--check-offline',('"' + $report + '"')) -WindowStyle Hidden -PassThru -Wait
    if (Test-Path -LiteralPath $report) { Get-Content -LiteralPath $report }
    if ($check.ExitCode -ne 0) { throw "Packaged executable failed offline diagnostics (exit $($check.ExitCode))." }
    $version = ([xml](Get-Content -LiteralPath $project -Raw)).Project.PropertyGroup.Version
    $definition = Join-Path $PSScriptRoot 'installer\TartarusDeckCompanion.iss'
    & $InnoCompiler /Q "/DStageDir=$stage" "/DDriverFile=$driver" "/DAppVersion=$version" "/O$tmp" $definition
    if ($LASTEXITCODE) { throw "Installer compilation failed with exit code $LASTEXITCODE." }
    $setup = Join-Path $tmp 'TartarusDeckCompanion-Setup-Windows-x64.exe'
    foreach ($artifact in @($setup, $archive)) {
        $final = Join-Path $out ([IO.Path]::GetFileName($artifact))
        Copy-Item -LiteralPath $artifact -Destination $final -Force
        Get-FileHash -LiteralPath $final
    }
} finally {
    $actual = (Resolve-Path -LiteralPath $tmp).ProviderPath
    if ((Split-Path -Parent $actual) -ne $base.TrimEnd('\') -or (Split-Path -Leaf $actual) -notmatch '^TartarusDeck-[0-9a-f]{32}$') { throw 'Unexpected temporary path.' }
    if (Get-ChildItem -LiteralPath $actual -Recurse -Force -Attributes ReparsePoint) { throw 'The temporary folder contains a filesystem link.' }
    Remove-Item -LiteralPath $actual -Recurse -Force
}
