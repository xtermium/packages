$ErrorActionPreference = 'Stop'

$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'msi'
  url64bit       = 'https://github.com/xtermium/xtermium/releases/download/v0.12.0/xtermium_0.12.0_x64_en-US.msi'
  checksum64     = 'a2e051e2caee634090c253b387cc6f2fb56d3d666ad5207d1d31adc692e97e13'
  checksumType64 = 'sha256'
  silentArgs     = "/qn /norestart /l*v `"$($env:TEMP)\$($env:ChocolateyPackageName).$($env:ChocolateyPackageVersion).MsiInstall.log`""
  validExitCodes = @(0, 3010, 1641)
}

Install-ChocolateyPackage @packageArgs
