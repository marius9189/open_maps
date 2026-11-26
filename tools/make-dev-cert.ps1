# Erzeugt ein Entwicklungszertifikat für den Test im Heimnetz.
#
#   pwsh -File tools/make-dev-cert.ps1
#
# Ergebnis in tools/.devcert/:
#   ca.cer            Stammzertifikat für das iPhone (installieren und ihm
#                     unter Einstellungen > Allgemein > Info >
#                     Zertifikatsvertrauen voll vertrauen)
#   server.pfx        Zertifikat samt Schlüssel für tools/serve.js --https
#
# Gültig ein Jahr, Name "Mangrove Dev". Die IP-Adressen aller aktiven
# Netzwerkadapter landen als Subject Alternative Name im Zertifikat, damit
# https://10.10.10.79:8443 ohne Namensfehler aufgeht.
param(
  [string]$OutDir = (Join-Path $PSScriptRoot '.devcert'),
  [string]$Password = 'mangrove-dev',
  [string[]]$IpAddress = @()
)

$ErrorActionPreference = 'Stop'

if ($IpAddress.Count -eq 0) {
  $IpAddress = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.PrefixOrigin -ne 'WellKnown' } |
    Select-Object -ExpandProperty IPAddress -Unique
}
$san = (@('DNS=localhost') + ($IpAddress | ForEach-Object { "IPAddress=$_" })) -join '&'

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$caCer = Join-Path $OutDir 'ca.cer'
$pfx = Join-Path $OutDir 'server.pfx'
$secret = ConvertTo-SecureString -String $Password -Force -AsPlainText

# Stammzertifikat; nur seine öffentliche Hälfte geht auf das iPhone.
# Ohne `-KeyUsage CertSign` landete in der KeyUsage-Erweiterung nur
# digitalSignature/keyEncipherment – so wie bei einem Blattzertifikat. iOS
# nimmt ein solches Zertifikat zwar als Profil an, baut die Kette aber nicht
# darauf auf: „Verbindung ist nicht privat“.
$ca = New-SelfSignedCertificate `
  -Subject 'CN=Mangrove Dev CA' `
  -CertStoreLocation Cert:\CurrentUser\My `
  -KeyAlgorithm RSA -KeyLength 3072 -KeyExportPolicy Exportable `
  -NotAfter (Get-Date).AddYears(5) `
  -KeyUsage CertSign, CRLSign `
  -TextExtension @('2.5.29.19={critical}{text}ca=1')

# Serverzertifikat mit den Heimnetz-Adressen, vom Stamm signiert.
$server = New-SelfSignedCertificate `
  -Subject 'CN=Mangrove Dev' `
  -CertStoreLocation Cert:\CurrentUser\My `
  -Signer $ca `
  -KeyAlgorithm RSA -KeyLength 2048 -KeyExportPolicy Exportable `
  -NotAfter (Get-Date).AddYears(1) `
  -KeyUsage DigitalSignature, KeyEncipherment `
  -TextExtension @("2.5.29.17={text}$san", '2.5.29.19={critical}{text}ca=0')

Export-Certificate -Cert $ca -FilePath $caCer -Type CERT | Out-Null
Export-PfxCertificate -Cert $server -FilePath $pfx -Password $secret | Out-Null

# Der private Schlüssel des Servers liegt jetzt im PFX; die Kopien im
# Zertifikatsspeicher brauchen wir nicht mehr.
Remove-Item "Cert:\CurrentUser\My\$($server.Thumbprint)"
Remove-Item "Cert:\CurrentUser\My\$($ca.Thumbprint)"

Write-Host "Stammzertifikat: $caCer"
Write-Host "Server-PFX:      $pfx (Passphrase: $Password)"
Write-Host "Namen im Zertifikat: $san"
Write-Host ''
Write-Host 'iPhone: ca.cer in Safari öffnen und installieren, danach unter'
Write-Host 'Einstellungen > Allgemein > Info > Zertifikatsvertrauen einschalten.'
