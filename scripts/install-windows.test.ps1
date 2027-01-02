$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$buildRoot = Join-Path $repo 'build'
$fixture = Join-Path $buildRoot ('installer-check-' + [Guid]::NewGuid().ToString('N'))
if (![IO.Path]::GetFullPath($fixture).StartsWith($buildRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
  throw 'Installer test fixture is outside build.'
}
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
$shell = New-Object -ComObject WScript.Shell
$checks = 0
function Assert-Installer([bool]$Condition, [string]$Message) {
  if (!$Condition) { throw $Message }
  $script:checks++
}
try {
  $bundle = Join-Path $fixture 'Extracted app with spaces'
  New-Item -ItemType Directory -Path (Join-Path $bundle 'data/flutter_assets'), (Join-Path $bundle 'native/windows') -Force | Out-Null
  foreach ($name in @('buildify_flutter.exe','flutter_windows.dll','flutter_secure_storage_windows_plugin.dll','sqlite3.dll','data/icudtl.dat','native/windows/llama-server.exe')) {
    Set-Content -LiteralPath (Join-Path $bundle $name) -Value 'Synthetic installer fixture. Never executed.'
  }
  Set-Content -LiteralPath (Join-Path $bundle '.env') -Value 'SYNTHETIC_DO_NOT_PACKAGE=fixture'
  $installer = Join-Path $bundle 'Install-Buildify.ps1'
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-windows.ps1') -Destination $installer

  foreach ($member in @('Member One','Member Two')) {
    $userRoot = Join-Path $fixture $member
    $install = Join-Path $userRoot 'Programs/Buildify'
    $desktop = Join-Path $userRoot 'OneDrive/Desktop'
    $startMenu = Join-Path $userRoot 'Start Menu/Programs'
    & $installer -InstallDirectory $install -DesktopDirectory $desktop -StartMenuDirectory $startMenu | Out-Null
    $exe = Join-Path $install 'buildify_flutter.exe'
    Assert-Installer (Test-Path -LiteralPath (Join-Path $install 'data/icudtl.dat')) 'Installer lost the Flutter data bundle.'
    Assert-Installer (Test-Path -LiteralPath (Join-Path $install 'native/windows/llama-server.exe')) 'Installer lost the native runtime.'
    Assert-Installer (!(Test-Path -LiteralPath (Join-Path $install '.env'))) 'Installer copied an unrelated environment file.'
    foreach ($folder in @($desktop,$startMenu)) {
      $link = $shell.CreateShortcut((Join-Path $folder 'Buildify.lnk'))
      Assert-Installer ($link.TargetPath -eq $exe) 'Shortcut targets another member installation.'
      Assert-Installer ($link.WorkingDirectory -eq $install) 'Shortcut working directory is incorrect.'
    }
    $existingData = Join-Path $install 'existing-project.db'
    Set-Content -LiteralPath $existingData -Value 'Keep this local project data.'
    & $installer -InstallDirectory $install -DesktopDirectory $desktop -StartMenuDirectory $startMenu | Out-Null
    Assert-Installer ((Get-Content -LiteralPath $existingData -Raw).Trim() -eq 'Keep this local project data.') 'Updating the app changed existing local data.'
    Assert-Installer (!(Test-Path -LiteralPath (Join-Path $install 'data/data'))) 'Updating nested the data directory.'
    Assert-Installer (!(Test-Path -LiteralPath (Join-Path $install 'native/native'))) 'Updating nested the native directory.'
  }
  Write-Output "$checks installer checks passed across two separate member folders."
} finally {
  [Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) | Out-Null
  if ([IO.Path]::GetFullPath($fixture).StartsWith($buildRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
    Remove-Item -LiteralPath $fixture -Recurse -Force
  }
}
