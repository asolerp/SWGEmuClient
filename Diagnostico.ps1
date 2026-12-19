# Windows PowerShell 5.1 o superior. Copia el bloque completo en PowerShell.
# Solo lectura. No descarga, instala ni envia datos. No necesita administrador.
& {
    if ($env:OS -ne 'Windows_NT') { Write-Warning 'Ejecuta este bloque en Windows.'; return }
    $pf86 = [Environment]::GetFolderPath('ProgramFilesX86')
    $pf = $env:ProgramW6432
    if (!$pf) { $pf = $env:ProgramFiles }
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $gpu = Get-CimInstance Win32_VideoController -ErrorAction Stop
    $disks = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop
    $roots = @("$pf\Epic Games\UE_5.8")
    $reg = Get-ItemProperty 'HKLM:\SOFTWARE\EpicGames\Unreal Engine\5.8' -ErrorAction SilentlyContinue
    if ($reg.InstalledDirectory) { $roots += $reg.InstalledDirectory }
    $engine = $roots | Where-Object {
        (Test-Path -LiteralPath "$_\Engine\Binaries\Win64\UnrealEditor.exe") -and
        (Test-Path -LiteralPath "$_\Engine\Build\BatchFiles\Build.bat")
    } | Select-Object -First 1
    $vswhere = "$pf86\Microsoft Visual Studio\Installer\vswhere.exe"
    $cpp = 'Sin detectar'
    if (Test-Path -LiteralPath $vswhere) {
        $versions = & $vswhere -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationVersion
        if ($versions) { $cpp = $versions -join ', ' }
    }
    $sdk = Get-ChildItem "$pf86\Windows Kits\10\Include" -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath "$($_.FullName)\um\Windows.h" }
    [pscustomobject]@{
        Windows = "$($os.Caption) build $($os.BuildNumber)"
        RAM_visible_GiB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        GPU = ($gpu | ForEach-Object { "$($_.Name) ($($_.DriverVersion))" }) -join ', '
        Espacio_libre = ($disks | ForEach-Object { "$($_.DeviceID) $([math]::Floor($_.FreeSpace / 1GB)) GiB" }) -join ', '
        Git_en_PATH = [bool](Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue)
        Epic_en_ruta_habitual = Test-Path -LiteralPath "$pf86\Epic Games\Launcher\Portal\Binaries\Win32\EpicGamesLauncher.exe"
        UE_5_8_editor_y_build = [bool]$engine
        Visual_Studio_con_CPP = $cpp
        SDK_cabeceras = if ($sdk) { $sdk.Name -join ', ' } else { 'Sin detectar' }
    } | Format-List
    'False o Sin detectar puede indicar una ruta personalizada. La compilacion queda pendiente.'
}
