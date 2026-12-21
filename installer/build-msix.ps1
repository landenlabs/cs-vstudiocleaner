<#
.SYNOPSIS
    Package the built app as an MSIX (Windows 10 1809+ / 11) and optionally sign it.

.DESCRIPTION
    Uses makeappx.exe / signtool.exe from the Windows 10/11 SDK (present on GitHub
    windows runners and with Visual Studio). Logo assets are generated from
    vstudiocleaner.png at the repo root.

    The MSIX Publisher must exactly match the signing certificate subject, so it is
    read from the certificate. Without a certificate an UNSIGNED package is produced
    (useful only to check packaging - Windows will not install it).

.EXAMPLE
    .\installer\build-msix.ps1 -Version 4.5.0 -SourceDir VStudioCleaner\bin\Release\net48 -OutputDir dist `
        -CertPath C:\keys\msix.pfx -CertPassword (Read-Host -AsSecureString)
#>
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$SourceDir,
    [Parameter(Mandatory = $true)][string]$OutputDir,
    [string]$CertPath,
    [SecureString]$CertPassword
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$repo = Split-Path -Parent $PSScriptRoot

# MSIX versions are 4-part numeric, and the 4th part must be 0 for Store-style versioning.
$parts = @($Version.TrimStart('v', 'V').Split('.') | ForEach-Object { [int]$_ })
while ($parts.Count -lt 3) { $parts += 0 }
$msixVersion = '{0}.{1}.{2}.0' -f $parts[0], $parts[1], $parts[2]

# ── Locate Windows SDK tools ────────────────────────────────────────────────
$kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
$makeappx = Get-ChildItem $kits -Recurse -Filter makeappx.exe -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $makeappx) { throw "makeappx.exe not found under $kits (install the Windows 10/11 SDK)." }
$signtool = Join-Path $makeappx.DirectoryName 'signtool.exe'

# ── Publisher from certificate ──────────────────────────────────────────────
$publisher = 'CN=LanDen Labs'
$cert = $null
if ($CertPath) {
    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($CertPath, $CertPassword)
    $publisher = $cert.Subject
}

# ── Stage package layout ────────────────────────────────────────────────────
$stage = Join-Path ([IO.Path]::GetTempPath()) ("msix-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force (Join-Path $stage 'Assets') | Out-Null
Copy-Item (Join-Path $SourceDir 'VStudioCleaner.exe') $stage
Copy-Item (Join-Path $SourceDir 'VStudioCleaner.exe.config') $stage

$manifest = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'msix\AppxManifest.xml'))
$manifest = $manifest.Replace('__VERSION__', $msixVersion).Replace('__PUBLISHER__', [Security.SecurityElement]::Escape($publisher))
[IO.File]::WriteAllText((Join-Path $stage 'AppxManifest.xml'), $manifest, (New-Object Text.UTF8Encoding($false)))

# Logos generated from the 128x128 app png.
Add-Type -AssemblyName System.Drawing
$src = [Drawing.Image]::FromFile((Join-Path $repo 'vstudiocleaner.png'))
try {
    foreach ($a in @(@{ n = 'StoreLogo.png'; s = 50 }, @{ n = 'Square44x44Logo.png'; s = 44 }, @{ n = 'Square150x150Logo.png'; s = 150 })) {
        $bmp = New-Object Drawing.Bitmap($a.s, $a.s)
        $g = [Drawing.Graphics]::FromImage($bmp)
        try {
            $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.Clear([Drawing.Color]::Transparent)
            $g.DrawImage($src, 0, 0, $a.s, $a.s)
            $bmp.Save((Join-Path $stage "Assets\$($a.n)"), [Drawing.Imaging.ImageFormat]::Png)
        } finally { $g.Dispose(); $bmp.Dispose() }
    }
} finally { $src.Dispose() }

# ── Pack + sign ─────────────────────────────────────────────────────────────
New-Item -ItemType Directory -Force $OutputDir | Out-Null
$out = Join-Path (Resolve-Path $OutputDir) "VStudioCleaner-$($parts[0]).$($parts[1]).$($parts[2]).msix"
& $makeappx.FullName pack /o /d $stage /p $out
if ($LASTEXITCODE -ne 0) { throw "makeappx failed ($LASTEXITCODE)" }

if ($cert) {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($CertPassword))
    & $signtool sign /fd SHA256 /f $CertPath /p $plain /tr http://timestamp.digicert.com /td SHA256 $out
    if ($LASTEXITCODE -ne 0) { throw "signtool failed ($LASTEXITCODE)" }
    Write-Host "Signed MSIX : $out  (publisher $publisher)"
}
else {
    Write-Warning "No certificate given - $out is UNSIGNED and can not be installed."
}

Remove-Item $stage -Recurse -Force
