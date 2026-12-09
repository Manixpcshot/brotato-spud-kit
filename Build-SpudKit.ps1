param([string] $OutputPath = (Join-Path $PSScriptRoot 'dist'))

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
$OutputPath = (Resolve-Path -LiteralPath $OutputPath).Path
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'mods-unpacked/Manixpcshot-SpudKit/manifest.json') -Raw | ConvertFrom-Json
$mod = Join-Path $OutputPath 'Manixpcshot-SpudKit.zip'
$bundle = Join-Path $OutputPath ('SpudKit-{0}-Windows.zip' -f $manifest.version_number)

function Write-Zip([string] $Path, [string] $Folder, $Files) {
    $stage = $Path + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        $zip = [IO.Compression.ZipFile]::Open($stage, 'Create')
        try {
            foreach ($file in $Files) {
                $relative = $file.FullName.Substring($Folder.Length + 1).Replace('\', '/')
                [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative) | Out-Null
            }
        } finally {
            $zip.Dispose()
        }
        Move-Item -LiteralPath $stage -Destination $Path -Force
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage }
    }
}

$scripts = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'mods-unpacked') -Recurse -File
Write-Zip $mod $PSScriptRoot $scripts

$launchFiles = @('Launch-SpudKit.cmd', 'Launch-SpudKit.ps1', 'README.md')
foreach ($file in $launchFiles) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination (Join-Path $OutputPath $file) -Force
}
$bundleFiles = Get-Item -LiteralPath @($mod; $launchFiles | ForEach-Object { Join-Path $OutputPath $_ })
Write-Zip $bundle $OutputPath $bundleFiles
Get-FileHash -LiteralPath $mod, $bundle -Algorithm SHA256
