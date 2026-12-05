param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{40}$')]
    [string]$CertificateThumbprint,

    [Parameter(Mandatory = $true)]
    [string]$SignToolPath,

    [ValidateSet('CurrentUser', 'LocalMachine')]
    [string]$CertificateStore = 'CurrentUser'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $repoRoot 'dist/windows'
$sourceExe = Join-Path $sourceDir 'Where-is-Toilet.exe'
$sourcePck = Join-Path $sourceDir 'Where-is-Toilet.pck'
$signedDir = Join-Path $repoRoot 'dist/windows-signed'
$signedExe = Join-Path $signedDir 'Where-is-Toilet.exe'
$archive = Join-Path $repoRoot 'dist/Where-is-Toilet-Windows-Signed.zip'

if (-not (Test-Path -LiteralPath $SignToolPath -PathType Leaf)) {
    throw "SignTool not found at: $SignToolPath. Install the Windows SDK first."
}
if (-not (Test-Path -LiteralPath $sourceExe -PathType Leaf) -or
    -not (Test-Path -LiteralPath $sourcePck -PathType Leaf)) {
    throw 'Windows export is missing. Export the game before signing.'
}
if ((Test-Path -LiteralPath $signedDir) -or (Test-Path -LiteralPath $archive)) {
    throw 'Signed output already exists. Review and move it before signing another release.'
}

$thumbprint = $CertificateThumbprint.ToUpperInvariant()
$certificate = Get-Item -LiteralPath "Cert:\$CertificateStore\My\$thumbprint" -ErrorAction SilentlyContinue
if ($null -eq $certificate) {
    throw "Code-signing certificate $thumbprint was not found in Cert:\$CertificateStore\My."
}
if (-not $certificate.HasPrivateKey -or $certificate.NotAfter -le (Get-Date)) {
    throw 'The certificate needs an accessible private key and must not be expired.'
}
$codeSigningOid = '1.3.6.1.5.5.7.3.3'
$eku = $certificate.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.37' }
if ($null -eq $eku -or $eku.EnhancedKeyUsages.Value -notcontains $codeSigningOid) {
    throw 'The certificate must be valid for Code Signing.'
}

New-Item -ItemType Directory -Path $signedDir | Out-Null
Copy-Item -LiteralPath $sourceExe -Destination $signedExe
Copy-Item -LiteralPath $sourcePck -Destination (Join-Path $signedDir 'Where-is-Toilet.pck')

$storeArgument = @()
if ($CertificateStore -eq 'LocalMachine') {
    $storeArgument = @('/sm')
}
& $SignToolPath sign /sha1 $thumbprint @storeArgument /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 $signedExe
if ($LASTEXITCODE -ne 0) {
    throw "SignTool sign failed with exit code $LASTEXITCODE."
}
& $SignToolPath verify /pa /v $signedExe
if ($LASTEXITCODE -ne 0) {
    throw "SignTool verify failed with exit code $LASTEXITCODE."
}
$signature = Get-AuthenticodeSignature -LiteralPath $signedExe
if ($signature.Status -ne 'Valid') {
    throw "Windows reports signature status: $($signature.Status)."
}

Compress-Archive -Path (Join-Path $signedDir '*') -DestinationPath $archive
Write-Host "Signed Windows archive: $archive"
Get-FileHash -LiteralPath $archive -Algorithm SHA256 | Format-List Path, Hash
