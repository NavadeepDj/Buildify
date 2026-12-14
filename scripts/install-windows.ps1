param(
  [string]$Bundle = '',
  [string]$InstallDirectory = '',
  [string]$DesktopDirectory = '',
  [string]$StartMenuDirectory = '',
  [string]$WorkingDirectory = ''
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This installer requires Windows.' }
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (!$Bundle) {
  if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'buildify_flutter.exe')) {
    $Bundle = $PSScriptRoot
  } else {
    $Bundle = Join-Path $repo 'build/windows/x64/runner/Release'
  }
}
$bundlePath = (Resolve-Path -LiteralPath $Bundle).Path
$required = @(
  'buildify_flutter.exe',
  'flutter_windows.dll',
  'flutter_secure_storage_windows_plugin.dll',
  'sqlite3.dll',
  'data/icudtl.dat',
  'data/flutter_assets'
)
foreach ($item in $required) {
  if (!(Test-Path -LiteralPath (Join-Path $bundlePath $item))) {
    throw "Windows bundle is incomplete: $item is missing. Build/package Windows first."
  }
}

if (!$InstallDirectory) {
  $localApps = [Environment]::GetFolderPath('LocalApplicationData')
  if (!$localApps) { throw 'The current user application-data folder is unavailable.' }
  $InstallDirectory = Join-Path $localApps 'Programs/Buildify'
}
$installPath = [IO.Path]::GetFullPath($InstallDirectory).TrimEnd('\')
if ($installPath -eq $bundlePath.TrimEnd('\') -or
    $installPath.StartsWith($bundlePath.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
  throw 'Choose an installation folder outside the source bundle.'
}
if (!$DesktopDirectory) { $DesktopDirectory = [Environment]::GetFolderPath('Desktop') }
if (!$StartMenuDirectory) { $StartMenuDirectory = [Environment]::GetFolderPath('Programs') }
if (!$DesktopDirectory -or !$StartMenuDirectory) { throw 'Windows shortcut folders are unavailable.' }

# Keep a legacy working-directory database in place. Installing the launcher
# does not migrate, overwrite or package existing account/project data.
if (!$WorkingDirectory) {
  foreach ($candidate in @($bundlePath, $repo)) {
    if (Test-Path -LiteralPath (Join-Path $candidate '.dart_tool/sqflite_common_ffi/databases/buildify.db')) {
      $WorkingDirectory = $candidate
      break
    }
  }
}
if (!$WorkingDirectory) { $WorkingDirectory = $installPath }
if ($WorkingDirectory -ne $installPath -and !(Test-Path -LiteralPath $WorkingDirectory -PathType Container)) {
  throw 'The selected working directory does not exist.'
}

$installedExe = Join-Path $installPath 'buildify_flutter.exe'
foreach ($process in @(Get-Process -Name buildify_flutter -ErrorAction SilentlyContinue)) {
  if ($process.Path -eq $installedExe) { throw 'Close the installed Buildify app before updating it.' }
}

New-Item -ItemType Directory -Path $installPath -Force | Out-Null
foreach ($file in Get-ChildItem -LiteralPath $bundlePath -File) {
  if ($file.Extension -in @('.exe', '.dll') -or $file.Name -like 'LICENSE*' -or $file.Name -eq 'START-HERE.txt') {
    Copy-Item -LiteralPath $file.FullName -Destination $installPath -Force
  }
}
foreach ($folder in @('data', 'native')) {
  $source = Join-Path $bundlePath $folder
  if (Test-Path -LiteralPath $source -PathType Container) {
    Copy-Item -LiteralPath $source -Destination $installPath -Recurse -Force
  }
}

$shell = New-Object -ComObject WScript.Shell
try {
  foreach ($folder in @($DesktopDirectory, $StartMenuDirectory)) {
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $shortcutPath = Join-Path $folder 'Buildify.lnk'
    if (Test-Path -LiteralPath $shortcutPath) {
      $existing = $shell.CreateShortcut($shortcutPath)
      if ($existing.TargetPath -ne $installedExe) {
        throw "A shortcut for a different Buildify installation already exists: $shortcutPath"
      }
    }
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $installedExe
    $shortcut.WorkingDirectory = [IO.Path]::GetFullPath($WorkingDirectory)
    $shortcut.IconLocation = "$installedExe,0"
    $shortcut.Description = 'Open the Buildify Windows app'
    $shortcut.Save()
    Write-Output "Shortcut: $shortcutPath"
  }
} finally {
  [Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) | Out-Null
}
Write-Output "Installed: $installedExe"
Write-Output "Project working directory: $WorkingDirectory"
Write-Output 'Double-click Buildify on your Desktop or find Buildify in the Start menu.'
