param(
    [ValidateSet('Menu','Install','Open','Uninstall')]
    [string]$Action = 'Menu',
    [ValidateSet('Discord','DiscordPTB','DiscordCanary')]
    [string]$Client
)

$ErrorActionPreference = 'Stop'
$dist = Join-Path $PSScriptRoot 'dist'
$config = Join-Path $env:APPDATA 'YoruCord'
$installedDist = Join-Path $config 'dist'
$files = 'patcher.js','preload.js','renderer.js','renderer.css'

function Get-DiscordInstallation([string]$Name) {
    $root = Join-Path $env:LOCALAPPDATA $Name
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -Directory -Filter 'app-*' |
        Where-Object { $_.Name -match '^app-\d+\.\d+\.\d+(\.\d+)?$' } |
        Sort-Object { [version]$_.Name.Substring(4) } -Descending |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "$Name.exe") } |
        Select-Object -First 1 |
        ForEach-Object {
            [pscustomobject]@{
                Name = $Name
                Exe = Join-Path $_.FullName "$Name.exe"
                Resources = Join-Path $_.FullName 'resources'
            }
        }
}

function Stop-DiscordClient([string]$Name) {
    $running = Get-Process -Name $Name -ErrorAction SilentlyContinue
    if ($running) {
        $running | Stop-Process
        $running | Wait-Process -Timeout 15 -ErrorAction SilentlyContinue
        if (Get-Process -Name $Name -ErrorAction SilentlyContinue) {
            throw "Feche o $Name totalmente e tente novamente."
        }
    }
}

function Start-DiscordClient($Installation) {
    Start-Process -FilePath $Installation.Exe -WorkingDirectory (Split-Path $Installation.Exe) -ArgumentList "--autoplay-policy=no-user-gesture-required"
}

function Show-YoruMenu {
    $banner = Join-Path $PSScriptRoot 'assets/yorucord-terminal.txt'
    $plain = [Console]::IsOutputRedirected -or (Test-Path Env:NO_COLOR)
    $ansi = -not $plain -and ($Host.UI.SupportsVirtualTerminal -or $env:WT_SESSION)
    Write-Host ''
    if (Test-Path -LiteralPath $banner) {
        $row = 0
        Get-Content -LiteralPath $banner | ForEach-Object {
            $row++
            if ($ansi) {
                $escape = [char]27
                Write-Host ("${escape}[38;2;{0};{1};{2}m{3}${escape}[0m" -f (151 + 14 * $row), (17 + 9 * $row), (29 + 11 * $row), $_)
            } elseif (-not $plain) {
                $shade = if ($row -lt 4) { 'DarkRed' } else { 'Red' }
                Write-Host $_ -ForegroundColor $shade
            } else {
                Write-Host $_
            }
        }
    } else {
        Write-Host '  YoruCord'
    }
    $status = if (Test-Path -LiteralPath (Join-Path $installedDist 'patcher.js')) {
        'Arquivos do mod instalados'
    } else { 'Primeira instalacao' }
    Write-Host ''
    Write-Host '  YoruCord | Launcher Windows'
    Write-Host "  $status"
    Write-Host ''
    Write-Host '  [1] Abrir Discord com YoruCord'
    Write-Host '  [2] Instalar ou reparar'
    Write-Host '  [3] Desinstalar e restaurar o Discord'
    Write-Host '  [0] Sair'
    Write-Host ''
    while ($true) {
        $choice = Read-Host '  Escolha uma opcao [1]'
        if ($null -eq $choice) { return 'Exit' }
        switch ($choice.Trim()) {
            '' { return 'Open' }
            '1' { return 'Open' }
            '2' { return 'Install' }
            '3' { return 'Uninstall' }
            '0' { return 'Exit' }
            'q' { return 'Exit' }
            default { Write-Host '  Opcao invalida. Use 0, 1, 2 ou 3.' }
        }
    }
}

if ($Action -eq 'Menu') {
    $Action = Show-YoruMenu
    if ($Action -eq 'Exit') { exit 0 }
}

try {
    $installs = @(foreach ($name in 'Discord','DiscordPTB','DiscordCanary') { Get-DiscordInstallation $name })
    if (-not $installs.Count) { throw 'Instale e abra o Discord oficial pelo menos uma vez.' }

    $savedClient = Join-Path $config 'launcher-client'
    if (-not $Client -and (Test-Path -LiteralPath $savedClient) -and $Action -eq 'Open') {
        $Client = (Get-Content -LiteralPath $savedClient -TotalCount 1).Trim()
    }
    if ($Client) {
        $installation = $installs | Where-Object Name -eq $Client | Select-Object -First 1
    } elseif ($installs.Count -eq 1) {
        $installation = $installs[0]
    } else {
        foreach ($item in $installs) { Write-Host $item.Name }
        $selected = Read-Host 'Digite o nome da instalacao'
        $installation = $installs | Where-Object Name -eq $selected | Select-Object -First 1
    }
    if (-not $installation) { throw 'Instalacao do Discord nao encontrada.' }

    $resources = $installation.Resources
    $app = Join-Path $resources 'app'
    $index = Join-Path $app 'index.js'
    $asar = Join-Path $resources 'app.asar'
    $backup = Join-Path $resources '_app.asar'
    $current = if (Test-Path -LiteralPath $index) { Get-Content -LiteralPath $index -Raw } else { '' }
    $isYoru = $current.Contains('// YoruCord Loader')
    $isEndcord = $current.Contains('// Endcord Loader') -and $current.Contains("'Endcord', 'dist', 'patcher.js'")

    if ($Action -eq 'Open' -and $isYoru -and (Test-Path -LiteralPath (Join-Path $installedDist 'patcher.js'))) {
        Start-DiscordClient $installation
        exit 0
    }

    if ($Action -eq 'Uninstall') {
        if (-not $isYoru) { Write-Host 'O YoruCord ja esta removido desse Discord.'; exit 0 }
        if (-not (Test-Path -LiteralPath $backup)) { throw 'O app.asar original nao foi encontrado. Repare o Discord oficial.' }
        Stop-DiscordClient $installation.Name
        if (-not (Test-Path -LiteralPath $asar)) { Move-Item -LiteralPath $backup -Destination $asar }
        Remove-Item -LiteralPath $app -Recurse
        Write-Host 'Discord restaurado.'
        exit 0
    }

    if ((Test-Path -LiteralPath $app) -and -not ($isYoru -or $isEndcord)) {
        throw 'O Discord usa outro carregador. Remova o mod anterior antes de instalar.'
    }
    if (-not (Test-Path -LiteralPath $asar) -and -not (Test-Path -LiteralPath $backup)) {
        throw 'O app.asar original nao foi encontrado. Repare o Discord oficial.'
    }
    foreach ($file in $files) {
        $item = Get-Item -LiteralPath (Join-Path $dist $file)
        if ($item.Length -eq 0) { throw "Arquivo vazio: $file" }
    }

    Stop-DiscordClient $installation.Name
    New-Item -ItemType Directory -Path $installedDist -Force | Out-Null
    foreach ($file in $files) {
        $target = Join-Path $installedDist $file
        $temp = "$target.new"
        Copy-Item -LiteralPath (Join-Path $dist $file) -Destination $temp -Force
        Move-Item -LiteralPath $temp -Destination $target -Force
    }

    $next = Join-Path $resources ('app-yorucord-' + [guid]::NewGuid().ToString('N'))
    $previous = "$next-previous"
    $copiedAsar = $false
    New-Item -ItemType Directory -Path $next | Out-Null
    try {
        Set-Content -LiteralPath (Join-Path $next 'package.json') -Value '{"name":"discord","main":"index.js"}' -Encoding ASCII
        Set-Content -LiteralPath (Join-Path $next 'index.js') -Encoding ASCII -Value @'
// YoruCord Loader
const { join } = require('path');
try {
    require(join(process.env.APPDATA, 'YoruCord', 'dist', 'patcher.js'));
} catch (error) {
    console.error('[YoruCord] Failed to load the mod:', error);
    require(join(__dirname, '..', '_app.asar'));
}
'@
        if (Test-Path -LiteralPath $asar) {
            Copy-Item -LiteralPath $asar -Destination $backup -Force
            $copiedAsar = $true
        }
        if (Test-Path -LiteralPath $app) { Move-Item -LiteralPath $app -Destination $previous }
        Move-Item -LiteralPath $next -Destination $app
        if ($copiedAsar) { Remove-Item -LiteralPath $asar }
    } catch {
        if (Test-Path -LiteralPath $previous) {
            if (Test-Path -LiteralPath $app) { Remove-Item -LiteralPath $app -Recurse }
            Move-Item -LiteralPath $previous -Destination $app
        }
        throw
    } finally {
        if (Test-Path -LiteralPath $next) { Remove-Item -LiteralPath $next -Recurse }
    }
    if (Test-Path -LiteralPath $previous) { Remove-Item -LiteralPath $previous -Recurse }
    Set-Content -LiteralPath $savedClient -Value $installation.Name -Encoding ASCII
    Start-DiscordClient $installation
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
