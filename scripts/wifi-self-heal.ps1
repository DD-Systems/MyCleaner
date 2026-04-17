$ErrorActionPreference = "Stop"

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$reportDir = Join-Path $env:ProgramData "DDSystems\Reports"
$null = New-Item -ItemType Directory -Path $reportDir -Force -ErrorAction SilentlyContinue
$logPath = Join-Path $reportDir ("wifi_self_heal_{0}.log" -f $stamp)

function Write-DDLog {
    param(
        [string]$Level,
        [string]$Message
    )

    $line = "[{0}] [{1}] {2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Level.ToUpper(), $Message
    $line | Tee-Object -FilePath $logPath -Append
}

function Test-ServiceState {
    param([string[]]$Names)

    foreach ($name in $Names) {
        try {
            $svc = Get-Service -Name $name -ErrorAction Stop
            Write-DDLog "INFO" ("Usluga {0}: {1}" -f $svc.Name, $svc.Status)
            if ($svc.Status -ne "Running") {
                Start-Service -Name $svc.Name -ErrorAction Stop
                Write-DDLog "SUCCESS" ("Uruchomiono usluge {0}" -f $svc.Name)
            }
        }
        catch {
            Write-DDLog "ERROR" ("Blad uslugi {0}: {1}" -f $name, $_.Exception.Message)
        }
    }
}

Write-DDLog "INFO" "=== START ANALIZY WIFI / SELF-HEAL ==="

$wifiAdapter = Get-NetAdapter -Physical |
    Where-Object {
        $_.InterfaceDescription -match "Wireless|Wi-Fi|802\.11|WLAN" -or
        $_.Name -match "Wi-Fi|WLAN|Wireless"
    } |
    Sort-Object Status -Descending |
    Select-Object -First 1

if (-not $wifiAdapter) {
    Write-DDLog "ERROR" "Nie wykryto fizycznego adaptera Wi-Fi."
    throw "Brak adaptera Wi-Fi."
}

Write-DDLog "INFO" ("Adapter Wi-Fi: {0} | Status: {1} | MAC: {2}" -f $wifiAdapter.Name, $wifiAdapter.Status, $wifiAdapter.MacAddress)

Test-ServiceState -Names @("WlanSvc","Dhcp","NlaSvc","Dnscache")

try {
    $ipCfg = Get-NetIPConfiguration -InterfaceAlias $wifiAdapter.Name -ErrorAction Stop
    $ipv4 = ($ipCfg.IPv4Address.IPAddress -join ", ")
    $gw = ($ipCfg.IPv4DefaultGateway.NextHop -join ", ")
    $dns = ($ipCfg.DNSServer.ServerAddresses -join ", ")
    Write-DDLog "INFO" ("IPv4: {0}" -f $(if ($ipv4) { $ipv4 } else { "BRAK" }))
    Write-DDLog "INFO" ("Brama: {0}" -f $(if ($gw) { $gw } else { "BRAK" }))
    Write-DDLog "INFO" ("DNS: {0}" -f $(if ($dns) { $dns } else { "BRAK" }))
}
catch {
    Write-DDLog "WARN" ("Nie pobrano konfiguracji IP: {0}" -f $_.Exception.Message)
}

try {
    powercfg /setacvalueindex scheme_current SUB_PCIEXPRESS ASPM 0 | Out-Null 2>$null
    Write-DDLog "SUCCESS" "Wylaczono PCI Express Link State Power Management dla zasilania AC."
}
catch {
    Write-DDLog "WARN" ("Nie ustawiono ASPM: {0}" -f $_.Exception.Message)
}

try {
    powercfg /setactive scheme_current | Out-Null
    Write-DDLog "SUCCESS" "Przeladowano aktywny plan zasilania."
}
catch {
    Write-DDLog "WARN" ("Nie przeladowano planu zasilania: {0}" -f $_.Exception.Message)
}

try {
    $pnp = Get-CimInstance Win32_NetworkAdapter |
        Where-Object {
            $_.NetConnectionID -eq $wifiAdapter.Name -or
            $_.Name -like ("*{0}*" -f $wifiAdapter.InterfaceDescription)
        } |
        Select-Object -First 1

    if ($pnp -and $pnp.PNPDeviceID) {
        $powerReg = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($pnp.PNPDeviceID)\Device Parameters"
        if (Test-Path $powerReg) {
            New-ItemProperty -Path $powerReg -Name "PnPCapabilities" -PropertyType DWord -Value 24 -Force | Out-Null
            Write-DDLog "SUCCESS" "Ustawiono PnPCapabilities=24 w celu ograniczenia usypiania adaptera."
        }
        else {
            Write-DDLog "WARN" "Nie znaleziono klucza Device Parameters dla adaptera."
        }
    }
    else {
        Write-DDLog "WARN" "Nie zmapowano PNPDeviceID adaptera Wi-Fi."
    }
}
catch {
    Write-DDLog "WARN" ("Nie zmodyfikowano ustawien PnP adaptera: {0}" -f $_.Exception.Message)
}

$cmds = @(
    "netsh winsock reset",
    "netsh int ip reset",
    "netsh int ipv6 reset",
    "ipconfig /flushdns",
    "ipconfig /registerdns",
    "ipconfig /release",
    "ipconfig /renew"
)

foreach ($cmd in $cmds) {
    try {
        Write-DDLog "INFO" ("EXEC: {0}" -f $cmd)
        $out = cmd.exe /c $cmd 2>&1
        foreach ($line in $out) {
            if ($line) { Write-DDLog "INFO" $line.ToString() }
        }
    }
    catch {
        Write-DDLog "ERROR" ("Blad komendy [{0}]: {1}" -f $cmd, $_.Exception.Message)
    }
}

foreach ($svc in @("WlanSvc","Dhcp","Dnscache","NlaSvc")) {
    try {
        Restart-Service -Name $svc -Force -ErrorAction Stop
        Write-DDLog "SUCCESS" ("Zrestartowano usluge {0}" -f $svc)
    }
    catch {
        Write-DDLog "WARN" ("Nie zrestartowano uslugi {0}: {1}" -f $svc, $_.Exception.Message)
    }
}

try {
    $events = Get-WinEvent -LogName "Microsoft-Windows-WLAN-AutoConfig/Operational" -MaxEvents 50 -ErrorAction Stop |
        Where-Object { $_.TimeCreated -ge (Get-Date).AddHours(-2) } |
        Select-Object TimeCreated, Id, LevelDisplayName, Message

    if ($events) {
        Write-DDLog "INFO" "=== OSTATNIE ZDARZENIA WLAN-AUTOCONFIG ==="
        foreach ($evt in $events | Select-Object -First 10) {
            $msg = ($evt.Message -replace "\r|\n", " ") -replace "\s+", " "
            Write-DDLog "INFO" ("{0} | ID={1} | {2} | {3}" -f $evt.TimeCreated, $evt.Id, $evt.LevelDisplayName, $msg)
        }
    }
    else {
        Write-DDLog "INFO" "Brak istotnych zdarzen WLAN-AutoConfig z ostatnich 2 godzin."
    }
}
catch {
    Write-DDLog "WARN" ("Nie odczytano logu WLAN-AutoConfig: {0}" -f $_.Exception.Message)
}

try {
    $final = Get-NetIPConfiguration -InterfaceAlias $wifiAdapter.Name -ErrorAction Stop
    $finalGw = ($final.IPv4DefaultGateway.NextHop -join ", ")
    $finalIp = ($final.IPv4Address.IPAddress -join ", ")
    Write-DDLog "SUCCESS" ("Stan koncowy IPv4: {0}" -f $(if ($finalIp) { $finalIp } else { "BRAK" }))
    Write-DDLog "SUCCESS" ("Stan koncowy bramy: {0}" -f $(if ($finalGw) { $finalGw } else { "BRAK" }))
}
catch {
    Write-DDLog "WARN" ("Brak finalnej konfiguracji IP po procedurze: {0}" -f $_.Exception.Message)
}

Write-DDLog "INFO" "=== KONIEC ANALIZY / SELF-HEAL ==="
Write-Host ""
Write-Host ("Log zapisany w: {0}" -f $logPath)
Write-Host "Zalecany restart systemu po rekonstrukcji Winsock/TCP/IP."
