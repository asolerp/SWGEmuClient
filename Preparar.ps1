# Windows PowerShell 5.1. Copiar todo el bloque en una consola normal.
# Cada instalacion pide permiso. No abre el cliente ni cambia Windows Update.
& {
    $ErrorActionPreference = 'Stop'
    if ($env:OS -ne 'Windows_NT') { throw 'Se requiere Windows.' }
    $repo = 'https://github.com/asolerp/SWGEmuClient.git'
    $revision = '0a9eeaf062c88695b1e2168cd92b707524f6f5bf'
    $dir = Join-Path $env:USERPROFILE 'SWG-UE58'
    $pf = [Environment]::GetFolderPath('ProgramFilesX86')
    $config = Join-Path $dir '.vsconfig'
    $project = Join-Path $dir 'SWGEmuClient.uproject'
    function ConfirmarPaso($texto) {
        return (Read-Host "$texto [S/N, Enter omite]") -eq 'S'
    }
    function EspacioDisponible {
        $libre = [math]::Floor((Get-PSDrive -Name C).Free / 1GB)
        Write-Host "C tiene $libre GiB libres. Reserva margen para Windows, shaders y compilacion."
        return $libre
    }
    function InstalarPaquete($id, $opciones) {
        if (!(Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            throw 'Falta winget. Instala App Installer desde Microsoft Store.'
        }
        $op = @('install','--source','winget','--exact','--id',$id,'--interactive')
        if ($opciones) { $op += @('--override',$opciones) }
        & winget.exe @op
        if ($LASTEXITCODE -ne 0) { throw "WinGet devolvio $LASTEXITCODE para $id. Revisa el instalador." }
    }

    $free = EspacioDisponible
    if (!(Test-Path -LiteralPath $dir)) {
        if ($free -lt 2) { throw 'Espacio insuficiente para preparar la copia.' }
        if (!(ConfirmarPaso "Clonar main de $repo en $dir (unos 200 MiB)")) { return }
        git.exe clone --depth 1 --branch main --single-branch $repo $dir
        if ($LASTEXITCODE -ne 0) { throw 'Fallo la descarga del repositorio.' }
    }
    if (!(Test-Path -LiteralPath "$dir\.git")) { throw "Carpeta ocupada. Se conserva $dir." }
    $origin = git.exe -C $dir remote get-url origin
    $head = git.exe -C $dir rev-parse HEAD
    if ($origin -ne $repo -or $head -ne $revision) { throw 'Origen o revision diferente. Revisa la copia antes de continuar.' }
    $changes = git.exe -C $dir status --porcelain --untracked-files=normal
    if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Copia con cambios o estado desconocido. Se conservan todos los archivos.' }
    if ((Get-Content $project -Raw | ConvertFrom-Json).EngineAssociation -ne '5.8') { throw 'Version de motor inesperada.' }
    Write-Host 'Proyecto verificado. La compilacion no requiere iniciar el juego.'
    $reg = Get-ItemProperty 'HKLM:\SOFTWARE\EpicGames\Unreal Engine\5.8' -ErrorAction SilentlyContinue
    $roots = @($reg.InstalledDirectory, "$env:ProgramW6432\Epic Games\UE_5.8", $env:UE58_ROOT)
    $engine = $roots | Where-Object {
        $_ -and (Test-Path -LiteralPath "$_\Engine\Build\BatchFiles\Build.bat") -and
        (Test-Path -LiteralPath "$_\Engine\Binaries\Win64\UnrealEditor.exe")
    } | Select-Object -First 1
    $epic = Get-Item -Path "$pf\Epic Games\Launcher\Portal\Binaries\Win*\EpicGamesLauncher.exe","$env:ProgramW6432\Epic Games\Launcher\Portal\Binaries\Win*\EpicGamesLauncher.exe" -ErrorAction SilentlyContinue
    if (!$engine -and !$epic -and (ConfirmarPaso 'Epic no detectado. Instalar Epic Games Launcher con WinGet')) {
        InstalarPaquete 'EpicGames.EpicGamesLauncher' ''
    }
    $vs = "$pf\Microsoft Visual Studio\Installer\vswhere.exe"
    $cpp = $null
    $existing = $null
    if (Test-Path -LiteralPath $vs) {
        $existing = & $vs -products '*' -latest -property installationPath
        $cpp = & $vs -products '*' -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    }
    $sdk = Get-ChildItem "$pf\Windows Kits\10\Include" -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath "$($_.FullName)\um\Windows.h" }
    if (!$cpp -or !$sdk) {
        Write-Host "Falta detectar C++ o el SDK. Configuracion del proyecto en $config"
        if ($existing) { Write-Host 'En Visual Studio Installer importa el .vsconfig en tu instalacion existente.' }
        elseif (ConfirmarPaso 'Abrir la instalacion de Visual Studio Community con los componentes del proyecto') {
            $ids = (Get-Content $config -Raw | ConvertFrom-Json).components
            if (!$ids -or ($ids -notmatch '^[A-Za-z0-9.]+$')) { throw 'Lista de componentes inesperada.' }
            $options = '--wait --norestart --add ' + ($ids -join ' --add ')
            InstalarPaquete 'Microsoft.VisualStudio.Community' $options
        }
        Write-Host 'Revisa el espacio indicado antes de aceptar. Al terminar vuelve a ejecutar este bloque.'
        return
    }
    if (!$engine) {
        $remaining = EspacioDisponible
        Write-Host 'En Epic abre Unreal Engine > Biblioteca. Comprueba el tamano de 5.8 antes de instalar.'
        Write-Host "Para conservar 40 GiB de margen, intenta no superar $([math]::Max(0, [int]$remaining - 40)) GiB en C."
        Write-Host 'Omite simbolos de depuracion y plataformas adicionales. Si usas otra ruta define UE58_ROOT. Repite el bloque.'
        return
    }
    $version = Get-Content "$engine\Engine\Build\Build.version" -Raw | ConvertFrom-Json
    if ($version.MajorVersion -ne 5 -or $version.MinorVersion -ne 8) { throw 'Revisa la ruta de Unreal 5.8.' }
    if ((EspacioDisponible) -lt 40) { Write-Warning 'Quedan menos de 40 GiB. La cache y los binarios pueden agotar el disco.' }
    if (ConfirmarPaso 'Compilar SWGEmuClientEditor Win64 Development con dos tareas paralelas') {
        & "$engine\Engine\Build\BatchFiles\Build.bat" SWGEmuClientEditor Win64 Development "-Project=$project" -WaitMutex -MaxParallelActions=2
        if ($LASTEXITCODE -ne 0) { throw "Compilacion fallida ($LASTEXITCODE). Revisa el primer error de UnrealBuildTool." }
        Write-Host 'Compilacion terminada. El cliente sigue cerrado.'
    }
}
