$ErrorActionPreference = "Stop"

# Typo Desktop installer for Windows
# Usage:
#   irm https://typo.yuler.cc/install.ps1 | iex
#
# Environment variables:
#   TYPO_VERSION  Version tag to install (default: latest)

$Repo = "yuler/typo"
$Version = if ($env:TYPO_VERSION) { $env:TYPO_VERSION } else { "latest" }

if ($Version -eq "latest") {
  $BaseUrl = "https://github.com/$Repo/releases/latest/download"
  $Asset = "typo-windows-x64-setup.exe"
} else {
  $Clean = $Version.TrimStart("v")
  $BaseUrl = "https://github.com/$Repo/releases/download/v$Clean"
  $Asset = "typo_${Clean}_x64-setup.exe"
}

$InstallerUrl = "$BaseUrl/$Asset"
$ChecksumUrl = "$InstallerUrl.sha256"
$TempDir = Join-Path $env:TEMP ("typo-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $TempDir | Out-Null
$InstallerPath = Join-Path $TempDir $Asset

Write-Host "==> Downloading $InstallerUrl..."
Invoke-WebRequest -Uri $InstallerUrl -OutFile $InstallerPath

try {
  $ChecksumPath = "$InstallerPath.sha256"
  Invoke-WebRequest -Uri $ChecksumUrl -OutFile $ChecksumPath -ErrorAction Stop
  $Expected = ((Get-Content $ChecksumPath -Raw).Trim() -split "\s+")[0].ToLower()
  $Actual = (Get-FileHash -Algorithm SHA256 $InstallerPath).Hash.ToLower()
  if ($Expected -and $Expected -ne $Actual) {
    throw "SHA256 checksum mismatch (expected $Expected, got $Actual)"
  }
  Write-Host "==> Verified SHA256 checksum."
} catch {
  if ($_.Exception.Message -like "*checksum mismatch*") {
    throw
  }
}

Write-Host "==> Launching Typo installer..."
Start-Process -FilePath $InstallerPath -Wait
Remove-Item -Recurse -Force $TempDir -ErrorAction SilentlyContinue
Write-Host "==> Done!"
