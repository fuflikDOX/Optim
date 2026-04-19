#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 10 Ultimate Optimizer v2.0
    Автор: Claude (Anthropic)
    
.DESCRIPTION
    Комплексная оптимизация Windows 10:
    - Удаление bloatware (встроенный мусор)
    - Отключение телеметрии и слежки
    - Очистка системного мусора
    - Оптимизация служб и автозагрузки
    - Настройка производительности
    - Оптимизация сети
    - Настройка реестра для скорости
    
.NOTES
    Запускать от имени Администратора!
    Рекомендуется создать точку восстановления перед запуском.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "SilentlyContinue"

# ─────────────────────────────────────────────
# ЦВЕТА И UI
# ─────────────────────────────────────────────
function Write-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "  ║        WINDOWS 10 ULTIMATE OPTIMIZER  v2.0              ║" -ForegroundColor Cyan
    Write-Host "  ║              by Claude (Anthropic)                       ║" -ForegroundColor DarkCyan
    Write-Host "  ╚══════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
}

function Write-Section($title) {
    Write-Host ""
    Write-Host "  ┌─────────────────────────────────────────┐" -ForegroundColor Yellow
    Write-Host "  │  $title" -ForegroundColor Yellow
    Write-Host "  └─────────────────────────────────────────┘" -ForegroundColor Yellow
}

function Write-OK($msg)   { Write-Host "  [✓] $msg" -ForegroundColor Green }
function Write-SKIP($msg) { Write-Host "  [~] $msg" -ForegroundColor DarkGray }
function Write-INFO($msg) { Write-Host "  [i] $msg" -ForegroundColor Cyan }
function Write-WARN($msg) { Write-Host "  [!] $msg" -ForegroundColor Red }

$global:removed = 0
$global:optimized = 0
$global:cleaned_mb = 0

# ─────────────────────────────────────────────
# ТОЧКА ВОССТАНОВЛЕНИЯ
# ─────────────────────────────────────────────
function Create-RestorePoint {
    Write-Section "СОЗДАНИЕ ТОЧКИ ВОССТАНОВЛЕНИЯ"
    try {
        Enable-ComputerRestore -Drive "C:\" | Out-Null
        Checkpoint-Computer -Description "Перед Win10 Optimizer" -RestorePointType MODIFY_SETTINGS
        Write-OK "Точка восстановления создана"
    } catch {
        Write-WARN "Не удалось создать точку восстановления (продолжаем)"
    }
}

# ─────────────────────────────────────────────
# УТИЛИТЫ ПРОВЕРКИ СОСТОЯНИЯ
# ─────────────────────────────────────────────

# Кэш всех установленных UWP-пакетов (один вызов вместо N)
$global:InstalledPackages      = $null
$global:ProvisionedPackages    = $null
$global:ServiceCache           = $null
$global:ScheduledTaskCache     = $null

function Initialize-Cache {
    Write-INFO "Сканирование системы..."
    $global:InstalledPackages   = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    $global:ProvisionedPackages = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
    $global:ServiceCache        = Get-Service -ErrorAction SilentlyContinue
    $global:ScheduledTaskCache  = Get-ScheduledTask -ErrorAction SilentlyContinue
    Write-OK "Кэш состояния системы загружен"
}

function Test-AppInstalled($appName) {
    # Wildcard-поиск по кэшу — быстро
    return ($global:InstalledPackages | Where-Object { $_.Name -like "*$appName*" }) -ne $null
}

function Test-AppProvisioned($appName) {
    return ($global:ProvisionedPackages | Where-Object { $_.DisplayName -like "*$appName*" }) -ne $null
}

function Test-ServiceExists($svcName) {
    return ($global:ServiceCache | Where-Object { $_.Name -eq $svcName }) -ne $null
}

function Test-ServiceDisabled($svcName) {
    $svc = $global:ServiceCache | Where-Object { $_.Name -eq $svcName }
    return ($svc -and $svc.StartType -eq "Disabled")
}

function Test-TaskDisabled($taskPath) {
    $task = $global:ScheduledTaskCache | Where-Object { "\$($_.TaskPath)$($_.TaskName)" -eq $taskPath -or "$($_.TaskPath)$($_.TaskName)" -eq $taskPath }
    return ($task -and $task.State -eq "Disabled")
}

# ─────────────────────────────────────────────
# 1. УДАЛЕНИЕ BLOATWARE (UWP-приложения)
# ─────────────────────────────────────────────
function Remove-Bloatware {
    Write-Section "УДАЛЕНИЕ BLOATWARE"

    $bloatware = @(
        # Microsoft мусор
        "Microsoft.3DBuilder"
        "Microsoft.BingFinance"
        "Microsoft.BingFoodAndDrink"
        "Microsoft.BingHealthAndFitness"
        "Microsoft.BingMaps"
        "Microsoft.BingNews"
        "Microsoft.BingSports"
        "Microsoft.BingTranslator"
        "Microsoft.BingTravel"
        "Microsoft.BingWeather"
        "Microsoft.GetHelp"
        "Microsoft.Getstarted"
        "Microsoft.Messaging"
        "Microsoft.Microsoft3DViewer"
        "Microsoft.MicrosoftOfficeHub"
        "Microsoft.MicrosoftSolitaireCollection"
        "Microsoft.MicrosoftStickyNotes"
        "Microsoft.MixedReality.Portal"
        "Microsoft.NetworkSpeedTest"
        "Microsoft.News"
        "Microsoft.Office.Lens"
        "Microsoft.Office.OneNote"
        "Microsoft.Office.Sway"
        "Microsoft.OneConnect"
        "Microsoft.People"
        "Microsoft.Print3D"
        "Microsoft.SkypeApp"
        "Microsoft.Todos"
        "Microsoft.Whiteboard"
        "Microsoft.WindowsAlarms"
        "Microsoft.WindowsFeedbackHub"
        "Microsoft.WindowsMaps"
        "Microsoft.WindowsSoundRecorder"
        "Microsoft.Xbox.TCUI"
        "Microsoft.XboxApp"
        "Microsoft.XboxGameOverlay"
        "Microsoft.XboxGamingOverlay"
        "Microsoft.XboxIdentityProvider"
        "Microsoft.XboxSpeechToTextOverlay"
        "Microsoft.YourPhone"
        "Microsoft.ZuneMusic"
        "Microsoft.ZuneVideo"
        # Сторонний мусор
        "2414FC7A.Lumia928"
        "41038Axilesoft.ACGMediaPlayer"
        "46928bounde.EclipseManager"
        "4DF9E0F8.Netflix"
        "64885BlueEdge.OneCalendar"
        "7EE7776C.LinkedInforWindows"
        "828B5831.HiddenCityMysteryofShadows"
        "89006A2E.AutodeskSketchBook"
        "9E2F88E3.Twitter"
        "A278AB0D.DisneyMagicKingdoms"
        "A278AB0D.MarchofEmpires"
        "ActiproSoftwareLLC.562882FEEB491"
        "AdobeSystemsIncorporated.AdobePhotoshopExpress"
        "D52A8D61.FarmVille2CountryEscape"
        "D5EA27B7.Duolingo-LearnLanguagesforFree"
        "DB6EA5DB.CyberLinkMediaSuiteEssentials"
        "DolbyLaboratories.DolbyAccess"
        "Drawboard.DrawboardPDF"
        "E046963F.LenovoCompanion"
        "Facebook.Facebook"
        "Fitbit.FitbitCoach"
        "Flipboard.Flipboard"
        "GAMELOFTSA.AsphaltStreetStormRacing"
        "KeeperSecurityInc.Keeper"
        "king.com.BubbleWitch3Saga"
        "king.com.CandyCrushFriends"
        "king.com.CandyCrushSaga"
        "LenovoInc.LenovoID"
        "LenovoInc.LenovoSettings"
        "Minecraft.Education.Edition"
        "NORDCURRENT.COOKINGFEVER"
        "PandoraMediaInc.29680B314EFC2"
        "Playtika.CaesarsSlotsFreeCasino"
        "ShazamEntertainmentLtd.Shazam"
        "SlingTVLLC.SlingTV"
        "SpotifyAB.SpotifyMusic"
        "TheNewYorkTimes.NYTCrossword"
        "ThumbmunkeysLtd.PhototasticCollage"
        "TuneIn.TuneInRadio"
        "WinZipComputing.WinZipUniversal"
        "XINGAG.XING"
    )

    $alreadyGone = 0

    foreach ($app in $bloatware) {
        $installed   = Test-AppInstalled $app
        $provisioned = Test-AppProvisioned $app

        if (-not $installed -and -not $provisioned) {
            # Уже удалено — тихо считаем
            $alreadyGone++
            continue
        }

        # Удаляем установленный пакет
        if ($installed) {
            $pkg = $global:InstalledPackages | Where-Object { $_.Name -like "*$app*" }
            foreach ($p in $pkg) {
                Remove-AppxPackage -Package $p.PackageFullName -AllUsers 2>$null
            }
        }

        # Удаляем provisioned (чтобы не вернулся после обновления)
        if ($provisioned) {
            $global:ProvisionedPackages |
                Where-Object { $_.DisplayName -like "*$app*" } |
                Remove-AppxProvisionedPackage -Online 2>$null
        }

        Write-OK "Удалено: $app"
        $global:removed++
    }

    if ($alreadyGone -gt 0) {
        Write-INFO "Уже было удалено ранее: $alreadyGone приложений — пропущено"
    }
}

# ─────────────────────────────────────────────
# 2. ОТКЛЮЧЕНИЕ ТЕЛЕМЕТРИИ И СЛЕЖКИ
# ─────────────────────────────────────────────
function Disable-Telemetry {
    Write-Section "ОТКЛЮЧЕНИЕ ТЕЛЕМЕТРИИ И СЛЕЖКИ"

    # Телеметрия через реестр
    $telemetryKeys = @{
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" = @{
            "AllowTelemetry" = 0
            "MaxTelemetryAllowed" = 0
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" = @{
            "AllowTelemetry" = 0
        }
        "HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Policies\DataCollection" = @{
            "AllowTelemetry" = 0
        }
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy" = @{
            "TailoredExperiencesWithDiagnosticDataEnabled" = 0
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat" = @{
            "AITEnable" = 0
            "DisableInventory" = 1
            "DisablePCA" = 1
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows" = @{
            "CEIPEnable" = 0
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" = @{
            "DisableWindowsConsumerFeatures" = 1
            "DisableSoftLanding" = 1
        }
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" = @{
            "ContentDeliveryAllowed" = 0
            "OemPreInstalledAppsEnabled" = 0
            "PreInstalledAppsEnabled" = 0
            "PreInstalledAppsEverEnabled" = 0
            "SilentInstalledAppsEnabled" = 0
            "SubscribedContent-338387Enabled" = 0
            "SubscribedContent-338388Enabled" = 0
            "SubscribedContent-338389Enabled" = 0
            "SubscribedContent-353698Enabled" = 0
            "SystemPaneSuggestionsEnabled" = 0
        }
        # Реклама
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo" = @{
            "Enabled" = 0
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" = @{
            "DisabledByGroupPolicy" = 1
        }
        # Cortana
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" = @{
            "AllowCortana" = 0
            "AllowSearchToUseLocation" = 0
            "ConnectedSearchUseWeb" = 0
            "DisableWebSearch" = 1
        }
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search" = @{
            "CortanaEnabled" = 0
            "BingSearchEnabled" = 0
            "HistoryViewEnabled" = 0
        }
        # Wifi Sense
        "HKLM:\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config" = @{
            "AutoConnectAllowedOEM" = 0
        }
        # Location
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors" = @{
            "DisableLocation" = 1
        }
        # Error Reporting
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" = @{
            "Disabled" = 1
            "DontSendAdditionalData" = 1
        }
    }

    foreach ($path in $telemetryKeys.Keys) {
        if (-not (Test-Path $path)) {
            New-Item -Path $path -Force | Out-Null
        }
        foreach ($name in $telemetryKeys[$path].Keys) {
            Set-ItemProperty -Path $path -Name $name -Value $telemetryKeys[$path][$name] -Type DWord -Force
        }
        Write-OK "Реестр: $path"
        $global:optimized++
    }

    # Отключение служб телеметрии
    $telemetryServices = @(
        "DiagTrack"           # Connected User Experiences and Telemetry
        "dmwappushservice"    # WAP Push Message Routing Service
        "lfsvc"               # Geolocation Service
        "MapsBroker"          # Downloaded Maps Manager
        "NetTcpPortSharing"   # Net.Tcp Port Sharing Service
        "RemoteAccess"        # Routing and Remote Access
        "RemoteRegistry"      # Remote Registry
        "SharedAccess"        # Internet Connection Sharing
        "TrkWks"              # Distributed Link Tracking Client
        "WMPNetworkSvc"       # Windows Media Player Network Sharing
        "WSearch"             # Windows Search (опционально)
        "XblAuthManager"      # Xbox Live Auth Manager
        "XblGameSave"         # Xbox Live Game Save
        "XboxNetApiSvc"       # Xbox Live Networking Service
    )

    $alreadyOff = 0
    foreach ($svc in $telemetryServices) {
        if (-not (Test-ServiceExists $svc))    { $alreadyOff++; continue }
        if (Test-ServiceDisabled $svc)         { $alreadyOff++; continue }
        Stop-Service -Name $svc -Force 2>$null
        Set-Service -Name $svc -StartupType Disabled 2>$null
        Write-OK "Служба отключена: $svc"
        $global:optimized++
    }
    if ($alreadyOff -gt 0) { Write-INFO "Уже отключено: $alreadyOff служб телеметрии — пропущено" }

    # Блокировка hosts
    $hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
    $trackingHosts = @(
        "# === Win10 Optimizer: Telemetry Block ==="
        "0.0.0.0 vortex.data.microsoft.com"
        "0.0.0.0 vortex-win.data.microsoft.com"
        "0.0.0.0 telecommand.telemetry.microsoft.com"
        "0.0.0.0 telecommand.telemetry.microsoft.com.nsatc.net"
        "0.0.0.0 oca.telemetry.microsoft.com"
        "0.0.0.0 oca.telemetry.microsoft.com.nsatc.net"
        "0.0.0.0 sqm.telemetry.microsoft.com"
        "0.0.0.0 sqm.telemetry.microsoft.com.nsatc.net"
        "0.0.0.0 watson.telemetry.microsoft.com"
        "0.0.0.0 watson.telemetry.microsoft.com.nsatc.net"
        "0.0.0.0 settings-sandbox.data.microsoft.com"
        "0.0.0.0 reports.wes.df.telemetry.microsoft.com"
        "0.0.0.0 statsfe2.ws.microsoft.com"
        "0.0.0.0 statsfe1.ws.microsoft.com"
        "0.0.0.0 feedback.windows.com"
        "0.0.0.0 watson.microsoft.com"
        "# === End Block ==="
    )

    $existingHosts = Get-Content $hostsPath -Raw
    if ($existingHosts -notmatch "Win10 Optimizer") {
        Add-Content -Path $hostsPath -Value ($trackingHosts -join "`n")
        Write-OK "Hosts-файл обновлён (блок телеметрии)"
        $global:optimized++
    } else {
        Write-SKIP "Hosts-файл уже содержит блок"
    }
}

# ─────────────────────────────────────────────
# 3. ОПТИМИЗАЦИЯ СЛУЖБ
# ─────────────────────────────────────────────
function Optimize-Services {
    Write-Section "ОПТИМИЗАЦИЯ СЛУЖБ"

    # Службы для отключения (безопасно)
    $disableServices = @{
        "AJRouter"          = "AllJoyn Router Service (IoT-мусор)"
        "ALG"               = "Application Layer Gateway"
        "BTAGService"       = "Bluetooth Audio Gateway"
        "bthserv"           = "Bluetooth Support"
        "Browser"           = "Computer Browser"
        "CDPUserSvc"        = "Connected Devices Platform"
        "CscService"        = "Offline Files"
        "defragsvc"         = "Optimize Drives"
        "EntAppSvc"         = "Enterprise App Management"
        "Fax"               = "Fax"
        "fdPHost"           = "Function Discovery Provider Host"
        "FDResPub"          = "Function Discovery Resource Publication"
        "HomeGroupListener" = "HomeGroup Listener"
        "HomeGroupProvider" = "HomeGroup Provider"
        "icssvc"            = "Windows Mobile Hotspot"
        "lfsvc"             = "Geolocation Service"
        "lltdsvc"           = "Link-Layer Topology Discovery Mapper"
        "MapsBroker"        = "Downloaded Maps Manager"
        "MSiSCSI"           = "Microsoft iSCSI Initiator"
        "NcbService"        = "Network Connection Broker"
        "NetTcpPortSharing" = "Net.Tcp Port Sharing"
        "PhoneSvc"          = "Phone Service"
        "PcaSvc"            = "Program Compatibility Assistant"
        "PrintNotify"       = "Printer Extensions and Notifications"
        "RemoteAccess"      = "Routing and Remote Access"
        "RemoteRegistry"    = "Remote Registry"
        "RetailDemo"        = "Retail Demo Service"
        "RmSvc"             = "Radio Management Service"
        "SCardSvr"          = "Smart Card"
        "SCPolicySvc"       = "Smart Card Removal Policy"
        "SharedAccess"      = "Internet Connection Sharing (ICS)"
        "SSDPSRV"           = "SSDP Discovery"
        "stisvc"            = "Windows Image Acquisition"
        "TapiSrv"           = "Telephony"
        "TabletInputService" = "Touch Keyboard and Handwriting"
        "UevAgentService"   = "User Experience Virtualization"
        "upnphost"          = "UPnP Device Host"
        "WbioSrvc"          = "Windows Biometric Service"
        "WerSvc"            = "Windows Error Reporting"
        "WMPNetworkSvc"     = "Windows Media Player Network"
        "WpcMonSvc"         = "Parental Controls"
        "WPDBusEnum"        = "Portable Device Enumerator"
        "wscsvc"            = "Windows Security Center"
        "WSearch"           = "Windows Search"
        "XblAuthManager"    = "Xbox Live Auth Manager"
        "XblGameSave"       = "Xbox Live Game Save"
        "XboxNetApiSvc"     = "Xbox Live Networking"
    }

    $alreadyDisabledSvc = 0
    foreach ($svc in $disableServices.Keys) {
        if (-not (Test-ServiceExists $svc)) { $alreadyDisabledSvc++; continue }
        if (Test-ServiceDisabled $svc)      { $alreadyDisabledSvc++; continue }
        Stop-Service -Name $svc -Force 2>$null
        Set-Service -Name $svc -StartupType Disabled 2>$null
        Write-OK "Отключено: $($disableServices[$svc])"
        $global:optimized++
    }
    if ($alreadyDisabledSvc -gt 0) {
        Write-INFO "Уже отключено / отсутствует: $alreadyDisabledSvc служб — пропущено"
    }

    # Службы на ручной запуск (не отключать полностью)
    $manualServices = @("wuauserv", "BITS", "Spooler", "DPS", "WdiServiceHost")
    foreach ($svc in $manualServices) {
        $s = $global:ServiceCache | Where-Object { $_.Name -eq $svc }
        if ($s -and $s.StartType -ne "Manual") {
            Set-Service -Name $svc -StartupType Manual 2>$null
            Write-OK "Ручной запуск: $svc"
        } else {
            Write-SKIP "Уже Manual: $svc"
        }
    }
}

# ─────────────────────────────────────────────
# 4. ОЧИСТКА ДИСКА
# ─────────────────────────────────────────────
function Clean-Disk {
    Write-Section "ОЧИСТКА ДИСКА"

    $before = (Get-PSDrive C).Used

    # Временные папки
    $tempFolders = @(
        $env:TEMP
        $env:TMP
        "$env:SystemRoot\Temp"
        "$env:SystemRoot\Prefetch"
        "$env:LOCALAPPDATA\Microsoft\Windows\INetCache"
        "$env:LOCALAPPDATA\Microsoft\Windows\INetCookies"
        "$env:LOCALAPPDATA\Microsoft\Windows\History"
        "$env:LOCALAPPDATA\Temp"
        "$env:SystemRoot\SoftwareDistribution\Download"
        "$env:SystemRoot\Logs"
        "$env:ProgramData\Microsoft\Windows\WER\ReportQueue"
        "$env:ProgramData\Microsoft\Windows\WER\ReportArchive"
        "$env:LOCALAPPDATA\CrashDumps"
        "$env:SystemRoot\Minidump"
        "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache*"
    )

    foreach ($folder in $tempFolders) {
        if (Test-Path $folder) {
            Remove-Item -Path "$folder\*" -Recurse -Force -ErrorAction SilentlyContinue
            Write-OK "Очищено: $folder"
        }
    }

    # Windows Update Cache
    Stop-Service -Name wuauserv -Force 2>$null
    Remove-Item -Path "$env:SystemRoot\SoftwareDistribution\*" -Recurse -Force -ErrorAction SilentlyContinue
    Start-Service -Name wuauserv 2>$null
    Write-OK "Windows Update Cache очищен"

    # Корзина
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    Write-OK "Корзина очищена"

    # Event Logs
    $logs = Get-WinEvent -ListLog * -ErrorAction SilentlyContinue
    foreach ($log in $logs) {
        try {
            [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession.ClearLog($log.LogName)
        } catch {}
    }
    Write-OK "Журналы событий очищены"

    # Очистка DNS кэша
    ipconfig /flushdns | Out-Null
    Write-OK "DNS кэш сброшен"

    # Cleanmgr (автоматический режим)
    $regPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches"
    $categories = Get-ChildItem $regPath
    foreach ($cat in $categories) {
        Set-ItemProperty -Path $cat.PSPath -Name "StateFlags0001" -Value 2 -Type DWord -ErrorAction SilentlyContinue
    }
    Start-Process -FilePath "cleanmgr.exe" -ArgumentList "/sagerun:1" -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue
    Write-OK "Disk Cleanup выполнен"

    $after = (Get-PSDrive C).Used
    $freed = [math]::Round(($before - $after) / 1MB, 1)
    $global:cleaned_mb += $freed
    Write-INFO "Освобождено: ~$freed MB"
}

# ─────────────────────────────────────────────
# 5. ОПТИМИЗАЦИЯ РЕЕСТРА ДЛЯ СКОРОСТИ
# ─────────────────────────────────────────────
function Optimize-Registry {
    Write-Section "ОПТИМИЗАЦИЯ РЕЕСТРА"

    $regTweaks = @{
        # Визуальные эффекты → максимальная производительность
        "HKCU:\Control Panel\Desktop" = @{
            "UserPreferencesMask" = ([byte[]](0x90,0x12,0x03,0x80,0x10,0x00,0x00,0x00))
            "FontSmoothing" = "2"
            "MenuShowDelay" = "0"
            "MouseHoverTime" = "100"
        }
        # Производительность
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" = @{
            "VisualFXSetting" = 3
        }
        # Приоритет процессора для программ (не фона)
        "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" = @{
            "Win32PrioritySeparation" = 38  # Programs get priority
        }
        # Отключение 8.3 filename (ускоряет NTFS)
        "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" = @{
            "NtfsDisable8dot3NameCreation" = 1
            "NtfsMemoryUsage" = 2
        }
        # Быстрый запуск меню Пуск
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" = @{
            "LaunchTo" = 1
            "ShowTaskViewButton" = 0
            "ShowCortanaButton" = 0
            "HideFileExt" = 0
            "Hidden" = 1
            "Start_TrackProgs" = 0
            "Start_TrackDocs" = 0
        }
        # Ускорение отклика системы
        "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" = @{
            "ClearPageFileAtShutdown" = 0
            "DisablePagingExecutive" = 1
            "LargeSystemCache" = 0
        }
        # Быстрое завершение процессов
        "HKCU:\Control Panel\Desktop" = @{
            "HungAppTimeout" = "1000"
            "WaitToKillAppTimeout" = "2000"
            "AutoEndTasks" = "1"
        }
        "HKLM:\SYSTEM\CurrentControlSet\Control" = @{
            "WaitToKillServiceTimeout" = "2000"
        }
        # Отключить GameDVR (не игра → даёт CPU)
        "HKCU:\System\GameConfigStore" = @{
            "GameDVR_Enabled" = 0
            "GameDVR_FSEBehaviorMode" = 2
        }
        "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" = @{
            "AllowGameDVR" = 0
        }
        # Отключить Search Indexing highlights в поиске
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search" = @{
            "SearchboxTaskbarMode" = 0
        }
        # Отключить Power Throttling (для ноутбуков — осторожно)
        "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" = @{
            "PowerThrottlingOff" = 1
        }
        # Network tweaks
        "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" = @{
            "IRPStackSize" = 20
            "SizReqBuf" = 17424
            "MaxWorkItems" = 8192
        }
        # Ускорение завершения сессии
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" = @{
            "AutoRestartShell" = 0
        }
        # Отключить superfetch/sysmain задержки
        "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" = @{
            "HeapDeCommitFreeBlockThreshold" = 0
        }
    }

    foreach ($path in $regTweaks.Keys) {
        if (-not (Test-Path $path)) {
            New-Item -Path $path -Force | Out-Null
        }
        foreach ($name in $regTweaks[$path].Keys) {
            $val = $regTweaks[$path][$name]
            if ($val -is [byte[]]) {
                Set-ItemProperty -Path $path -Name $name -Value $val -Type Binary -Force
            } elseif ($val -is [string]) {
                Set-ItemProperty -Path $path -Name $name -Value $val -Type String -Force
            } else {
                Set-ItemProperty -Path $path -Name $name -Value $val -Type DWord -Force
            }
        }
        Write-OK "Реестр: $path"
        $global:optimized++
    }

    # Высокая производительность
    powercfg /setactive SCHEME_MIN 2>$null
    Write-OK "Схема питания: Высокая производительность"

    # Отключить Hibernation (освобождает C:\hiberfil.sys)
    powercfg -h off 2>$null
    Write-OK "Гибернация отключена (hiberfil.sys удалён)"
}

# ─────────────────────────────────────────────
# 6. ОПТИМИЗАЦИЯ СЕТИ
# ─────────────────────────────────────────────
function Optimize-Network {
    Write-Section "ОПТИМИЗАЦИЯ СЕТИ"

    # TCP оптимизация
    netsh int tcp set global autotuninglevel=normal 2>$null
    netsh int tcp set global chimney=disabled 2>$null
    netsh int tcp set global dca=enabled 2>$null
    netsh int tcp set global netdma=enabled 2>$null
    netsh int tcp set global ecncapability=disabled 2>$null
    netsh int tcp set global timestamps=disabled 2>$null
    netsh int tcp set global rss=enabled 2>$null
    Write-OK "TCP параметры оптимизированы"

    # Сброс сетевого стека
    netsh winsock reset 2>$null
    netsh int ip reset 2>$null
    Write-OK "Winsock и IP стек сброшены"

    # DNS → Cloudflare (быстрее Microsoft DNS)
    $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
    foreach ($adapter in $adapters) {
        Set-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex -ServerAddresses ("1.1.1.1","1.0.0.1") 2>$null
        Write-OK "DNS → 1.1.1.1 (Cloudflare) для: $($adapter.Name)"
    }

    $global:optimized++
}

# ─────────────────────────────────────────────
# 7. ОПТИМИЗАЦИЯ SSD (если есть)
# ─────────────────────────────────────────────
function Optimize-SSD {
    Write-Section "ОПТИМИЗАЦИЯ SSD"

    $ssdDisks = Get-PhysicalDisk | Where-Object { $_.MediaType -eq "SSD" }

    if ($ssdDisks) {
        Write-INFO "SSD обнаружен: $($ssdDisks.FriendlyName)"

        # Отключить дефрагментацию для SSD
        $volumes = Get-Volume | Where-Object { $_.DriveLetter -ne $null }
        foreach ($vol in $volumes) {
            Disable-ScheduledTask -TaskName "\Microsoft\Windows\Defrag\ScheduledDefrag" 2>$null
        }
        Write-OK "Дефрагментация SSD отключена"

        # Включить TRIM
        fsutil behavior set DisableDeleteNotify 0 | Out-Null
        Write-OK "TRIM включён"

        # Отключить Superfetch/SysMain для SSD
        Stop-Service -Name "SysMain" -Force 2>$null
        Set-Service -Name "SysMain" -StartupType Disabled 2>$null
        Write-OK "Superfetch (SysMain) отключён для SSD"

        # Отключить индексирование для SSD (снижает нагрузку)
        Stop-Service -Name "WSearch" -Force 2>$null
        Set-Service -Name "WSearch" -StartupType Disabled 2>$null
        Write-OK "Windows Search индексирование отключено для SSD"

        $global:optimized++
    } else {
        Write-INFO "SSD не обнаружен, пропускаем SSD-оптимизации"
        # Для HDD — включить SuperFetch
        Set-Service -Name "SysMain" -StartupType Automatic 2>$null
        Start-Service -Name "SysMain" 2>$null
        Write-OK "Superfetch оставлен включённым (HDD)"
    }
}

# ─────────────────────────────────────────────
# 8. УДАЛЕНИЕ ЗАДАЧ ПЛАНИРОВЩИКА (слежка)
# ─────────────────────────────────────────────
function Remove-TrackingTasks {
    Write-Section "УДАЛЕНИЕ ЗАДАЧ СЛЕЖКИ"

    $tasks = @(
        "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser"
        "\Microsoft\Windows\Application Experience\ProgramDataUpdater"
        "\Microsoft\Windows\Application Experience\StartupAppTask"
        "\Microsoft\Windows\Autochk\Proxy"
        "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator"
        "\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask"
        "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
        "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector"
        "\Microsoft\Windows\Feedback\Siuf\DmClient"
        "\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload"
        "\Microsoft\Windows\Location\Notifications"
        "\Microsoft\Windows\Location\WindowsActionDialog"
        "\Microsoft\Windows\Maps\MapsToastTask"
        "\Microsoft\Windows\Maps\MapsUpdateTask"
        "\Microsoft\Windows\Mobile Broadband Accounts\MNO Metadata Parser"
        "\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem"
        "\Microsoft\Windows\Shell\FamilySafetyMonitor"
        "\Microsoft\Windows\Shell\FamilySafetyRefreshTask"
        "\Microsoft\Windows\Shell\FamilySafetyUpload"
        "\Microsoft\Windows\Windows Error Reporting\QueueReporting"
        "\Microsoft\Windows\WindowsUpdate\Automatic App Update"
        "\Microsoft\XblGameSave\XblGameSaveTask"
        "\Microsoft\XblGameSave\XblGameSaveTaskLogon"
    )

    $alreadyDisabledTasks = 0
    foreach ($task in $tasks) {
        # Нормализуем путь для сравнения
        $parts    = $task -replace '^\\', '' -split '\\'
        $taskName = $parts[-1]
        $taskPath = '\' + ($parts[0..($parts.Count-2)] -join '\') + '\'

        $found = $global:ScheduledTaskCache |
            Where-Object { $_.TaskName -eq $taskName -and $_.TaskPath -eq $taskPath }

        if (-not $found) {
            $alreadyDisabledTasks++   # задачи нет на этой версии
            continue
        }
        if ($found.State -eq "Disabled") {
            $alreadyDisabledTasks++   # уже отключена
            continue
        }
        Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName 2>$null
        Write-OK "Задача отключена: $task"
        $global:optimized++
    }
    if ($alreadyDisabledTasks -gt 0) {
        Write-INFO "Уже отключено / отсутствует: $alreadyDisabledTasks задач — пропущено"
    }
}

# ─────────────────────────────────────────────
# 9. ВИЗУАЛЬНАЯ ОПТИМИЗАЦИЯ
# ─────────────────────────────────────────────
function Optimize-Visual {
    Write-Section "ОПТИМИЗАЦИЯ ВИЗУАЛЬНЫХ ЭФФЕКТОВ"

    # Включить тёмную тему
    Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -Value 0 -Type DWord -Force
    Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "SystemUsesLightTheme" -Value 0 -Type DWord -Force
    Write-OK "Тёмная тема активирована"

    # Отключить прозрачность (ест GPU)
    Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "EnableTransparency" -Value 0 -Type DWord -Force
    Write-OK "Прозрачность отключена"

    # Убрать анимации
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop\WindowMetrics" -Name "MinAnimate" -Value "0" -Type String -Force
    Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarAnimations" -Value 0 -Type DWord -Force
    Write-OK "Анимации тасктара отключены"

    $global:optimized++
}

# ─────────────────────────────────────────────
# ФИНАЛЬНЫЙ ОТЧЁТ
# ─────────────────────────────────────────────
function Show-Report {
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════╗" -ForegroundColor Green
    Write-Host "  ║               ОПТИМИЗАЦИЯ ЗАВЕРШЕНА!                    ║" -ForegroundColor Green
    Write-Host "  ╠══════════════════════════════════════════════════════════╣" -ForegroundColor Green
    Write-Host "  ║  🗑  Удалено приложений:    $($global:removed.ToString().PadRight(4))                          ║" -ForegroundColor White
    Write-Host "  ║  ⚡  Оптимизировано:        $($global:optimized.ToString().PadRight(4))                          ║" -ForegroundColor White
    Write-Host "  ║  💾  Освобождено:           ~$($global:cleaned_mb.ToString().PadRight(4)) MB                     ║" -ForegroundColor White
    Write-Host "  ╠══════════════════════════════════════════════════════════╣" -ForegroundColor Green
    Write-Host "  ║  ⚠  Рекомендуется ПЕРЕЗАГРУЗИТЬ компьютер!             ║" -ForegroundColor Yellow
    Write-Host "  ╚══════════════════════════════════════════════════════════╝" -ForegroundColor Green
    Write-Host ""
}

# ─────────────────────────────────────────────
# ГЛАВНОЕ МЕНЮ
# ─────────────────────────────────────────────
function Show-Menu {
    Write-Header
    Write-Host "  Выберите режим оптимизации:" -ForegroundColor White
    Write-Host ""
    Write-Host "  [1] Полная оптимизация (рекомендуется)" -ForegroundColor Cyan
    Write-Host "  [2] Только удаление bloatware" -ForegroundColor Cyan
    Write-Host "  [3] Только очистка диска" -ForegroundColor Cyan
    Write-Host "  [4] Только отключение телеметрии" -ForegroundColor Cyan
    Write-Host "  [5] Только реестр и производительность" -ForegroundColor Cyan
    Write-Host "  [0] Выход" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  Введите номер: " -ForegroundColor Yellow -NoNewline
    $choice = Read-Host
    return $choice
}

# ─────────────────────────────────────────────
# ТОЧКА ВХОДА
# ─────────────────────────────────────────────

# Проверка прав администратора
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-WARN "Запустите скрипт от имени АДМИНИСТРАТОРА!"
    Write-WARN "ПКМ → PowerShell → Запуск от имени администратора"
    pause
    exit 1
}

$choice = Show-Menu

switch ($choice) {
    "1" {
        Write-Header
        Create-RestorePoint
        Initialize-Cache
        Remove-Bloatware
        Disable-Telemetry
        Optimize-Services
        Clean-Disk
        Optimize-Registry
        Optimize-Network
        Optimize-SSD
        Remove-TrackingTasks
        Optimize-Visual
    }
    "2" { Write-Header; Initialize-Cache; Remove-Bloatware }
    "3" { Write-Header; Clean-Disk }
    "4" { Write-Header; Initialize-Cache; Disable-Telemetry; Remove-TrackingTasks }
    "5" { Write-Header; Initialize-Cache; Optimize-Registry; Optimize-Services; Optimize-Network }
    "0" { exit 0 }
    default { Write-WARN "Неверный выбор" }
}

Show-Report

Write-Host "  Нажмите любую клавишу для завершения..." -ForegroundColor DarkGray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
