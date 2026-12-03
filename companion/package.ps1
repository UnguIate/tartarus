#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidatePattern('^10\.0\.\d+$')][string]$RuntimeVersion = '10.0.15',
    [string]$BuildDirectory = [IO.Path]::GetTempPath()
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
    $final = Join-Path $out ([IO.Path]::GetFileName($archive))
    Copy-Item -LiteralPath $archive -Destination $final -Force
    Get-FileHash -LiteralPath $final
} finally {
    $actual = (Resolve-Path -LiteralPath $tmp).ProviderPath
    if ((Split-Path -Parent $actual) -ne $base.TrimEnd('\') -or (Split-Path -Leaf $actual) -notmatch '^TartarusDeck-[0-9a-f]{32}$') { throw 'Unexpected temporary path.' }
    if (Get-ChildItem -LiteralPath $actual -Recurse -Force -Attributes ReparsePoint) { throw 'The temporary folder contains a filesystem link.' }
    Remove-Item -LiteralPath $actual -Recurse -Force
}
