param(
    [string] $GamePath,
    [string] $DataPath = (Join-Path $env:LOCALAPPDATA 'SpudKit'),
    [switch] $PrepareOnly
)

$ErrorActionPreference = 'Stop'

function Find-Brotato {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (!$steam) { return }
    $libraries = @($steam)
    $index = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $index) {
        $libraries += [regex]::Matches([IO.File]::ReadAllText($index), '"path"\s+"([^"]+)"') |
            ForEach-Object { $_.Groups[1].Value.Replace('\\', '\') }
    }
    foreach ($library in $libraries) {
        $steamapps = Join-Path $library 'steamapps'
        $manifest = Join-Path $steamapps 'appmanifest_1942280.acf'
        if (!(Test-Path -LiteralPath $manifest)) { continue }
        $name = [regex]::Match([IO.File]::ReadAllText($manifest), '"installdir"\s+"([^"]+)"').Groups[1].Value
        $folder = Join-Path $steamapps ('common\' + $name)
        if (Test-Path -LiteralPath (Join-Path $folder 'Brotato.exe')) { return $folder }
    }
}

function Copy-PackForLocalMods([string] $Source, [string] $Destination) {
    $staging = $Destination + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    $previous = $staging + '.bak'
    try {
        [IO.File]::Copy($Source, $staging)
        $stream = [IO.File]::Open($staging, 'Open', 'ReadWrite', 'None')
        try {
            $reader = [IO.BinaryReader]::new($stream)
            if ($reader.ReadUInt32() -ne 0x43504447 -or $reader.ReadUInt32() -ne 1) {
                throw 'This Brotato resource pack format is unsupported.'
            }
            $stream.Position = 84
            $count = $reader.ReadUInt32()
            $found = $false
            for ($entry = 0; $entry -lt $count; $entry++) {
                $length = $reader.ReadUInt32()
                if ($length -gt 16384) { throw 'Invalid resource path length in Brotato.pck.' }
                $name = [Text.Encoding]::UTF8.GetString($reader.ReadBytes($length)).TrimEnd([char]0)
                $offset = $reader.ReadUInt64()
                $size = $reader.ReadUInt64()
                $checksum = $stream.Position
                $stream.Position += 16
                if ($name -ne 'res://addons/mod_loader/options/profiles/steam.tres') { continue }
                if ($size -gt 1048576 -or $offset + $size -gt $stream.Length) { throw 'Invalid Steam mod profile.' }
                $stream.Position = $offset
                $old = [Text.Encoding]::UTF8.GetString($reader.ReadBytes([int]$size))
                $new = $old.Replace('steam_workshop_enabled = true', 'steam_workshop_enabled=false ')
                if ($new -eq $old) { throw 'The local-mod profile could not be configured for this game build.' }
                $bytes = [Text.Encoding]::UTF8.GetBytes($new)
                if ($bytes.Length -ne $size) { throw 'The resource profile changed size.' }
                $md5 = [Security.Cryptography.MD5]::Create()
                try { $digest = $md5.ComputeHash($bytes) } finally { $md5.Dispose() }
                $stream.Position = $checksum
                $stream.Write($digest, 0, $digest.Length)
                $stream.Position = $offset
                $stream.Write($bytes, 0, $bytes.Length)
                $found = $true
                break
            }
            if (!$found) { throw 'Steam mod profile was not found in Brotato.pck.' }
        } finally {
            $stream.Dispose()
        }
        if (Test-Path -LiteralPath $Destination) {
            [IO.File]::Replace($staging, $Destination, $previous)
        } else {
            [IO.File]::Move($staging, $Destination)
        }
    } finally {
        if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging }
        if (Test-Path -LiteralPath $previous) { Remove-Item -LiteralPath $previous }
    }
}

try {
    if (!$GamePath) { $GamePath = Find-Brotato }
    if (!$GamePath) { throw 'Brotato was not found. Pass its game folder as the first argument.' }
    $exe = Join-Path $GamePath 'Brotato.exe'
    $source = Join-Path $GamePath 'Brotato.pck'
    if (!(Test-Path -LiteralPath $exe) -or !(Test-Path -LiteralPath $source)) {
        throw "Brotato.exe or Brotato.pck is missing in $GamePath."
    }
    $mod = Join-Path $PSScriptRoot 'Manixpcshot-SpudKit.zip'
    if (!(Test-Path -LiteralPath $mod) -and !$PrepareOnly) { throw 'Keep Manixpcshot-SpudKit.zip next to the launcher.' }

    $mods = Join-Path $DataPath 'mods'
    New-Item -ItemType Directory -Force -Path $DataPath, $mods | Out-Null
    $pack = Join-Path $DataPath 'Brotato-SpudKit.pck'
    $stamp = Join-Path $DataPath 'source-sha256.txt'
    $sha256 = [Security.Cryptography.SHA256]::Create()
    $original = [IO.File]::OpenRead($source)
    try {
        $fingerprint = [BitConverter]::ToString($sha256.ComputeHash($original)).Replace('-', '')
    } finally {
        $original.Dispose()
        $sha256.Dispose()
    }
    if (!(Test-Path -LiteralPath $pack) -or !(Test-Path -LiteralPath $stamp) -or
        [IO.File]::ReadAllText($stamp).Trim() -ne $fingerprint) {
        Write-Host 'Preparing the Brotato pack for local mods...'
        Copy-PackForLocalMods $source $pack
        [IO.File]::WriteAllText($stamp, $fingerprint)
    }
    if ($PrepareOnly) { return }
    if (Get-Process Brotato -ErrorAction SilentlyContinue) { throw 'Close Brotato and run the launcher again.' }
    Copy-Item -LiteralPath $mod -Destination (Join-Path $mods 'Manixpcshot-SpudKit.zip') -Force
    $env:SteamAppId = '1942280'
    $env:SteamGameId = '1942280'
    $packArg = $pack.Replace('\', '/')
    $modsArg = $mods.Replace('\', '/')
    Start-Process -FilePath $exe -WorkingDirectory $GamePath -ArgumentList ('--main-pack "{0}" --mods-path="{1}"' -f $packArg, $modsArg)
} catch {
    Write-Error $_.Exception.Message -ErrorAction Continue
    exit 1
}
