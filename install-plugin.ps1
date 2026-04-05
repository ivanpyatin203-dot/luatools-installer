# Luatools plugin installer | .gg/luatools
param(
    [string]$DownloadLink,
    [string]$PluginName
)

$Host.UI.RawUI.WindowTitle = "Luatools plugin installer | .gg/luatools"
$name = "luatools"
$link = "https://github.com/madoiscool/ltsteamplugin/releases/latest/download/ltsteamplugin.zip"
$milleniumTimer = 5

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 > $null
Add-Type -AssemblyName System.IO.Compression.FileSystem

# Пути
$steam = (Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam" -ErrorAction SilentlyContinue).InstallPath
$steamToolsPath = "C:\Program Files\SteamTools"

$upperName = $name.Substring(0, 1).ToUpper() + $name.Substring(1).ToLower()
if ($DownloadLink) { $link = $DownloadLink }
if ($PluginName) { $name = $PluginName }

#### Logging defines ####
function Log {
    param ([string]$Type, [string]$Message, [boolean]$NoNewline = $false)

    $Type = $Type.ToUpper()
    switch ($Type) {
        "OK" { $foreground = "Green" }
        "INFO" { $foreground = "Cyan" }
        "ERR" { $foreground = "Red" }
        "WARN" { $foreground = "Yellow" }
        "LOG" { $foreground = "Magenta" }
        "AUX" { $foreground = "DarkGray" }
        default { $foreground = "White" }
    }

    $date = Get-Date -Format "HH:mm:ss"
    $prefix = if ($NoNewline) { "`r[$date] " } else { "[$date] " }
    Write-Host $prefix -ForegroundColor "Cyan" -NoNewline
    Write-Host "[$Type] $Message" -ForegroundColor $foreground -NoNewline:$NoNewline
}

Log "WARN" "Hey! Just letting you know that i'm working on a new version combining various scripts of the server"
Log "AUX" "Will include language support on THIS script too, luv y'all brazilians"
Write-Host

$ProgressPreference = 'SilentlyContinue'

# Останавливаем Steam
Get-Process steam -ErrorAction SilentlyContinue | Stop-Process -Force

#### Проверка SteamTools в C:\Program Files\SteamTools ####
function CheckSteamtools {
    # Проверяем наличие папки SteamTools
    if (Test-Path $steamToolsPath) {
        # Проверяем наличие основных файлов SteamTools
        $steamtoolsExe = Join-Path $steamToolsPath "SteamTools.exe"
        if (Test-Path $steamtoolsExe) {
            return $true
        }
    }
    return $false
}

# Функция для поиска SteamTools в других местах
function FindSteamToolsAlternative {
    $possiblePaths = @(
        "$env:LOCALAPPDATA\Programs\SteamTools",
        "$env:ProgramFiles\SteamTools",
        "${env:ProgramFiles(x86)}\SteamTools",
        "$env:USERPROFILE\AppData\Local\SteamTools",
        "$env:USERPROFILE\Desktop\Steam Tools"
    )
    
    foreach ($path in $possiblePaths) {
        if (Test-Path $path) {
            $steamtoolsExe = Join-Path $path "SteamTools.exe"
            if (Test-Path $steamtoolsExe) {
                return $path
            }
        }
    }
    return $null
}

# Проверяем установку SteamTools
if (CheckSteamtools) {
    Log "INFO" "SteamTools found in C:\Program Files\SteamTools"
} else {
    Log "WARN" "SteamTools not found in C:\Program Files\SteamTools"
    
    # Ищем в альтернативных местах
    $altPath = FindSteamToolsAlternative
    if ($altPath) {
        Log "INFO" "SteamTools found at: $altPath"
        $steamToolsPath = $altPath
    } else {
        Log "ERR" "SteamTools is not installed!"
        Log "WARN" "Please install SteamTools from: https://steam.tools/"
        Log "WARN" "Or download from: https://github.com/BeyondDimension/SteamTools/releases"
        
        Write-Host
        Log "WARN" "Press any key to continue without SteamTools (some features may not work)..."
        [void][System.Console]::ReadKey($true)
        Write-Host
    }
}

#### Millenium check ####
$milleniumInstalling = $false
if (-not $steam) {
    Log "ERR" "Steam not found in registry!"
    exit 1
}

$milleniumDll = Join-Path $steam "millennium.dll"
if (!(Test-Path $milleniumDll)) {
    Log "ERR" "Millenium not found, installation process will start in 5 seconds."
    Log "WARN" "Press any key to cancel the installation."
    
    for ($i = $milleniumTimer; $i -ge 0; $i--) {
        if ([Console]::KeyAvailable) {
            Write-Host
            Log "ERR" "Installation cancelled by user."
            exit
        }
        Log "LOG" "Installing Millenium in $i second(s)... Press any key to cancel." $true
        Start-Sleep -Seconds 1
    }
    Write-Host

    Log "INFO" "Installing millenium"
    try {
        Invoke-Expression "& { $(Invoke-RestMethod 'https://clemdotla.github.io/millennium-installer-ps1/millennium.ps1') } -NoLog -DontStart -SteamPath '$steam'"
        Log "OK" "Millenium done installing"
        $milleniumInstalling = $true
    } catch {
        Log "ERR" "Failed to install Millenium: $_"
        exit 1
    }
} else {
    Log "INFO" "Millenium already installed"
}

#### Plugin part ####
$pluginsPath = Join-Path $steam "plugins"
if (!(Test-Path $pluginsPath)) {
    New-Item -Path $pluginsPath -ItemType Directory -Force | Out-Null
}

$pluginInstallPath = Join-Path $pluginsPath $name
$pluginFound = $false

# Проверяем существующий плагин
foreach ($plugin in Get-ChildItem -Path $pluginsPath -Directory -ErrorAction SilentlyContinue) {
    $pluginJson = Join-Path $plugin.FullName "plugin.json"
    if (Test-Path $pluginJson) {
        try {
            $json = Get-Content $pluginJson -Raw | ConvertFrom-Json
            if ($json.name -eq $name) {
                Log "INFO" "Plugin already installed, updating it"
                $pluginInstallPath = $plugin.FullName
                $pluginFound = $true
                break
            }
        } catch {
            Log "WARN" "Invalid plugin.json in $($plugin.Name)"
        }
    }
}

# Скачиваем и устанавливаем плагин
$tempZip = Join-Path $env:TEMP "$name.zip"

Log "LOG" "Downloading $name from $link"
try {
    Invoke-WebRequest -Uri $link -OutFile $tempZip -UseBasicParsing
    if (!(Test-Path $tempZip)) {
        throw "Download failed"
    }
} catch {
    Log "ERR" "Failed to download $name : $_"
    exit 1
}

Log "LOG" "Unzipping $name to $pluginInstallPath"
try {
    # Удаляем старую папку если она существует
    if (Test-Path $pluginInstallPath) {
        Remove-Item $pluginInstallPath -Recurse -Force
    }
    
    # Распаковываем
    Expand-Archive -Path $tempZip -DestinationPath $pluginInstallPath -Force
    Log "OK" "Plugin extracted successfully"
} catch {
    Log "ERR" "Extraction failed: $_"
    exit 1
}

# Удаляем временный файл
if (Test-Path $tempZip) {
    Remove-Item $tempZip -Force -ErrorAction SilentlyContinue
}

Log "OK" "$upperName installed"

# Настройка конфига Millennium
$configPath = Join-Path $steam "ext/config.json"
$configDir = Split-Path $configPath

if (!(Test-Path $configDir)) {
    New-Item -Path $configDir -ItemType Directory -Force | Out-Null
}

# Создаем или обновляем конфиг
if (!(Test-Path $configPath)) {
    $config = @{
        plugins = @{
            enabledPlugins = @($name)
        }
        general = @{
            checkForMillenniumUpdates = $false
        }
    }
    $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
} else {
    $config = Get-Content $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    
    # Добавляем общие настройки
    if (-not $config.general) {
        $config | Add-Member -MemberType NoteProperty -Name "general" -Value @{}
    }
    $config.general.checkForMillenniumUpdates = $false
    
    # Добавляем плагины
    if (-not $config.plugins) {
        $config | Add-Member -MemberType NoteProperty -Name "plugins" -Value @{ enabledPlugins = @() }
    }
    if (-not $config.plugins.enabledPlugins) {
        $config.plugins.enabledPlugins = @()
    }
    
    # Добавляем наш плагин в список
    $pluginsList = @($config.plugins.enabledPlugins)
    if ($pluginsList -notcontains $name) {
        $pluginsList += $name
        $config.plugins.enabledPlugins = $pluginsList
    }
    
    $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
}

Log "OK" "Plugin enabled in Millennium"

# Очистка старых настроек
$betaPath = Join-Path $steam "package\beta"
if (Test-Path $betaPath) {
    Remove-Item $betaPath -Recurse -Force -ErrorAction SilentlyContinue
    Log "INFO" "Removed beta folder"
}

$cfgPath = Join-Path $steam "steam.cfg"
if (Test-Path $cfgPath) {
    Remove-Item $cfgPath -Force -ErrorAction SilentlyContinue
    Log "INFO" "Removed steam.cfg"
}

# Результат
Write-Host
if ($milleniumInstalling) {
    Log "WARN" "Steam startup will be longer, don't panic and don't touch anything in steam!"
}

# Запускаем Steam
$steamExe = Join-Path $steam "steam.exe"
if (Test-Path $steamExe) {
    Start-Process $steamExe -ArgumentList "-clearbeta"
    Log "INFO" "Starting Steam..."
} else {
    Log "ERR" "Steam executable not found at: $steamExe"
}

Write-Host
Log "OK" "Installation complete!"
Log "INFO" "Plugin: $upperName"
Log "INFO" "Location: $pluginInstallPath"
if (CheckSteamtools) {
    Log "OK" "SteamTools found at: $steamToolsPath"
} else {
    Log "WARN" "SteamTools not found - some features may be limited"
}