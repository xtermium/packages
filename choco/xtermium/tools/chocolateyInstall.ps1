$ErrorActionPreference = 'Stop'

$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'msi'
  url64bit       = 'https://github.com/xtermium/xtermium/releases/download/v0.11.0/xtermium_0.11.0_x64_en-US.msi'
  checksum64     = '428d2c53fe789d8dc86068b04bb79dcc84c349bd904dde1017698d60104599c3'
  checksumType64 = 'sha256'
  silentArgs     = "/qn /norestart /l*v `"$($env:TEMP)\$($env:ChocolateyPackageName).$($env:ChocolateyPackageVersion).MsiInstall.log`""
  validExitCodes = @(0, 3010, 1641)
}

Install-ChocolateyPackage @packageArgs
