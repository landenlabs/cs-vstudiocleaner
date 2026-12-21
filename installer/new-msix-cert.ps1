<#
.SYNOPSIS
    One-time helper: create a self-signed code-signing certificate for the MSIX and
    print the values to store as GitHub repository secrets.

.DESCRIPTION
    Creates the certificate, exports:
        msix-signing.pfx   (private - never commit; store as secret MSIX_CERT_PFX_BASE64)
        msix-signing.cer   (public  - attach to releases so users can trust it)
    then copies the base64 of the .pfx to the clipboard.

    Add these repository secrets (Settings > Secrets and variables > Actions):
        MSIX_CERT_PFX_BASE64   base64 of msix-signing.pfx
        MSIX_CERT_PASSWORD     the password you typed

    Users installing a self-signed MSIX must first import msix-signing.cer into
    "Local Machine > Trusted People". For a no-prompt install use a commercial
    code-signing certificate (or Azure Trusted Signing) instead; only the two secrets change.

.EXAMPLE
    .\installer\new-msix-cert.ps1 -OutDir C:\keys
#>
param(
    [string]$Subject = 'CN=LanDen Labs',
    [Parameter(Mandatory = $true)][string]$OutDir,
    [int]$Years = 5
)

$ErrorActionPreference = 'Stop'
$password = Read-Host -AsSecureString 'PFX password'

New-Item -ItemType Directory -Force $OutDir | Out-Null
$cert = New-SelfSignedCertificate -Type Custom -Subject $Subject -KeyUsage DigitalSignature `
    -FriendlyName 'VStudioCleaner MSIX signing' -CertStoreLocation 'Cert:\CurrentUser\My' `
    -NotAfter (Get-Date).AddYears($Years) `
    -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')

$pfx = Join-Path $OutDir 'msix-signing.pfx'
$cer = Join-Path $OutDir 'msix-signing.cer'
Export-PfxCertificate -Cert $cert -FilePath $pfx -Password $password | Out-Null
Export-Certificate -Cert $cert -FilePath $cer | Out-Null
Remove-Item "Cert:\CurrentUser\My\$($cert.Thumbprint)"

[Convert]::ToBase64String([IO.File]::ReadAllBytes($pfx)) | Set-Clipboard
Write-Host "Created $pfx and $cer"
Write-Host 'Base64 of the .pfx is on the clipboard -> secret MSIX_CERT_PFX_BASE64'
Write-Host 'Store the password as secret MSIX_CERT_PASSWORD. Keep the .pfx out of git.'
