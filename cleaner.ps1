$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

function P([string]$Text) {
    $map = @{
        "%a%"=[string][char]261; "%c%"=[string][char]263; "%e%"=[string][char]281; "%l%"=[string][char]322
        "%n%"=[string][char]324; "%o%"=[string][char]243; "%s%"=[string][char]347; "%z%"=[string][char]378
        "%x%"=[string][char]380
    }
    foreach ($k in $map.Keys) { $Text = $Text.Replace($k, $map[$k]) }
    $Text
}

function Format-Bytes([long]$Bytes) {
    if ($Bytes -lt 1KB) { return "$Bytes B" }
    if ($Bytes -lt 1MB) { return ("{0:N2} KB" -f ($Bytes / 1KB)) }
    if ($Bytes -lt 1GB) { return ("{0:N2} MB" -f ($Bytes / 1MB)) }
    "{0:N2} GB" -f ($Bytes / 1GB)
}

function Format-BoolStatus([bool]$Value, [string]$TrueText = "OK", [string]$FalseText = "BLAD") {
    if ($Value) { return $TrueText }
    $FalseText
}

function Test-IsAdministrator {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = [Security.Principal.WindowsPrincipal]::new($id)
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-SelectedTargetOs {
    if ($script:controls.targetOs -and $script:controls.targetOs.SelectedItem) {
        return $script:controls.targetOs.SelectedItem.ToString()
    }
    "Windows 10"
}

function Get-MessageLevel([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return "info" }
    if ($Text -match '(?i)\b(b%l%%a%d|blad|failed|error|nie uda|odmowa dost|unknown error|unable to|nie znaleziono|nie mozna|nieudane)\b') { return "error" }
    if ($Text -match '(?i)\b(ostrze|warning|uwaga)\b') { return "warn" }
    if ($Text -match '(?i)\b(udana|pomy%sl%nie|zapisano|utworzony|uruchomiono|zako%n%czona|od%s%wie%z%ono|gotowe|ok)\b') { return "success" }
    "info"
}

function Test-LogLineImportant([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    if ($Text -match '^\[[0-9]{2}:[0-9]{2}:[0-9]{2}\]\s*$') { return $false }
    if ($Text -match '^\s*>\s+') { return $false }
    if ($Text -match '^\s*[-\\|/]+\s*$') { return $false }
    if ($Text -match '^\s*\d+%') { return $false }
    if ($Text -match '^\s*[^\w\s]{8,}\s*$') { return $false }
    if ($Text -match '(?i)^\s*(windows ip configuration|resetting|profile information|connectivity settings|security settings|cost settings|group policy profiles|user profiles|profiles on interface|there is \d+ interface|adaptery: fallback)') { return $false }
    if ($Text -match '(?i)\b(start|trwa|profil systemu|tryb pracy|zapisano|od%s%wie%z%ono|nie znaleziono|nie uda|b%l%%a%d|blad|ostrze|operacja|naprawa|reset|punkt przywracania|raport|lista|po%l%a%c%zenie|uruchomiono|gotowe|wymaga administratora|internet|dns|gateway|ssid|wifi|windows update|znaleziono|wyszukiwanie)\b') { return $true }
    if ($Text -match '(?i)\b(successfully|failed|error|denied|unable|timed out|requires|restart the computer|default gateway|media disconnected)\b') { return $true }
    $false
}

function Get-CondensedLogLines([string]$Text, [int]$MaxLines = 20) {
    $result = New-Object System.Collections.Generic.List[string]
    if ([string]::IsNullOrWhiteSpace($Text)) { return $result }

    foreach ($line in ($Text -split "`r?`n")) {
        if (Test-LogLineImportant -Text $line) {
            [void]$result.Add($line)
        }
    }

    if ($result.Count -le $MaxLines) { return $result }

    $start = [Math]::Max(0, $result.Count - $MaxLines)
    $trimmed = New-Object System.Collections.Generic.List[string]
    for ($i = $start; $i -lt $result.Count; $i++) { [void]$trimmed.Add($result[$i]) }
    $trimmed
}

function Convert-LinesToHtml([string[]]$Lines, [string]$Title) {
    $safeTitle = [System.Net.WebUtility]::HtmlEncode($Title)
    $html = New-Object System.Text.StringBuilder
    [void]$html.AppendLine('<!DOCTYPE html>')
    [void]$html.AppendLine('<html><head><meta charset="utf-8"><title>' + $safeTitle + '</title>')
    [void]$html.AppendLine('<style>')
    [void]$html.AppendLine('body{background:#071107;color:#d9ffe4;font-family:Consolas,monospace;padding:18px}')
    [void]$html.AppendLine('.line{padding:6px 10px;margin:4px 0;border-left:4px solid #245c24;background:#0d1b0d}')
    [void]$html.AppendLine('.success{color:#7dff9f;border-left-color:#29b34a;background:#0d220f}')
    [void]$html.AppendLine('.error{color:#ff8d8d;border-left-color:#cf3d3d;background:#240d0d}')
    [void]$html.AppendLine('.warn{color:#ffd479;border-left-color:#d6a100;background:#241d0d}')
    [void]$html.AppendLine('.info{color:#d9ffe4;border-left-color:#2c6d2c}')
    [void]$html.AppendLine('.title{font-size:20px;font-weight:bold;color:#6dff8f;margin-bottom:14px}')
    [void]$html.AppendLine('</style></head><body>')
    [void]$html.AppendLine('<div class="title">' + $safeTitle + '</div>')
    foreach ($line in $Lines) {
        $level = Get-MessageLevel -Text $line
        $safeLine = [System.Net.WebUtility]::HtmlEncode($line)
        [void]$html.AppendLine('<div class="line ' + $level + '">' + $safeLine + '</div>')
    }
    [void]$html.AppendLine('</body></html>')
    $html.ToString()
}

function Test-CommandOutputForFailures([string[]]$Output) {
    $patterns = @(
        "(?i)\bfailed\b",
        "(?i)\ban unexpected error occurred\b",
        "(?i)\bunable to\b",
        "(?i)\baccess is denied\b",
        "(?i)odmowa dost",
        "(?i)unknown error",
        "(?i)nie uda",
        "(?i)nie mozna"
    )

    foreach ($line in $Output) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        foreach ($pattern in $patterns) {
            if ($line -match $pattern) { return $true }
        }
    }

    $false
}

function Set-ProgressIndeterminate([string]$StatusText = $null) {
    if (-not $script:controls.progress) { return }
    if ($script:controls.progress.Style -ne "Marquee") {
        $script:controls.progress.Style = "Marquee"
    }
    if ($StatusText) { $script:controls.status.Text = $StatusText }
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-ProgressValue([int]$Percent, [string]$StatusText = $null) {
    if (-not $script:controls.progress) { return }
    $safePercent = [Math]::Max(0, [Math]::Min(100, $Percent))
    if ($script:controls.progress.Style -ne "Continuous") {
        $script:controls.progress.Style = "Continuous"
    }
    if ($script:controls.progress.Value -ne $safePercent) {
        $script:controls.progress.Value = $safePercent
    }
    if ($StatusText) { $script:controls.status.Text = $StatusText }
    [System.Windows.Forms.Application]::DoEvents()
}

function Reset-ProgressState() {
    if (-not $script:controls.progress) { return }
    $script:controls.progress.Style = "Continuous"
    $script:controls.progress.Value = 0
    [System.Windows.Forms.Application]::DoEvents()
}

function Remove-AnsiEscapeCodes([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    [System.Text.RegularExpressions.Regex]::Replace($Text, "\x1B\[[0-9;?]*[ -/]*[@-~]", "")
}

function Update-WingetProgressFromLine([string]$Line) {
    $cleanLine = Remove-AnsiEscapeCodes $Line
    if ([string]::IsNullOrWhiteSpace($cleanLine)) { return $false }

    $trimmed = $cleanLine.Trim()
    $isMeterLine = $trimmed -match '\b(?:B|KB|MB|GB)\s*/\s*\d'
    $percentMatch = [System.Text.RegularExpressions.Regex]::Match($trimmed, '(?<!\d)(100|[1-9]?\d)%')
    if ($percentMatch.Success) {
        $percent = [int]$percentMatch.Groups[1].Value
        Set-ProgressValue -Percent $percent -StatusText ((P "Trwa aktualizacja przez winget... {0}%") -f $percent)
        return $isMeterLine
    }

    if ($trimmed -match '^(Found|Downloading|Installing|Successfully installed|Verifying|Starting package)') {
        Set-ProgressIndeterminate -StatusText ("winget: " + $trimmed)
    }

    return $false
}

function New-SystemRepairProgressHandler([string]$Command, [int]$StepIndex, [int]$StepCount) {
    $phaseName = if ($Command -match '^\s*sfc\b') {
        "SFC"
    }
    elseif ($Command -match 'RestoreHealth') {
        "DISM RestoreHealth"
    }
    elseif ($Command -match 'ScanHealth') {
        "DISM ScanHealth"
    }
    elseif ($Command -match 'CheckHealth') {
        "DISM CheckHealth"
    }
    else {
        "Naprawa systemu"
    }

    $basePercent = [int][Math]::Floor((100 * $StepIndex) / $StepCount)
    $phaseSpan = [Math]::Max(1, [int][Math]::Ceiling(100 / $StepCount))

    return {
        param($Line)

        $cleanLine = Remove-AnsiEscapeCodes $Line
        if ([string]::IsNullOrWhiteSpace($cleanLine)) { return $false }

        $trimmed = $cleanLine.Trim()
        $percentMatch = [System.Text.RegularExpressions.Regex]::Match($trimmed, '(?<!\d)(100|[1-9]?\d(?:[.,]\d+)?)%')
        if ($percentMatch.Success) {
            $phasePercentRaw = $percentMatch.Groups[1].Value.Replace(',', '.')
            $phasePercent = [int][Math]::Round([double]::Parse($phasePercentRaw, [System.Globalization.CultureInfo]::InvariantCulture))
            $overallPercent = $basePercent + [int][Math]::Floor(($phasePercent * $phaseSpan) / 100)
            Set-ProgressValue -Percent $overallPercent -StatusText ("{0}: {1}%" -f $phaseName, $phasePercent)
            return $true
        }

        if ($trimmed -match 'begin|starting|initializ|scan|restore|verify|verification|analyz|image version|deployment image servicing') {
            Set-ProgressIndeterminate -StatusText ($phaseName + ": " + $trimmed)
        }

        return $false
    }.GetNewClosure()
}

function Invoke-ConsoleCommand([string]$Command, [scriptblock]$Log, [bool]$LogCommand = $true, [scriptblock]$ProgressHandler = $null) {
    if ($Log -and $LogCommand) {
        & $Log ""
        & $Log ("> " + $Command)
    }

    $output = @()
    $isWingetCommand = $Command -match '^\s*winget(?:\.exe)?\b'
    if (-not $ProgressHandler -and $isWingetCommand) {
        $ProgressHandler = { param($line) Update-WingetProgressFromLine -Line $line }
    }
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = "cmd.exe"
        $psi.Arguments = "/d /c $Command"
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8

        $process = New-Object System.Diagnostics.Process
        $process.StartInfo = $psi

        $queue = [System.Collections.Concurrent.ConcurrentQueue[psobject]]::new()

        $readerFactory = {
            param($reader, [bool]$IsError, $TargetQueue)
            [System.Threading.Tasks.Task]::Run([Action]{
                $builder = New-Object System.Text.StringBuilder
                $buffer = New-Object char[] 1
                while (($count = $reader.Read($buffer, 0, 1)) -gt 0) {
                    $char = $buffer[0]
                    if ($char -eq "`r" -or $char -eq "`n") {
                        if ($builder.Length -gt 0) {
                            $TargetQueue.Enqueue([pscustomobject]@{
                                Text = $builder.ToString()
                                IsError = $IsError
                            })
                            [void]$builder.Clear()
                        }
                    }
                    else {
                        [void]$builder.Append($char)
                    }
                }

                if ($builder.Length -gt 0) {
                    $TargetQueue.Enqueue([pscustomobject]@{
                        Text = $builder.ToString()
                        IsError = $IsError
                    })
                }
            })
        }

        [void]$process.Start()
        $script:currentConsoleProcess = $process
        $script:cancelRequested = $false
        Set-CancelAvailability -Enabled $true
        $stdoutTask = & $readerFactory $process.StandardOutput $false $queue
        $stderrTask = & $readerFactory $process.StandardError $true $queue

        while (-not $process.HasExited -or -not $stdoutTask.IsCompleted -or -not $stderrTask.IsCompleted -or -not $queue.IsEmpty) {
            if ($script:cancelRequested) {
                Stop-ActiveConsoleProcess -Log $Log | Out-Null
            }

            $entry = $null
            while ($queue.TryDequeue([ref]$entry)) {
                $line = $entry.Text
                if ([string]::IsNullOrWhiteSpace($line)) { continue }
                $output += $line

                $skipLog = $false
                if ($ProgressHandler) {
                    $skipLog = [bool](& $ProgressHandler $line)
                }

                if ($Log -and -not $skipLog) {
                    & $Log $line
                }
            }

            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 80
        }

        $process.WaitForExit()
        $exitCode = $process.ExitCode
    }
    catch {
        $message = $_.Exception.Message
        if ($Log) { & $Log ((P "B%l%%a%d uruchamiania polecenia: {0}") -f $message) }
        return [pscustomobject]@{
            Success = $false
            Output = @($message)
            Command = $Command
            ExitCode = -1
        }
    }
    finally {
        Set-CancelAvailability -Enabled $false
        $script:currentConsoleProcess = $null
    }

    $wasCancelled = $script:cancelRequested
    if ($wasCancelled) {
        if ($Log) { & $Log (P "Operacja zostala przerwana przez uzytkownika.") }
        return [pscustomobject]@{
            Success = $false
            Cancelled = $true
            Output = $output
            Command = $Command
            ExitCode = $exitCode
        }
    }

    if ($isWingetCommand) {
        if ($exitCode -eq 0) {
            Set-ProgressValue -Percent 100 -StatusText (P "Aktualizacja przez winget zakonczona.")
        }
        else {
            Set-ProgressIndeterminate -StatusText (P "Winget zakonczyl prace z ostrzezeniem.")
        }
    }

    $hasFailureText = Test-CommandOutputForFailures -Output $output
    $success = ($exitCode -eq 0 -and -not $hasFailureText)
    if ($Log -and -not $success -and $exitCode -ne 0) {
        & $Log ((P "Kod wyj%sc%ia: {0}") -f $exitCode)
    }

    [pscustomobject]@{
        Success = $success
        Output = $output
        Command = $Command
        ExitCode = $exitCode
    }
}

function Invoke-CompatCommand([string[]]$Commands, [scriptblock]$Log) {
    foreach ($cmd in $Commands) {
        $result = Invoke-ConsoleCommand -Command $cmd -Log $null -LogCommand $false
        if ($result.Success) { return $result }
        if ($Log) { & $Log ((P "Nieudane polecenie: {0}") -f $cmd) }
    }
    [pscustomobject]@{ Success = $false; Output = @(); Command = $null }
}

function Get-FolderSize([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0L }
    try { ((Get-ChildItem -LiteralPath $Path -Force -Recurse -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) } catch { 0L }
}

function Clear-FolderContentsSafe([string]$Label, [string]$Path, [scriptblock]$Log) {
    $beforeSize = Get-FolderSize -Path $Path
    if ($Log) { & $Log ((P "{0}: {1}") -f $Label, (Format-Bytes $beforeSize)) }

    if (Test-Path -LiteralPath $Path) {
        try {
            Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | Remove-Item -Force -Recurse -ErrorAction SilentlyContinue
        }
        catch {
            if ($Log) { & $Log ((P "Ostrze%z%enie przy czyszczeniu {0}: {1}") -f $Label, $_.Exception.Message) }
        }
    }

    $afterSize = Get-FolderSize -Path $Path
    $freed = [Math]::Max(0L, ($beforeSize - $afterSize))
    if ($Log) { & $Log ((P "Zwolniono z {0}: {1}") -f $Label, (Format-Bytes $freed)) }
    $freed
}

function Remove-OldFiles([string]$Label, [string]$Path, [int]$OlderThanDays, [scriptblock]$Log) {
    if (-not (Test-Path -LiteralPath $Path)) {
        if ($Log) { & $Log ((P "{0}: folder nie istnieje.") -f $Label) }
        return 0L
    }

    $threshold = (Get-Date).AddDays(-$OlderThanDays)
    $freed = 0L
    $removedCount = 0

    try {
        $files = Get-ChildItem -LiteralPath $Path -File -Force -ErrorAction SilentlyContinue | Where-Object {
            $_.LastWriteTime -lt $threshold
        }

        foreach ($file in $files) {
            $freed += [int64]$file.Length
            try {
                Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
                $removedCount++
            }
            catch {
                if ($Log) { & $Log ((P "Ostrze%z%enie przy usuwaniu pliku {0}: {1}") -f $file.Name, $_.Exception.Message) }
            }
        }

        $directories = Get-ChildItem -LiteralPath $Path -Directory -Force -ErrorAction SilentlyContinue | Sort-Object FullName -Descending
        foreach ($directory in $directories) {
            try {
                if (-not (Get-ChildItem -LiteralPath $directory.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                    Remove-Item -LiteralPath $directory.FullName -Force -Recurse -ErrorAction SilentlyContinue
                }
            }
            catch {}
        }
    }
    catch {
        if ($Log) { & $Log ((P "Ostrze%z%enie przy czyszczeniu {0}: {1}") -f $Label, $_.Exception.Message) }
    }

    if ($Log) {
        & $Log ((P "{0}: usuni%l%e%to plik%o%w starszych ni%z% {1} dni: {2}") -f $Label, $OlderThanDays, $removedCount)
        & $Log ((P "Zwolniono z {0}: {1}") -f $Label, (Format-Bytes $freed))
    }

    $freed
}

function Get-DownloadsPath() {
    try {
        $shell = New-Object -ComObject Shell.Application
        $downloads = $shell.NameSpace("shell:Downloads")
        if ($downloads -and $downloads.Self -and -not [string]::IsNullOrWhiteSpace($downloads.Self.Path)) {
            return $downloads.Self.Path
        }
    }
    catch {}

    $fallback = Join-Path $env:USERPROFILE "Downloads"
    if (Test-Path -LiteralPath $fallback) { return $fallback }

    $localizedFallback = Join-Path $env:USERPROFILE "Pobrane"
    if (Test-Path -LiteralPath $localizedFallback) { return $localizedFallback }

    $null
}

function Find-FileSystemItems([string]$RootPath, [string]$Pattern, [string]$Mode = "Both", [bool]$Recurse = $true, [int]$MaxResults = 200) {
    if ([string]::IsNullOrWhiteSpace($RootPath)) { throw "Nie podano sciezki startowej." }
    if (-not (Test-Path -LiteralPath $RootPath)) { throw ("Nie znaleziono sciezki: {0}" -f $RootPath) }

    $wildcardPattern = if ([string]::IsNullOrWhiteSpace($Pattern)) { "*" } else { $Pattern.Trim() }
    $useWildcard = $wildcardPattern.IndexOfAny(@('*', '?')) -ge 0
    $items = Get-ChildItem -LiteralPath $RootPath -Force -ErrorAction SilentlyContinue -Recurse:$Recurse
    $results = New-Object System.Collections.Generic.List[object]
    $truncated = $false

    foreach ($item in $items) {
        $matchesMode = switch ($Mode) {
            "Files" { -not $item.PSIsContainer }
            "Directories" { $item.PSIsContainer }
            default { $true }
        }
        if (-not $matchesMode) { continue }

        $matchesPattern = if ($useWildcard) {
            $item.Name -like $wildcardPattern
        }
        else {
            $item.Name -like ("*" + $wildcardPattern + "*")
        }

        if (-not $matchesPattern) { continue }

        $results.Add([pscustomobject]@{
            Name = $item.Name
            FullName = $item.FullName
            Type = if ($item.PSIsContainer) { "Folder" } else { "Plik" }
            LastWriteTime = $item.LastWriteTime
            Length = if ($item.PSIsContainer) { $null } else { [int64]$item.Length }
        })

        if ($results.Count -ge $MaxResults) {
            $truncated = $true
            break
        }
    }

    [pscustomobject]@{
        RootPath = $RootPath
        Pattern = $wildcardPattern
        Mode = $Mode
        Recurse = $Recurse
        Results = $results.ToArray()
        Truncated = $truncated
    }
}

function New-ReportPath([string]$Prefix) {
    $dir = Join-Path $PSScriptRoot "reports"
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    Join-Path $dir ("{0}_{1}.html" -f $Prefix, (Get-Date -Format "yyyyMMdd_HHmmss"))
}

function Save-Report([string]$Prefix, [string[]]$Lines, [scriptblock]$Log) {
    $path = New-ReportPath -Prefix $Prefix
    $reportLines = New-Object System.Collections.Generic.List[string]
    $reportLines.Add(("Raport zapisany: {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
    $reportLines.Add("Tryb pracy: LIVE / ZMIANY WLACZONE")
    foreach ($line in $Lines) {
        if (-not [string]::IsNullOrWhiteSpace($line)) { $reportLines.Add($line) }
    }
    $html = Convert-LinesToHtml -Lines $reportLines.ToArray() -Title "DD&Systems"
    $html | Set-Content -LiteralPath $path -Encoding UTF8
    if ($Log) { & $Log ((P "Zapisano raport: {0}") -f $path) }
    $path
}

function Invoke-CmdSequence([string]$Title, [string[]]$Commands, [scriptblock]$Log, [bool]$RequiresAdmin, [string]$SuccessMessage) {
    if ($RequiresAdmin -and -not (Test-IsAdministrator)) {
        $m = P "Ta funkcja wymaga administratora."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }
    if ($Log) { & $Log $Title }
    $hadError = $false
    foreach ($cmd in $Commands) {
        $result = Invoke-ConsoleCommand -Command $cmd -Log $Log
        if ($result.Cancelled) {
            $m = P "Operacja zostala anulowana przez uzytkownika."
            if ($Log) { & $Log ""; & $Log $m }
            return [pscustomobject]@{ Success = $false; Cancelled = $true; Message = $m }
        }
        if (-not $result.Success) { $hadError = $true }
    }

    $finalMessage = if ($hadError) {
        P "Operacja zako%n%czona z ostrze%z%eniami."
    }
    elseif ($SuccessMessage) {
        $SuccessMessage
    }
    else {
        P "Operacja zako%n%czona pomy%s%lnie."
    }
    if ($Log) { & $Log ""; & $Log $finalMessage }
    [pscustomobject]@{ Success = -not $hadError; Message = $finalMessage }
}

function Invoke-SystemCleanup([scriptblock]$Log, [bool]$IncludeOldDownloads = $false) {
    $targets = @(
        @{ Label = P "Temp u%x%ytkownika"; Path = $env:TEMP },
        @{ Label = "Windows Temp"; Path = Join-Path $env:WINDIR "Temp" },
        @{ Label = P "Cache Windows Update"; Path = Join-Path $env:WINDIR "SoftwareDistribution\Download" },
        @{ Label = "Prefetch"; Path = Join-Path $env:WINDIR "Prefetch" },
        @{ Label = "Recent"; Path = Join-Path $env:APPDATA "Microsoft\Windows\Recent" },
        @{ Label = "WER"; Path = Join-Path $env:ProgramData "Microsoft\Windows\WER" },
        @{ Label = "DirectX Shader Cache"; Path = Join-Path $env:LOCALAPPDATA "D3DSCache" },
        @{ Label = "Windows Delivery Optimization"; Path = Join-Path $env:ProgramData "Microsoft\Windows\DeliveryOptimization\Cache" }
    )
    if ($Log) { & $Log (P "Start czyszczenia plik%o%w tymczasowych...") }
    $sum = 0L
    foreach ($t in $targets) {
        $sum += Clear-FolderContentsSafe -Label $t.Label -Path $t.Path -Log $Log
    }
    $explorer = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Explorer"
    $explorerBefore = Get-FolderSize -Path $explorer
    try {
        Get-ChildItem -LiteralPath $explorer -Filter "thumbcache*.db" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        Get-ChildItem -LiteralPath $explorer -Filter "iconcache*.db" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }
    catch {
        if ($Log) { & $Log ((P "Ostrze%z%enie przy czyszczeniu cache Explorera: {0}") -f $_.Exception.Message) }
    }
    $explorerAfter = Get-FolderSize -Path $explorer
    $explorerFreed = [Math]::Max(0L, ($explorerBefore - $explorerAfter))
    $sum += $explorerFreed
    if ($Log) { & $Log ((P "Zwolniono z cache Explorera: {0}") -f (Format-Bytes $explorerFreed)) }
    try {
        Clear-RecycleBin -Force -ErrorAction SilentlyContinue
        if ($Log) { & $Log (P "Kosz zosta%l% opr%o%z%niony.") }
    }
    catch {
        if ($Log) { & $Log ((P "Ostrze%z%enie przy opro%z%nianiu kosza: {0}") -f $_.Exception.Message) }
    }
    if ($IncludeOldDownloads) {
        $downloadsPath = Get-DownloadsPath
        if ($downloadsPath) {
            $sum += Remove-OldFiles -Label (P "Pobrane") -Path $downloadsPath -OlderThanDays 30 -Log $Log
        }
        elseif ($Log) {
            & $Log (P "Nie znaleziono folderu Pobrane/Downloads na tym profilu.")
        }
    }
    elseif ($Log) {
        & $Log (P "Pominieto folder Pobrane. Aby usuwac pliki starsze niz 30 dni, zaznacz przelacznik w zakladce Czyszczenie.")
    }
    $m = (P "Czyszczenie zako%n%czone. Zwolniono oko%l%o: {0}") -f (Format-Bytes $sum)
    if ($Log) { & $Log $m }
    [pscustomobject]@{ Success = $true; Message = $m }
}

function Invoke-FileSearch([string]$RootPath, [string]$Pattern, [string]$Mode, [bool]$Recurse, [scriptblock]$Log) {
    if ([string]::IsNullOrWhiteSpace($RootPath)) {
        $m = P "Podaj sciezke startowa do wyszukiwania."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    try {
        $normalizedPath = [System.IO.Path]::GetFullPath($RootPath.Trim())
    }
    catch {
        $m = ((P "Nieprawidlowa sciezka startowa: {0}") -f $_.Exception.Message)
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    if ($Log) {
        & $Log ((P "Start wyszukiwania: {0}") -f $normalizedPath)
        & $Log ((P "Wzorzec: {0}") -f $(if ([string]::IsNullOrWhiteSpace($Pattern)) { "*" } else { $Pattern }))
        & $Log ((P "Tryb: {0} | Rekurencja: {1}") -f $Mode, $(if ($Recurse) { "TAK" } else { "NIE" }))
    }

    try {
        $search = Find-FileSystemItems -RootPath $normalizedPath -Pattern $Pattern -Mode $Mode -Recurse $Recurse -MaxResults 200
    }
    catch {
        $m = ((P "Blad wyszukiwania: {0}") -f $_.Exception.Message)
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add(("Sciezka startowa: {0}" -f $search.RootPath))
    $lines.Add(("Wzorzec: {0}" -f $search.Pattern))
    $lines.Add(("Tryb: {0}" -f $search.Mode))
    $lines.Add(("Rekurencja: {0}" -f $(if ($search.Recurse) { "TAK" } else { "NIE" })))
    $lines.Add(("Liczba wynikow: {0}" -f $search.Results.Count))

    if ($search.Results.Count -eq 0) {
        $lines.Add("Brak wynikow.")
        if ($Log) { & $Log (P "Wyszukiwarka: brak wynikow.") }
    }
    else {
        foreach ($entry in $search.Results) {
            $details = if ($entry.Type -eq "Plik") {
                ("{0} | {1} | {2}" -f $entry.Type, $entry.FullName, (Format-Bytes $entry.Length))
            }
            else {
                ("{0} | {1}" -f $entry.Type, $entry.FullName)
            }
            $lines.Add($details)
        }

        $preview = $search.Results | Select-Object -First 12
        foreach ($entry in $preview) {
            if ($Log) { & $Log ((P "Znaleziono: {0} | {1}") -f $entry.Type, $entry.FullName) }
        }
    }

    if ($search.Truncated) {
        $lines.Add("Uwaga: raport obcieto do pierwszych 200 wynikow.")
        if ($Log) { & $Log (P "Wyszukiwarka: pokazano pierwsze 200 wynikow.") }
    }

    $safeRoot = ($normalizedPath -replace '[^A-Za-z0-9]+', '_').Trim('_').ToLower()
    if ([string]::IsNullOrWhiteSpace($safeRoot)) { $safeRoot = "sciezka" }
    $path = Save-Report -Prefix ("wyszukiwanie_" + $safeRoot) -Lines $lines -Log $Log
    $message = ((P "Operacja zakonczona pomyslnie. Wyszukiwarka znalazla wynikow: {0}") -f $search.Results.Count)

    [pscustomobject]@{
        Success = $true
        Message = $message
        ReportPath = $path
    }
}

function Invoke-WingetUpgradeAll([scriptblock]$Log) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        $m = P "Nie znaleziono polecenia winget."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    if ($Log) {
        & $Log (P "Info: winget upgrade --all aktualizuje zainstalowane programy z repozytori%o%w winget.")
        & $Log (P "Bezpiecze%n%stwo: zwykle jest to bezpieczne, ale cz%e%%s%c% aktualizacji mo%z%e zamkn%a%c% uruchomione aplikacje, zmieni%c% ich wersj%e% lub wymaga%c% restartu.")
    }
    Invoke-CmdSequence -Title (P "Start aktualizacji przez winget...") -Commands @("winget upgrade --all --include-unknown --accept-source-agreements --accept-package-agreements") -Log $Log -RequiresAdmin $false -SuccessMessage (P "Aktualizacja przez winget zako%n%czona.")
}

function Invoke-InstallSelectedApps([object[]]$Apps, [scriptblock]$Log) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        $m = P "Nie znaleziono polecenia winget."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    if (-not $Apps -or $Apps.Count -eq 0) {
        $m = P "Nie zaznaczono %x%adnych program%o%w do instalacji."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    if ($Log) { & $Log (P "Start automatycznej instalacji program%o%w...") }
    $hadError = $false

    foreach ($app in $Apps) {
        $cmd = "winget install --id `"$($app.Id)`" --exact --accept-source-agreements --accept-package-agreements"
        if ($Log) {
            & $Log ""
            & $Log ((P "Program: {0}") -f $app.Name)
        }

        $result = Invoke-ConsoleCommand -Command $cmd -Log $Log
        if (-not $result.Success) { $hadError = $true }
    }

    $m = if ($hadError) {
        P "Instalacja program%o%w zako%n%czona z ostrze%z%eniami."
    }
    else {
        P "Instalacja program%o%w zako%n%czona."
    }
    if ($Log) { & $Log ""; & $Log $m }
    [pscustomobject]@{ Success = -not $hadError; Message = $m }
}

function Invoke-NetworkRepair([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) {
        return [pscustomobject]@{ Success = $false; Message = (P "Naprawa sieci wymaga administratora.") }
    }

    $lastSsid = $null
    try {
        $wifiInfo = (& cmd.exe /c "netsh wlan show interfaces" 2>&1)
        foreach ($line in $wifiInfo) {
            $text = $line.ToString()
            if ($text -match "^\s*SSID\s*:\s*(.+)$" -and $text -notmatch "BSSID") {
                $candidate = $matches[1].Trim()
                if (-not [string]::IsNullOrWhiteSpace($candidate)) {
                    $lastSsid = $candidate
                    break
                }
            }
        }
    }
    catch {}

    if ($Log) {
        & $Log (P "Start naprawy sieci...")
        if ($lastSsid) { & $Log ((P "Zapami%l%e%tano ostatni profil Wi-Fi: {0}") -f $lastSsid) }
    }

    $commands = @(
        "netsh winsock reset",
        "netsh int ip reset",
        "netsh int ipv6 reset",
        "ipconfig /flushdns",
        "ipconfig /registerdns"
    )

    $hadError = $false
    foreach ($cmd in $commands) {
        $result = Invoke-ConsoleCommand -Command $cmd -Log $Log
        if (-not $result.Success) { $hadError = $true }
    }

    try {
        Restart-Service -Name "Dhcp" -Force -ErrorAction SilentlyContinue
        Restart-Service -Name "Dnscache" -Force -ErrorAction SilentlyContinue
        Restart-Service -Name "NlaSvc" -Force -ErrorAction SilentlyContinue
        Restart-Service -Name "WlanSvc" -Force -ErrorAction SilentlyContinue
    }
    catch {
        $hadError = $true
    }

    Start-Sleep -Seconds 3
    $renewResult = Invoke-ConsoleCommand -Command "ipconfig /renew" -Log $Log
    if (-not $renewResult.Success) { $hadError = $true }

    if ($lastSsid) {
        if ($Log) { & $Log ((P "Pr%o%b%a ponownego po%l%a%c%zenia z Wi-Fi: {0}") -f $lastSsid) }
        $connectResult = Invoke-ConsoleCommand -Command ("netsh wlan connect name=""{0}""" -f $lastSsid) -Log $Log -LogCommand $false
        if (-not $connectResult.Success) { $hadError = $true }
    }

    $restored = $false
    for ($i = 0; $i -lt 6; $i++) {
        Start-Sleep -Seconds 3
        try {
            $ipconfig = (& cmd.exe /c "ipconfig" 2>&1) -join "`n"
            if ($ipconfig -match "Default Gateway[ .:]+([0-9a-fA-F\.:]+)" -or $ipconfig -match "Brama domy.slna[ .:]+([0-9a-fA-F\.:]+)") {
                $restored = $true
                break
            }
        }
        catch {}
    }

    $m = if ($restored) {
        P "Naprawa sieci zako%n%czona. Po%l%a%c%zenie powinno wr%o%ci%c% do pracy."
    }
    elseif ($hadError) {
        P "Naprawa sieci zako%n%czona z ostrze%z%eniami. Sprawd%z% router lub po%l%a%c%z Wi-Fi ponownie."
    }
    else {
        P "Naprawa sieci zako%n%czona. Je%s%li Internet nie wr%o%ci%l%, u%z%yj ponownie po%l%a%c%zenia Wi-Fi lub uruchom komputer ponownie."
    }

    if ($Log) { & $Log ""; & $Log $m }
    [pscustomobject]@{ Success = $restored; Message = $m }
}

function Invoke-RestartNetworkServices([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) { return [pscustomobject]@{ Success = $false; Message = (P "Restart us%l%ug wymaga administratora.") } }
    $services = @("Dnscache","Dhcp","NlaSvc","WlanSvc")
    if ($Log) { & $Log (P "Restart us%l%ug sieciowych...") }
    $hadError = $false
    foreach ($s in $services) {
        if ($Log) { & $Log (" - " + $s) }
        try { Restart-Service -Name $s -Force -ErrorAction Stop } catch { $hadError = $true; if ($Log) { & $Log $_.Exception.Message } }
    }
    $m = if ($hadError) { P "Restart us%l%ug zako%n%czony z ostrze%z%eniami." } else { P "Restart us%l%ug zako%n%czony." }
    if ($Log) { & $Log $m }
    [pscustomobject]@{ Success = -not $hadError; Message = $m }
}

function Invoke-ResetProxy([scriptblock]$Log) {
    Invoke-CmdSequence -Title (P "Reset proxy...") -Commands @("netsh winhttp reset proxy") -Log $Log -RequiresAdmin $true -SuccessMessage (P "Reset proxy zako%n%czony.")
}

function Invoke-ResetFirewall([scriptblock]$Log) {
    Invoke-CmdSequence -Title (P "Reset zapory...") -Commands @("netsh advfirewall reset") -Log $Log -RequiresAdmin $true -SuccessMessage (P "Reset zapory zako%n%czony.")
}

function Invoke-SystemRepair([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) {
        $m = P "Naprawa systemu wymaga administratora."
        if ($Log) { & $Log $m }
        return [pscustomobject]@{ Success = $false; Message = $m }
    }

    $commands = @(
        "sfc /scannow",
        "DISM /Online /Cleanup-Image /ScanHealth",
        "DISM /Online /Cleanup-Image /CheckHealth",
        "DISM /Online /Cleanup-Image /RestoreHealth"
    )

    if ($Log) { & $Log (P "Start naprawy systemu: SFC + DISM...") }
    $hadError = $false

    for ($i = 0; $i -lt $commands.Count; $i++) {
        $cmd = $commands[$i]
        $handler = New-SystemRepairProgressHandler -Command $cmd -StepIndex $i -StepCount $commands.Count
        $result = Invoke-ConsoleCommand -Command $cmd -Log $Log -ProgressHandler $handler
        if ($result.Cancelled) {
            $m = P "Sekwencja SFC + DISM zostala anulowana przez uzytkownika."
            Set-ProgressIndeterminate -StatusText $m
            if ($Log) { & $Log ""; & $Log $m }
            return [pscustomobject]@{ Success = $false; Cancelled = $true; Message = $m }
        }
        if (-not $result.Success) { $hadError = $true }
    }

    if ($hadError) {
        Set-ProgressIndeterminate -StatusText (P "Sekwencja SFC + DISM zakonczona z ostrzezeniem.")
        $m = P "Sekwencja SFC + DISM zako%n%czona z ostrze%z%eniami."
    }
    else {
        Set-ProgressValue -Percent 100 -StatusText (P "Sekwencja SFC + DISM zakonczona.")
        $m = P "Sekwencja SFC + DISM zako%n%czona."
    }

    if ($Log) { & $Log ""; & $Log $m }
    [pscustomobject]@{ Success = -not $hadError; Message = $m }
}

function Invoke-WindowsUpdateRepair([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) { return [pscustomobject]@{ Success = $false; Message = (P "Naprawa Windows Update wymaga administratora.") } }
    $sd = Join-Path $env:WINDIR "SoftwareDistribution"
    $cr = Join-Path $env:WINDIR "System32\catroot2"
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    if ($Log) { & $Log (P "Naprawa Windows Update...") }
    $hadError = $false
    foreach ($s in @("wuauserv","bits","cryptsvc","msiserver")) {
        if ($Log) { & $Log ((P "Zatrzymywanie us%l%ugi: {0}") -f $s) }
        try { Stop-Service -Name $s -Force -ErrorAction Stop } catch { $hadError = $true; if ($Log) { & $Log $_.Exception.Message } }
    }
    try {
        if (Test-Path -LiteralPath $sd) {
            Rename-Item -LiteralPath $sd -NewName ((Split-Path $sd -Leaf) + ".bak.$stamp") -ErrorAction Stop
            if ($Log) { & $Log ((P "Zmieniono nazw%e% folderu: {0}") -f $sd) }
        }
    } catch { $hadError = $true; if ($Log) { & $Log $_.Exception.Message } }
    try {
        if (Test-Path -LiteralPath $cr) {
            Rename-Item -LiteralPath $cr -NewName ((Split-Path $cr -Leaf) + ".bak.$stamp") -ErrorAction Stop
            if ($Log) { & $Log ((P "Zmieniono nazw%e% folderu: {0}") -f $cr) }
        }
    } catch { $hadError = $true; if ($Log) { & $Log $_.Exception.Message } }
    foreach ($s in @("cryptsvc","bits","wuauserv","msiserver")) {
        if ($Log) { & $Log ((P "Uruchamianie us%l%ugi: {0}") -f $s) }
        try { Start-Service -Name $s -ErrorAction Stop } catch { $hadError = $true; if ($Log) { & $Log $_.Exception.Message } }
    }
    $m = if ($hadError) { P "Naprawa Windows Update zako%n%czona z ostrze%z%eniami." } else { P "Naprawa Windows Update zako%n%czona." }
    if ($Log) { & $Log $m }
    [pscustomobject]@{ Success = -not $hadError; Message = $m }
}

function Invoke-CreateRestorePoint([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) { return [pscustomobject]@{ Success = $false; Message = (P "Punkt przywracania wymaga administratora.") } }
    if ($Log) { & $Log (P "Tworzenie punktu przywracania systemu...") }
    try {
        Checkpoint-Computer -Description ("DD&Systems " + (Get-Date -Format "yyyy-MM-dd HH:mm")) -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        $message = P "Punkt przywracania utworzony."
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $true; Message = $message }
    }
    catch {
        $message = ((P "Nie uda%l%o si%e% utworzy%c% punktu przywracania: {0}") -f $_.Exception.Message)
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $false; Message = $message }
    }
}

function Invoke-PrintersRepair([scriptblock]$Log) {
    if (-not (Test-IsAdministrator)) { return [pscustomobject]@{ Success = $false; Message = (P "Naprawa drukarek wymaga administratora.") } }
    $spool = Join-Path $env:WINDIR "System32\spool\PRINTERS"
    if ($Log) { & $Log (P "Naprawa kolejki drukowania...") }
    try {
        Stop-Service Spooler -Force -ErrorAction Stop
        if (Test-Path -LiteralPath $spool) { Get-ChildItem -LiteralPath $spool -Force -ErrorAction SilentlyContinue | Remove-Item -Force -Recurse -ErrorAction SilentlyContinue }
        Start-Service Spooler -ErrorAction Stop
        $message = P "Naprawa kolejki drukowania zako%n%czona."
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $true; Message = $message }
    }
    catch {
        $message = ((P "B%l%%a%d naprawy drukarek: {0}") -f $_.Exception.Message)
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $false; Message = $message }
    }
}

function Invoke-MicrosoftStoreReset([scriptblock]$Log) {
    if ($Log) { & $Log (P "Uruchamianie resetu Microsoft Store...") }
    try {
        Start-Process wsreset.exe -ErrorAction Stop | Out-Null
        $message = P "Reset Microsoft Store uruchomiony."
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $true; Message = $message }
    }
    catch {
        $message = ((P "B%l%%a%d uruchamiania wsreset.exe: {0}") -f $_.Exception.Message)
        if ($Log) { & $Log $message }
        [pscustomobject]@{ Success = $false; Message = $message }
    }
}

function Open-WindowsUpdate([scriptblock]$Log) {
    $target = Get-SelectedTargetOs
    $launchers = switch ($target) {
        "Windows 7" {
            @(
                @{ FilePath = "control.exe"; Arguments = "/name Microsoft.WindowsUpdate" },
                @{ FilePath = "wuapp.exe"; Arguments = $null }
            )
        }
        default {
            @(
                @{ FilePath = "explorer.exe"; Arguments = "ms-settings:windowsupdate" },
                @{ FilePath = "control.exe"; Arguments = "/name Microsoft.WindowsUpdate" }
            )
        }
    }

    if ($Log) { & $Log ((P "Otwieranie Windows Update dla profilu: {0}") -f $target) }
    foreach ($launcher in $launchers) {
        try {
            if ($launcher.Arguments) {
                Start-Process -FilePath $launcher.FilePath -ArgumentList $launcher.Arguments -ErrorAction Stop | Out-Null
            }
            else {
                Start-Process -FilePath $launcher.FilePath -ErrorAction Stop | Out-Null
            }

            $message = ((P "Operacja zako%n%czona pomy%s%lnie. Otworzono Windows Update dla profilu {0}.") -f $target)
            if ($Log) { & $Log $message }
            return [pscustomobject]@{ Success = $true; Message = $message }
        }
        catch {
            if ($Log) { & $Log ((P "Nieudana pr%o%ba otwarcia Windows Update przez {0}: {1}") -f $launcher.FilePath, $_.Exception.Message) }
        }
    }

    [pscustomobject]@{ Success = $false; Message = ((P "Nie uda%l%o si%e% otworzy%c% Windows Update dla profilu {0}.") -f $target) }
}

function Invoke-WindowsUpdateScan([scriptblock]$Log) {
    $target = Get-SelectedTargetOs
    $commands = switch ($target) {
        "Windows 7" { @("wuauclt /detectnow", "wuauclt /resetauthorization /detectnow") }
        "Windows 11" { @("UsoClient StartScan", "usoclient StartScan", "wuauclt /detectnow") }
        default { @("UsoClient StartScan", "usoclient StartScan", "wuauclt /detectnow") }
    }

    if ($Log) { & $Log ((P "Uruchamianie skanowania Windows Update dla profilu: {0}") -f $target) }
    $result = Invoke-CompatCommand -Commands $commands -Log $Log
    if (-not $result.Success) {
        return [pscustomobject]@{ Success = $false; Message = ((P "Nie uda%l%o si%e% uruchomi%c% skanowania Windows Update dla profilu {0}.") -f $target) }
    }

    if ($Log) { & $Log ((P "Windows Update: uruchomiono polecenie {0}") -f $result.Command) }
    [pscustomobject]@{ Success = $true; Message = ((P "Operacja zako%n%czona pomy%s%lnie. Uruchomiono skanowanie Windows Update dla profilu {0}.") -f $target) }
}

function Invoke-WindowsUpdateReport([scriptblock]$Log) {
    $target = Get-SelectedTargetOs
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((P "Raport Windows Update"))
    $lines.Add(("Profil systemu: {0}" -f $target))

    $compat = Invoke-CompatCommand -Commands @("sc query wuauserv", "powershell -NoProfile -Command ""Get-Service -Name wuauserv | Select-Object Status,Name,DisplayName | Format-List""") -Log $null
    if ($compat.Success) {
        $serviceState = (($compat.Output | Where-Object { $_ -match 'STATE|Status' }) -join " ").Trim()
        if ([string]::IsNullOrWhiteSpace($serviceState)) { $serviceState = "OK" }
        $lines.Add(("Stan us%l%ugi Windows Update: {0}" -f $serviceState))
    }
    else {
        $lines.Add((P "B%l%%a%d: brak danych o us%l%udze Windows Update."))
    }

    $sdPath = Join-Path $env:WINDIR "SoftwareDistribution"
    if (Test-Path -LiteralPath $sdPath) {
        $lines.Add(("SoftwareDistribution: {0}" -f (Format-Bytes (Get-FolderSize -Path $sdPath))))
    }
    else {
        $lines.Add("SoftwareDistribution: BRAK")
    }

    $lines.Add("Raport pokazuje tylko stan lokalny komponentow.")

    $path = Save-Report -Prefix "windows_update" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport Windows Update zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Invoke-WifiProfilesReport([scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $profiles = Invoke-CompatCommand -Commands @("netsh wlan show profiles") -Log $null
    if ($profiles.Success) {
        $count = @($profiles.Output | Where-Object { $_ -match 'All User Profile' }).Count
        $lines.Add(("Liczba zapisanych profili Wi-Fi: {0}" -f $count))
    }
    else {
        $lines.Add((P "B%l%%a%d: brak danych o profilach Wi-Fi."))
    }

    $interfaces = Invoke-CompatCommand -Commands @("netsh wlan show interfaces") -Log $null
    if ($interfaces.Success) {
        $ssid = (($interfaces.Output | Where-Object { $_ -match '^\s*SSID\s*:' -and $_ -notmatch 'BSSID' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
        $signal = (($interfaces.Output | Where-Object { $_ -match '^\s*Signal\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
        $lines.Add(("Aktualne SSID: {0}" -f $(if ($ssid) { $ssid } else { "BRAK" })))
        $lines.Add(("Sygna%l%: {0}" -f $(if ($signal) { $signal } else { "BRAK" })))
    }
    else {
        $lines.Add((P "B%l%%a%d: brak aktywnego interfejsu Wi-Fi."))
    }

    $lines.Add((P "Raport nie zawiera has%e%%l% i pokazuje tylko skr%o%t stanu."))

    $path = Save-Report -Prefix "wifi_profiles" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport Wi-Fi zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Open-WifiProfiles([scriptblock]$Log) {
    $result = Invoke-CompatCommand -Commands @("netsh wlan show profiles") -Log $null
    if (-not $result.Success) {
        return [pscustomobject]@{ Success = $false; Message = (P "Nie uda%l%o si%e% pobra%c% listy profili Wi-Fi.") }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $count = @($result.Output | Where-Object { $_ -match 'All User Profile' }).Count
    $sample = @($result.Output | Where-Object { $_ -match 'All User Profile' } | Select-Object -First 10 | ForEach-Object { ($_ -replace '.*:\s*', '').Trim() })
    $lines.Add(("Liczba zapisanych profili: {0}" -f $count))
    foreach ($name in $sample) { $lines.Add(("SSID: {0}") -f $name) }
    if ($count -gt $sample.Count) { $lines.Add(("Pozosta%l%e profile: {0}" -f ($count - $sample.Count))) }

    $path = Save-Report -Prefix "wifi_podglad" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Zapisano podglad profili Wi-Fi: {0}") -f $path)
        ReportPath = $path
    }
}

function Open-WifiInterfaces([scriptblock]$Log) {
    $result = Invoke-CompatCommand -Commands @("netsh wlan show interfaces") -Log $null
    if (-not $result.Success) {
        return [pscustomobject]@{ Success = $false; Message = (P "Nie uda%l%o si%e% pobra%c% danych interfejsu Wi-Fi.") }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $name = (($result.Output | Where-Object { $_ -match '^\s*Name\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $ssid = (($result.Output | Where-Object { $_ -match '^\s*SSID\s*:' -and $_ -notmatch 'BSSID' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $signal = (($result.Output | Where-Object { $_ -match '^\s*Signal\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $state = (($result.Output | Where-Object { $_ -match '^\s*State\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $lines.Add(("Interfejs: {0}" -f $name))
    $lines.Add(("Stan: {0}" -f $state))
    $lines.Add(("SSID: {0}" -f $(if ($ssid) { $ssid } else { "BRAK" })))
    $lines.Add(("Sygna%l%: {0}" -f $(if ($signal) { $signal } else { "BRAK" })))

    $path = Save-Report -Prefix "wifi_interfejsy" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Zapisano podglad interfejsu Wi-Fi: {0}") -f $path)
        ReportPath = $path
    }
}

function Open-WifiProfileDetails([string]$ProfileName, [scriptblock]$Log) {
    if ([string]::IsNullOrWhiteSpace($ProfileName)) {
        return [pscustomobject]@{ Success = $false; Message = (P "Podaj nazw%e% sieci Wi-Fi do sprawdzenia.") }
    }

    $escapedName = $ProfileName.Replace('"', '\"')
    $result = Invoke-CompatCommand -Commands @("netsh wlan show profile name=""$escapedName""") -Log $null
    if (-not $result.Success) {
        return [pscustomobject]@{ Success = $false; Message = ((P "Nie uda%l%o si%e% pobra%c% profilu Wi-Fi: {0}") -f $ProfileName) }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $auth = (($result.Output | Where-Object { $_ -match '^\s*Authentication\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $cipher = (($result.Output | Where-Object { $_ -match '^\s*Cipher\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $mode = (($result.Output | Where-Object { $_ -match '^\s*Connection mode\s*:' } | Select-Object -First 1) -replace '.*:\s*', '').Trim()
    $lines.Add(("Profil Wi-Fi: {0}" -f $ProfileName))
    $lines.Add(("Autoryzacja: {0}" -f $auth))
    $lines.Add(("Szyfrowanie: {0}" -f $cipher))
    $lines.Add(("Tryb po%l%a%c%zenia: {0}" -f $mode))
    $lines.Add((P "Has%l%o nie jest pokazywane."))

    $safeName = ($ProfileName -replace '[^A-Za-z0-9]+', '_').Trim('_').ToLower()
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = "profil_wifi" }
    $path = Save-Report -Prefix ("wifi_profil_" + $safeName) -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Zapisano szczeg%o%ly profilu Wi-Fi: {0}") -f $path)
        ReportPath = $path
    }
}

function Get-WifiProfileNames {
    $result = Invoke-CompatCommand -Commands @("netsh wlan show profiles") -Log $null
    $names = New-Object System.Collections.Generic.List[string]
    if (-not $result.Success) { return $names }

    foreach ($line in $result.Output) {
        $text = $line.ToString()
        if ($text -match ":\s*(.+)$") {
            $candidate = $matches[1].Trim()
            if (-not [string]::IsNullOrWhiteSpace($candidate) -and -not $names.Contains($candidate)) {
                [void]$names.Add($candidate)
            }
        }
    }
    $names
}

function Refresh-WifiProfileList([scriptblock]$Log) {
    if (-not $script:controls.wifiProfilesList) { return }
    $names = Get-WifiProfileNames
    $script:controls.wifiProfilesList.Items.Clear()
    foreach ($name in $names) { [void]$script:controls.wifiProfilesList.Items.Add($name) }

    if ($names.Count -gt 0) {
        $script:controls.wifiProfilesList.SelectedIndex = 0
        if ($script:controls.wifiProfileName) { $script:controls.wifiProfileName.Text = $names[0] }
        if ($Log) { & $Log ((P "Od%s%wie%z%ono list%e% profili Wi-Fi: {0} pozycji.") -f $names.Count) }
    }
    else {
        if ($script:controls.wifiProfileName) { $script:controls.wifiProfileName.Text = "" }
        if ($Log) { & $Log (P "Nie znaleziono zapisanych profili Wi-Fi.") }
    }
}

function Invoke-StartupOverview([scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((P "Raport autostartu"))
    foreach ($folder in @([Environment]::GetFolderPath("Startup"), "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup")) {
        $entries = @()
        if (Test-Path -LiteralPath $folder) { $entries = @(Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) }
        $lines.Add(("Folder autostartu: {0} | wpisy: {1}" -f $folder, $entries.Count))
    }
    foreach ($path in @("HKCU:\Software\Microsoft\Windows\CurrentVersion\Run","HKLM:\Software\Microsoft\Windows\CurrentVersion\Run","HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run")) {
        try {
            $count = @((Get-ItemProperty -Path $path -ErrorAction Stop).PSObject.Properties | Where-Object Name -notlike "PS*").Count
            $lines.Add(("Rejestr autostartu: {0} | wpisy: {1}" -f $path, $count))
        } catch {
            $lines.Add(("Rejestr autostartu: {0} | BRAK lub brak dostepu" -f $path))
        }
    }
    $path = Save-Report -Prefix "autostart" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport autostartu zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Invoke-NetworkProfileReport([scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((P "Raport profilu sieci"))
    try {
        $connected = @(Get-NetAdapter | Where-Object Status -eq "Up")
        $lines.Add(("Aktywne adaptery: {0}" -f $connected.Count))
        foreach ($adapter in $connected | Select-Object -First 5) { $lines.Add(("Adapter: {0} | {1}" -f $adapter.Name, $adapter.Status)) }
    }
    catch {
        $lines.Add((P "Ostrze%z%enie: brak pe%l%nych danych adapter%o%w."))
    }
    try {
        Get-NetIPConfiguration | ForEach-Object {
            $ipv4 = ($_.IPv4Address | Select-Object -ExpandProperty IPAddress) -join ", "
            $gw = ($_.IPv4DefaultGateway | Select-Object -ExpandProperty NextHop) -join ", "
            if ($ipv4 -or $gw) { $lines.Add(("IP: {0} | IPv4: {1} | Brama: {2}" -f $_.InterfaceAlias, $ipv4, $(if ($gw) { $gw } else { "BRAK" }))) }
        }
    }
    catch {
        $lines.Add((P "B%l%%a%d: nie uda%l%o si%e% pobra%c% konfiguracji IP."))
    }
    try { Get-NetConnectionProfile | ForEach-Object { $lines.Add(("Profil: {0} | {1} | {2}") -f $_.Name, $_.NetworkCategory, $_.IPv4Connectivity) } } catch { $lines.Add("Profil: brak danych.") }
    $path = Save-Report -Prefix "profil_sieci" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport profilu sieci zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Invoke-QuickDiagnostics([scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((P "Szybka diagnostyka"))
    $lines.Add(("Komputer: {0}" -f $env:COMPUTERNAME))
    $lines.Add(("Uzytkownik: {0}" -f $env:USERNAME))
    foreach ($target in @("1.1.1.1","8.8.8.8","google.com")) {
        $ok = Test-Connection -Count 1 -Quiet -ComputerName $target -ErrorAction SilentlyContinue
        $lines.Add(("Ping {0}: {1}" -f $target, (Format-BoolStatus $ok)))
    }
    $path = Save-Report -Prefix "diagnostyka" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport diagnostyczny zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Invoke-SystemReport([scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((P "Raport systemu"))
    try {
        $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $bios = Get-CimInstance Win32_BIOS
        $lines.Add(("Komputer: {0}" -f $env:COMPUTERNAME)); $lines.Add(("Windows: {0}" -f $os.Caption)); $lines.Add(("Wersja: {0} build {1}" -f $os.Version, $os.BuildNumber))
        $lines.Add(("Ostatni start: {0}" -f $os.LastBootUpTime)); $lines.Add(("RAM: {0}" -f (Format-Bytes $cs.TotalPhysicalMemory)))
        $lines.Add(("BIOS: {0} {1}" -f $bios.Manufacturer, $bios.SMBIOSBIOSVersion))
    } catch { $lines.Add($_.Exception.Message) }
    try { Get-PSDrive -PSProvider FileSystem | ForEach-Object { $lines.Add(("Dysk {0}: wolne {1}" -f $_.Name, (Format-Bytes $_.Free))) } } catch { $lines.Add($_.Exception.Message) }
    try {
        $physicalDisks = Get-PhysicalDisk -ErrorAction Stop
        foreach ($disk in $physicalDisks) { $lines.Add(("Nosnik: {0} | stan {1}" -f $disk.FriendlyName, $disk.HealthStatus)) }
    }
    catch {
        try {
            Get-CimInstance Win32_DiskDrive | ForEach-Object { $lines.Add(("Nosnik: {0} | rozmiar {1}" -f $_.Model, (Format-Bytes $_.Size))) }
        }
        catch {
            $lines.Add($_.Exception.Message)
        }
    }
    $path = Save-Report -Prefix "system_report" -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport systemowy zapisano: {0}") -f $path)
        ReportPath = $path
    }
}

function Export-CurrentLog([string]$Text, [scriptblock]$Log) {
    $dialog = New-Object System.Windows.Forms.SaveFileDialog
    $dialog.Filter = "HTML files (*.html)|*.html|All files (*.*)|*.*"
    $dialog.FileName = "DDSystems_log_{0}.html" -f (Get-Date -Format "yyyyMMdd_HHmmss")
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $filtered = Get-CondensedLogLines -Text $Text -MaxLines 40
        $html = Convert-LinesToHtml -Lines $filtered.ToArray() -Title "DD&Systems - Log"
        $html | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8
        if ($Log) { & $Log ((P "Zapisano log: {0}") -f $dialog.FileName) }
        return [pscustomobject]@{ Success = $true; Message = ((P "Operacja zako%n%czona pomy%s%lnie. Log zapisano: {0}") -f $dialog.FileName) }
    }
    [pscustomobject]@{ Success = $false; Message = (P "Anulowano zapis logu.") }
}

function Invoke-CategoryReport([string]$CategoryName, [string]$Prefix, [scriptblock]$Log, [string]$SnapshotResultText = "", [string]$SnapshotStatusText = "") {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add(("Kategoria: {0}" -f $CategoryName))
    $lines.Add(("Komputer: {0}" -f $env:COMPUTERNAME))
    $lines.Add(("Uzytkownik: {0}" -f $env:USERNAME))
    $lines.Add(("Data: {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
    $resultText = if ([string]::IsNullOrWhiteSpace($SnapshotResultText)) { $script:controls.result.Text } else { $SnapshotResultText }
    $lines.Add(("Status: {0}" -f $resultText))
    $statusText = if ([string]::IsNullOrWhiteSpace($SnapshotStatusText)) { $script:controls.status.Text } else { $SnapshotStatusText }
    $lines.Add(("Komunikat: {0}" -f $statusText))

    $logText = if ($script:controls.log -and $script:controls.log.Text) { $script:controls.log.Text } else { "" }
    $filteredLog = Get-CondensedLogLines -Text $logText -MaxLines 15
    if ($filteredLog.Count -eq 0) { $lines.Add("Brak wpisow w logu.") } else { foreach ($line in $filteredLog) { $lines.Add($line) } }

    $path = Save-Report -Prefix $Prefix -Lines $lines -Log $Log
    [pscustomobject]@{
        Success = $true
        Message = ((P "Operacja zako%n%czona pomy%s%lnie. Raport kategorii {0} zapisano: {1}") -f $CategoryName, $path)
        ReportPath = $path
    }
}

function Show-ReportFile([string]$Path, [scriptblock]$Log) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return }
    try {
        Start-Process -FilePath $Path | Out-Null
    }
    catch {
        if ($Log) { & $Log ((P "Nie uda%l%o si%e% otworzy%c% raportu: {0}") -f $_.Exception.Message) }
    }
}

function Save-OperationReport([string]$OperationName, [pscustomobject]$Result, [scriptblock]$Log) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add(("Operacja: {0}" -f $OperationName))
    $lines.Add(("Data: {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
    $lines.Add(("Komputer: {0}" -f $env:COMPUTERNAME))
    $lines.Add(("Uzytkownik: {0}" -f $env:USERNAME))
    $lines.Add(("Wynik: {0}" -f $script:controls.result.Text))
    $lines.Add(("Komunikat: {0}" -f $(if ($Result -and $Result.Message) { $Result.Message } else { $script:controls.status.Text })))

    $logText = if ($script:controls.log -and $script:controls.log.Text) { $script:controls.log.Text } else { "" }
    $filteredLog = Get-CondensedLogLines -Text $logText -MaxLines 20
    if ($filteredLog.Count -eq 0) { $lines.Add("Brak wpisow w logu.") } else { foreach ($line in $filteredLog) { $lines.Add($line) } }

    $safeName = ($OperationName -replace '[^A-Za-z0-9]+', '_').Trim('_').ToLower()
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = "operacja" }
    $path = Save-Report -Prefix ("operacja_" + $safeName) -Lines $lines -Log $Log
    $path
}

$script:controls = @{}
$script:actionButtons = New-Object System.Collections.Generic.List[System.Windows.Forms.Button]
$script:currentConsoleProcess = $null
$script:cancelRequested = $false

function Set-CancelAvailability([bool]$Enabled) {
    if ($script:controls.cancel) {
        $script:controls.cancel.Enabled = $Enabled
    }
}

function Stop-ActiveConsoleProcess([scriptblock]$Log) {
    $process = $script:currentConsoleProcess
    if (-not $process) { return $false }

    try {
        if (-not $process.HasExited) {
            Start-Process -FilePath "taskkill.exe" -ArgumentList @("/PID", $process.Id.ToString(), "/T", "/F") -WindowStyle Hidden -Wait | Out-Null
        }
        if ($Log) { & $Log ((P "Wyslano zadanie przerwania procesu PID {0}.") -f $process.Id) }
        $script:controls.status.Text = P "Trwa przerywanie operacji..."
        [System.Windows.Forms.Application]::DoEvents()
        return $true
    }
    catch {
        if ($Log) { & $Log ((P "Nie udalo sie przerwac procesu: {0}") -f $_.Exception.Message) }
        return $false
    }
}

function Set-UiBusy([bool]$Busy, [string]$Message) {
    foreach ($b in $script:actionButtons) { $b.Enabled = -not $Busy }
    $script:controls.export.Enabled = -not $Busy
    $script:controls.clear.Enabled = -not $Busy
    $script:controls.isBusy = $Busy
    $script:controls.status.Text = $Message
    if ($Busy) {
        $script:controls.progress.Style = "Marquee"
        $script:controls.result.Text = P "OPERACJA W TOKU"
        $script:controls.status.ForeColor = $green
        $script:controls.result.ForeColor = $black
        $script:controls.result.BackColor = $alert
        $script:controls.status.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
        $script:controls.busyTimer.Start()
        Set-CancelAvailability -Enabled $false
    }
    else {
        $script:controls.progress.Style = "Continuous"
        $script:controls.busyTimer.Stop()
        $script:controls.pulse = $false
        $script:controls.status.ForeColor = $script:controls.statusNormalColor
        $script:controls.status.Font = New-Object System.Drawing.Font("Consolas", 10)
        Set-CancelAvailability -Enabled $false
        $script:cancelRequested = $false
        $script:currentConsoleProcess = $null
    }
    if (-not $Busy) { $script:controls.progress.Value = 0 }
    [System.Windows.Forms.Application]::DoEvents()
}

function New-ActionButton($Parent, [string]$Text, [int]$X, [int]$Y, [scriptblock]$Handler, $Back, $Fore, $Border) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text; $b.Size = New-Object System.Drawing.Size(320, 52); $b.Location = New-Object System.Drawing.Point($X, $Y)
    $b.BackColor = $Back; $b.ForeColor = $Fore; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderColor = $Border; $b.FlatAppearance.BorderSize = 1
    $b.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $b.Add_Click($Handler); $Parent.Controls.Add($b); [void]$script:actionButtons.Add($b); $b
}

$form = New-Object System.Windows.Forms.Form
$form.Text = "DD&Systems"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(1340, 860)
$form.MinimumSize = New-Object System.Drawing.Size(1340, 860)
$form.BackColor = [System.Drawing.Color]::FromArgb(4, 10, 4)

$black = [System.Drawing.Color]::FromArgb(4, 10, 4)
$panel = [System.Drawing.Color]::FromArgb(10, 20, 10)
$panelAlt = [System.Drawing.Color]::FromArgb(12, 28, 12)
$border = [System.Drawing.Color]::FromArgb(26, 70, 26)
$green = [System.Drawing.Color]::FromArgb(0, 255, 102)
$greenSoft = [System.Drawing.Color]::FromArgb(120, 255, 170)
$greenDim = [System.Drawing.Color]::FromArgb(90, 170, 110)
$text = [System.Drawing.Color]::FromArgb(190, 255, 205)
$textStrong = [System.Drawing.Color]::FromArgb(235, 255, 240)
$alert = [System.Drawing.Color]::FromArgb(255, 210, 90)
$danger = [System.Drawing.Color]::FromArgb(255, 110, 110)

$title = New-Object System.Windows.Forms.Label
$title.Text = "DD&Systems // MATRIX SERVICE CONSOLE"; $title.Location = New-Object System.Drawing.Point(22, 16); $title.AutoSize = $true
$title.ForeColor = $green; $title.Font = New-Object System.Drawing.Font("Consolas", 20, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($title)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = P "> Serwis Windows: czyszczenie, sie%c%, system, update i diagnostyka"; $sub.Location = New-Object System.Drawing.Point(24, 52); $sub.AutoSize = $true
$sub.ForeColor = $textStrong; $sub.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($sub)

$admin = New-Object System.Windows.Forms.Label
$admin.Text = if (Test-IsAdministrator) { P "> Uprawnienia administratora: AKTYWNE" } else { P "> Uruchom launcher, aby dosta%c% UAC i pe%l%ny dost%e%p do narz%e%dzi" }
$admin.Location = New-Object System.Drawing.Point(24, 78); $admin.AutoSize = $true; $admin.ForeColor = $greenSoft; $admin.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($admin)

$targetLabel = New-Object System.Windows.Forms.Label
$targetLabel.Text = P "Profil systemu:"
$targetLabel.Location = New-Object System.Drawing.Point(980, 24)
$targetLabel.AutoSize = $true
$targetLabel.ForeColor = $greenSoft
$targetLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($targetLabel)

$targetOs = New-Object System.Windows.Forms.ComboBox
$targetOs.Location = New-Object System.Drawing.Point(1120, 20)
$targetOs.Size = New-Object System.Drawing.Size(184, 28)
$targetOs.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$targetOs.BackColor = $panel
$targetOs.ForeColor = $greenSoft
$targetOs.Font = New-Object System.Drawing.Font("Consolas", 10)
[void]$targetOs.Items.Add("Windows 7")
[void]$targetOs.Items.Add("Windows 10")
[void]$targetOs.Items.Add("Windows 11")
$targetOs.SelectedItem = "Windows 11"
$form.Controls.Add($targetOs)
$script:controls.targetOs = $targetOs

$statusPanel = New-Object System.Windows.Forms.Panel
$statusPanel.Location = New-Object System.Drawing.Point(24, 108); $statusPanel.Size = New-Object System.Drawing.Size(1280, 102); $statusPanel.BackColor = $panel; $statusPanel.BorderStyle = "FixedSingle"; $form.Controls.Add($statusPanel)

$statusHead = New-Object System.Windows.Forms.Label
$statusHead.Text = "> STATUS"; $statusHead.Location = New-Object System.Drawing.Point(14, 10); $statusHead.AutoSize = $true; $statusHead.ForeColor = $green; $statusHead.Font = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold); $statusPanel.Controls.Add($statusHead)

$status = New-Object System.Windows.Forms.Label
$status.Text = P "Gotowe do pracy."; $status.Location = New-Object System.Drawing.Point(14, 34); $status.Size = New-Object System.Drawing.Size(860, 36); $status.ForeColor = $text; $status.Font = New-Object System.Drawing.Font("Consolas", 10); $statusPanel.Controls.Add($status); $script:controls.status = $status
$script:controls.statusNormalColor = $text

$resultLabel = New-Object System.Windows.Forms.Label
$resultLabel.Text = P "OCZEKIWANIE"
$resultLabel.Location = New-Object System.Drawing.Point(930, 18)
$resultLabel.Size = New-Object System.Drawing.Size(330, 42)
$resultLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$resultLabel.BackColor = $panelAlt
$resultLabel.BorderStyle = "FixedSingle"
$resultLabel.ForeColor = $greenSoft
$resultLabel.Font = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold)
$statusPanel.Controls.Add($resultLabel)
$script:controls.result = $resultLabel
$script:controls.resultNormalColor = $greenSoft
$script:controls.resultNormalBackColor = $panelAlt

$hint = New-Object System.Windows.Forms.Label
$hint.Text = P "Wskaz%o%wka: operacje serwisowe uruchamiane sa od razu. Przed zmianami sprawdzaj opis i log."; $hint.Location = New-Object System.Drawing.Point(14, 76); $hint.AutoSize = $true; $hint.ForeColor = $greenDim; $hint.Font = New-Object System.Drawing.Font("Consolas", 9); $statusPanel.Controls.Add($hint)

$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Location = New-Object System.Drawing.Point(24, 224); $tabs.Size = New-Object System.Drawing.Size(1280, 344); $tabs.Font = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)
$tabs.SizeMode = [System.Windows.Forms.TabSizeMode]::Fixed
$tabs.ItemSize = New-Object System.Drawing.Size(150, 42)
$tabs.DrawMode = [System.Windows.Forms.TabDrawMode]::OwnerDrawFixed
$tabs.Padding = New-Object System.Drawing.Point(18, 8)
$form.Controls.Add($tabs)

$tabNames = @((P "Czyszczenie"), (P "Instalacja"), (P "Sie%c%"), "Wi-Fi", "System", "Windows Update", (P "Diagnostyka"), (P "Szukaj"))
$tabPages = @{}
foreach ($name in $tabNames) {
    $page = New-Object System.Windows.Forms.TabPage
    $page.Text = $name; $page.BackColor = $black; $page.ForeColor = $text; $tabs.TabPages.Add($page)
    $tabPages[$name] = $page
}

$tabs.Add_DrawItem({
    param($sender, $e)

    $tabRect = $sender.GetTabRect($e.Index)
    $textRect = New-Object System.Drawing.RectangleF($tabRect.X, $tabRect.Y, $tabRect.Width, $tabRect.Height)
    $isSelected = ($sender.SelectedIndex -eq $e.Index)
    $bgBrush = if ($isSelected) {
        New-Object System.Drawing.SolidBrush($green)
    }
    else {
        New-Object System.Drawing.SolidBrush($panel)
    }
    $fgBrush = if ($isSelected) {
        New-Object System.Drawing.SolidBrush($black)
    }
    else {
        New-Object System.Drawing.SolidBrush($greenSoft)
    }

    $e.Graphics.FillRectangle($bgBrush, $tabRect)
    $e.Graphics.DrawRectangle((New-Object System.Drawing.Pen($border)), $tabRect)

    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $e.Graphics.DrawString($sender.TabPages[$e.Index].Text, $sender.Font, $fgBrush, $textRect, $sf)

    $bgBrush.Dispose()
    $fgBrush.Dispose()
    $sf.Dispose()
})

foreach ($pair in @(
    @{ Name = (P "Czyszczenie"); Text = (P "Narz%e%dzia do czyszczenia systemu i aktualizacji aplikacji.") },
    @{ Name = (P "Instalacja"); Text = (P "Automatyczna instalacja wybranych program%o%w przez winget.") },
    @{ Name = (P "Sie%c%"); Text = (P "Reset i naprawa stosu sieciowego, us%l%ug i ustawie%n% sieci.") },
    @{ Name = "Wi-Fi"; Text = (P "Podgl%a%d zapisanych sieci Wi-Fi i raport serwisowy bez hase%l%.") },
    @{ Name = "System"; Text = (P "SFC, DISM, Windows Update, przywracanie systemu, drukarki i Store.") },
    @{ Name = "Windows Update"; Text = (P "Szybki dost%e%p do aktualizacji, skanowania i raportu Windows Update.") },
    @{ Name = (P "Diagnostyka"); Text = (P "Raporty i podgl%a%d kluczowych danych serwisowych.") },
    @{ Name = (P "Szukaj"); Text = (P "Wyszukiwanie plik%o%w i folder%o%w po nazwie, wzorcu lub fragmencie nazwy.") }
)) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $pair.Text; $l.Location = New-Object System.Drawing.Point(18, 20); $l.Size = New-Object System.Drawing.Size(1220, 34); $l.ForeColor = $greenSoft; $l.Font = New-Object System.Drawing.Font("Consolas", 11)
    $tabPages[$pair.Name].Controls.Add($l)
}

$logBox = New-Object System.Windows.Forms.RichTextBox
$logBox.Location = New-Object System.Drawing.Point(24, 626); $logBox.Size = New-Object System.Drawing.Size(1280, 166); $logBox.Multiline = $true; $logBox.ScrollBars = "Vertical"; $logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(1, 8, 1); $logBox.ForeColor = $green; $logBox.Font = New-Object System.Drawing.Font("Consolas", 10); $logBox.BorderStyle = "FixedSingle"; $logBox.DetectUrls = $false; $form.Controls.Add($logBox)
$script:controls.log = $logBox

$busyTimer = New-Object System.Windows.Forms.Timer
$busyTimer.Interval = 350
$busyTimer.Add_Tick({
    if (-not $script:controls.isBusy) { return }
    $script:controls.pulse = -not $script:controls.pulse
    if ($script:controls.pulse) {
        $script:controls.status.ForeColor = $green
        $script:controls.result.ForeColor = $alert
    }
    else {
        $script:controls.status.ForeColor = $alert
        $script:controls.result.ForeColor = $greenSoft
    }
})
$script:controls.busyTimer = $busyTimer
$script:controls.isBusy = $false
$script:controls.pulse = $false

$appendLog = {
    param([string]$Message)
    if (-not (Test-LogLineImportant -Text $Message)) { return }
    $line = "[{0}] {1}{2}" -f (Get-Date -Format "HH:mm:ss"), $Message, [Environment]::NewLine
    $level = Get-MessageLevel -Text $Message
    $color = switch ($level) {
        "error" { $danger }
        "warn" { $alert }
        "success" { $green }
        default { $textStrong }
    }
    $script:controls.log.SelectionStart = $script:controls.log.TextLength
    $script:controls.log.SelectionLength = 0
    $script:controls.log.SelectionColor = $color
    $script:controls.log.AppendText($line)
    $script:controls.log.SelectionColor = $textStrong
    $script:controls.log.SelectionStart = $script:controls.log.TextLength
    $script:controls.log.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Invoke-UiAction([string]$BusyText, [scriptblock]$Body, [string]$ErrorText) {
    Set-UiBusy -Busy $true -Message $BusyText
    try {
        $result = & $Body
        if ($result -and $result.Cancelled) {
            $script:controls.result.Text = P "ANULOWANO"
            $script:controls.result.ForeColor = $black
            $script:controls.result.BackColor = $alert
        }
        elseif ($result -and $result.Success -eq $false) {
            $script:controls.result.Text = P "OPERACJA NIEUDANA"
            $script:controls.result.ForeColor = $danger
            $script:controls.result.BackColor = $panelAlt
        }
        elseif ($result -and $result.Message -and ($result.Message -like "*ostrze*")) {
            $script:controls.result.Text = P "OSTRZE%z%ENIE"
            $script:controls.result.ForeColor = $black
            $script:controls.result.BackColor = $alert
        }
        else {
            $script:controls.result.Text = P "OPERACJA UDANA"
            $script:controls.result.ForeColor = $black
            $script:controls.result.BackColor = $green
        }
        if ($result -and $result.Message) { Set-UiBusy -Busy $false -Message $result.Message } else { Set-UiBusy -Busy $false -Message (P "Operacja zako%n%czona.") }
        $reportToOpen = if ($result -and $result.PSObject.Properties["ReportPath"] -and $result.ReportPath) {
            $result.ReportPath
        }
        else {
            Save-OperationReport -OperationName $BusyText -Result $result -Log $appendLog
        }
        Show-ReportFile -Path $reportToOpen -Log $appendLog
    }
    catch {
        & $appendLog ((P "B%l%%a%d: {0}") -f $_.Exception.Message)
        $script:controls.result.Text = P "OPERACJA NIEUDANA"
        $script:controls.result.ForeColor = $danger
        $script:controls.result.BackColor = $panelAlt
        Set-UiBusy -Busy $false -Message $ErrorText
        $errorResult = [pscustomobject]@{ Success = $false; Message = $ErrorText }
        $operationReport = Save-OperationReport -OperationName $BusyText -Result $errorResult -Log $appendLog
        Show-ReportFile -Path $operationReport -Log $appendLog
    }
}

New-ActionButton $tabPages[(P "Czyszczenie")] (P "Wyczy%s%%c% pliki tymczasowe") 20 64 { Invoke-UiAction (P "Trwa czyszczenie...") { Invoke-SystemCleanup -Log $appendLog -IncludeOldDownloads $script:controls.cleanupDownloadsCheckbox.Checked } (P "B%l%%a%d czyszczenia.") } $panel $green $border
New-ActionButton $tabPages[(P "Czyszczenie")] "Winget upgrade --all" 310 64 { Invoke-UiAction (P "Trwa aktualizacja przez winget...") { Invoke-WingetUpgradeAll -Log $appendLog } (P "B%l%%a%d aktualizacji.") } $panel $green $border
New-ActionButton $tabPages[(P "Czyszczenie")] (P "Napraw Windows Update") 600 64 { Invoke-UiAction (P "Trwa naprawa Windows Update...") { Invoke-WindowsUpdateRepair -Log $appendLog } (P "B%l%%a%d Windows Update.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Czyszczenie")] "Reset Microsoft Store" 20 124 { Invoke-UiAction (P "Uruchamianie wsreset.exe...") { Invoke-MicrosoftStoreReset -Log $appendLog } (P "B%l%%a%d resetu Store.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Czyszczenie")] (P "Raport kategorii") 310 124 { Invoke-UiAction (P "Tworzenie raportu kategorii Czyszczenie...") { Invoke-CategoryReport -CategoryName (P "Czyszczenie") -Prefix "raport_czyszczenie" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panel $green $border

$cleanupDownloadsCheckbox = New-Object System.Windows.Forms.CheckBox
$cleanupDownloadsCheckbox.Text = P "Usuwaj z Pobrane pliki starsze niz 30 dni"
$cleanupDownloadsCheckbox.Location = New-Object System.Drawing.Point(20, 192)
$cleanupDownloadsCheckbox.Size = New-Object System.Drawing.Size(420, 28)
$cleanupDownloadsCheckbox.Checked = $false
$cleanupDownloadsCheckbox.BackColor = $panel
$cleanupDownloadsCheckbox.ForeColor = $greenSoft
$cleanupDownloadsCheckbox.FlatStyle = "Flat"
$cleanupDownloadsCheckbox.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Czyszczenie")].Controls.Add($cleanupDownloadsCheckbox)
$script:controls.cleanupDownloadsCheckbox = $cleanupDownloadsCheckbox

$cleanupDownloadsState = New-Object System.Windows.Forms.Label
$cleanupDownloadsState.Text = P "WYLACZONE"
$cleanupDownloadsState.Location = New-Object System.Drawing.Point(450, 192)
$cleanupDownloadsState.Size = New-Object System.Drawing.Size(160, 28)
$cleanupDownloadsState.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$cleanupDownloadsState.BackColor = $panelAlt
$cleanupDownloadsState.BorderStyle = "FixedSingle"
$cleanupDownloadsState.ForeColor = $greenSoft
$cleanupDownloadsState.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Czyszczenie")].Controls.Add($cleanupDownloadsState)
$script:controls.cleanupDownloadsState = $cleanupDownloadsState

$cleanupDownloadsCheckbox.Add_CheckedChanged({
    if ($script:controls.cleanupDownloadsCheckbox.Checked) {
        $script:controls.cleanupDownloadsState.Text = P "AKTYWNE"
        $script:controls.cleanupDownloadsState.ForeColor = $black
        $script:controls.cleanupDownloadsState.BackColor = $green
    }
    else {
        $script:controls.cleanupDownloadsState.Text = P "WYLACZONE"
        $script:controls.cleanupDownloadsState.ForeColor = $greenSoft
        $script:controls.cleanupDownloadsState.BackColor = $panelAlt
    }
})

$cleanupDownloadsHint = New-Object System.Windows.Forms.Label
$cleanupDownloadsHint.Text = P "Domyslnie wylaczone. Po zaznaczeniu czyszczenie obejmie tylko pliki z folderu Pobrane starsze niz 30 dni."
$cleanupDownloadsHint.Location = New-Object System.Drawing.Point(20, 222)
$cleanupDownloadsHint.Size = New-Object System.Drawing.Size(820, 34)
$cleanupDownloadsHint.ForeColor = $greenDim
$cleanupDownloadsHint.Font = New-Object System.Drawing.Font("Consolas", 9)
$tabPages[(P "Czyszczenie")].Controls.Add($cleanupDownloadsHint)

$appCatalog = @(
    [pscustomobject]@{ Name = "Google Chrome"; Id = "Google.Chrome" },
    [pscustomobject]@{ Name = "Mozilla Firefox"; Id = "Mozilla.Firefox" },
    [pscustomobject]@{ Name = "Total Commander"; Id = "Ghisler.TotalCommander" },
    [pscustomobject]@{ Name = "7-Zip"; Id = "7zip.7zip" },
    [pscustomobject]@{ Name = "VLC media player"; Id = "VideoLAN.VLC" },
    [pscustomobject]@{ Name = "Notepad++"; Id = "Notepad++.Notepad++" },
    [pscustomobject]@{ Name = "AnyDesk"; Id = "AnyDeskSoftwareGmbH.AnyDesk" },
    [pscustomobject]@{ Name = "TeamViewer"; Id = "TeamViewer.TeamViewer" }
)

$appsList = New-Object System.Windows.Forms.CheckedListBox
$appsList.Location = New-Object System.Drawing.Point(20, 64)
$appsList.Size = New-Object System.Drawing.Size(650, 200)
$appsList.BackColor = $panel
$appsList.ForeColor = $greenSoft
$appsList.BorderStyle = "FixedSingle"
$appsList.Font = New-Object System.Drawing.Font("Consolas", 10)
foreach ($app in $appCatalog) { [void]$appsList.Items.Add($app) }
$appsList.DisplayMember = "Name"
$tabPages[(P "Instalacja")].Controls.Add($appsList)
$script:controls.apps = $appsList

$appsHint = New-Object System.Windows.Forms.Label
$appsHint.Text = P "Zaznacz programy do automatycznej instalacji. Wymagany jest winget."
$appsHint.Location = New-Object System.Drawing.Point(700, 64)
$appsHint.Size = New-Object System.Drawing.Size(360, 48)
$appsHint.ForeColor = $greenSoft
$appsHint.Font = New-Object System.Drawing.Font("Consolas", 10)
$tabPages[(P "Instalacja")].Controls.Add($appsHint)

New-ActionButton $tabPages[(P "Instalacja")] (P "Instaluj zaznaczone programy") 700 134 {
    Invoke-UiAction (P "Trwa instalacja wybranych program%o%w...") {
        $selected = @()
        foreach ($item in $script:controls.apps.CheckedItems) { $selected += $item }
        Invoke-InstallSelectedApps -Apps $selected -Log $appendLog
    } (P "B%l%%a%d instalacji program%o%w.")
} $green $black $green

New-ActionButton $tabPages[(P "Instalacja")] (P "Zaznacz przegl%a%darki") 700 196 {
    for ($i = 0; $i -lt $script:controls.apps.Items.Count; $i++) {
        $name = $script:controls.apps.Items[$i].Name
        $script:controls.apps.SetItemChecked($i, ($name -eq "Google Chrome" -or $name -eq "Mozilla Firefox"))
    }
    $script:controls.result.Text = P "OPERACJA UDANA"
    $script:controls.result.ForeColor = $black
    $script:controls.result.BackColor = $green
    $script:controls.status.Text = P "Zaznaczono pakiet przegl%a%darek."
} $panel $green $border

New-ActionButton $tabPages[(P "Instalacja")] (P "Wyczy%s%%c% zaznaczenie") 700 258 {
    for ($i = 0; $i -lt $script:controls.apps.Items.Count; $i++) { $script:controls.apps.SetItemChecked($i, $false) }
    $script:controls.result.Text = P "OPERACJA UDANA"
    $script:controls.result.ForeColor = $black
    $script:controls.result.BackColor = $green
    $script:controls.status.Text = P "Wyczyszczono list%e% instalacji."
} $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Instalacja")] (P "Raport kategorii") 700 320 { Invoke-UiAction (P "Tworzenie raportu kategorii Instalacja...") { Invoke-CategoryReport -CategoryName (P "Instalacja") -Prefix "raport_instalacja" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panel $green $border

New-ActionButton $tabPages[(P "Sie%c%")] (P "Napraw sie%c% (winsock/ipconfig)") 20 74 { Invoke-UiAction (P "Trwa naprawa sieci...") { Invoke-NetworkRepair -Log $appendLog } (P "B%l%%a%d naprawy sieci.") } $green $black $green
New-ActionButton $tabPages[(P "Sie%c%")] (P "Restart us%l%ug sieciowych") 380 74 { Invoke-UiAction (P "Trwa restart us%l%ug...") { Invoke-RestartNetworkServices -Log $appendLog } (P "B%l%%a%d restartu us%l%ug.") } $panel $green $border
New-ActionButton $tabPages[(P "Sie%c%")] (P "Reset proxy") 740 74 { Invoke-UiAction (P "Trwa reset proxy...") { Invoke-ResetProxy -Log $appendLog } (P "B%l%%a%d resetu proxy.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Sie%c%")] (P "Reset zapory") 20 144 { Invoke-UiAction (P "Trwa reset zapory...") { Invoke-ResetFirewall -Log $appendLog } (P "B%l%%a%d resetu zapory.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Sie%c%")] (P "Raport profilu sieci") 380 144 { Invoke-UiAction (P "Tworzenie raportu profilu sieci...") { Invoke-NetworkProfileReport -Log $appendLog } (P "B%l%%a%d raportu profilu sieci.") } $panel $green $border
New-ActionButton $tabPages[(P "Sie%c%")] (P "Raport kategorii") 740 144 { Invoke-UiAction (P "Tworzenie raportu kategorii Sie%c%...") { Invoke-CategoryReport -CategoryName (P "Sie%c%") -Prefix "raport_siec" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panelAlt $greenSoft $border

$wifiNameLabel = New-Object System.Windows.Forms.Label
$wifiNameLabel.Text = P "SSID:"
$wifiNameLabel.Location = New-Object System.Drawing.Point(20, 246)
$wifiNameLabel.AutoSize = $true
$wifiNameLabel.ForeColor = $greenSoft
$wifiNameLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages["Wi-Fi"].Controls.Add($wifiNameLabel)

$wifiProfilesLabel = New-Object System.Windows.Forms.Label
$wifiProfilesLabel.Text = P "Zapisane profile:"
$wifiProfilesLabel.Location = New-Object System.Drawing.Point(20, 206)
$wifiProfilesLabel.AutoSize = $true
$wifiProfilesLabel.ForeColor = $greenSoft
$wifiProfilesLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages["Wi-Fi"].Controls.Add($wifiProfilesLabel)

$wifiProfilesList = New-Object System.Windows.Forms.ComboBox
$wifiProfilesList.Location = New-Object System.Drawing.Point(180, 202)
$wifiProfilesList.Size = New-Object System.Drawing.Size(360, 28)
$wifiProfilesList.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$wifiProfilesList.BackColor = $panel
$wifiProfilesList.ForeColor = $textStrong
$wifiProfilesList.Font = New-Object System.Drawing.Font("Consolas", 10)
$tabPages["Wi-Fi"].Controls.Add($wifiProfilesList)
$script:controls.wifiProfilesList = $wifiProfilesList

$wifiRefresh = New-Object System.Windows.Forms.Button
$wifiRefresh.Text = P "Odswiez liste"
$wifiRefresh.Size = New-Object System.Drawing.Size(150, 30)
$wifiRefresh.Location = New-Object System.Drawing.Point(560, 200)
$wifiRefresh.BackColor = $panel
$wifiRefresh.ForeColor = $green
$wifiRefresh.FlatStyle = "Flat"
$wifiRefresh.FlatAppearance.BorderColor = $border
$wifiRefresh.FlatAppearance.BorderSize = 1
$wifiRefresh.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
$wifiRefresh.Add_Click({
    Refresh-WifiProfileList -Log $appendLog
    $script:controls.result.Text = P "OPERACJA UDANA"
    $script:controls.result.ForeColor = $black
    $script:controls.result.BackColor = $green
    $script:controls.status.Text = P "Lista profili Wi-Fi zostala odswiezona."
})
$tabPages["Wi-Fi"].Controls.Add($wifiRefresh)

$wifiNameBox = New-Object System.Windows.Forms.TextBox
$wifiNameBox.Location = New-Object System.Drawing.Point(80, 242)
$wifiNameBox.Size = New-Object System.Drawing.Size(360, 26)
$wifiNameBox.BackColor = $panel
$wifiNameBox.ForeColor = $textStrong
$wifiNameBox.BorderStyle = "FixedSingle"
$wifiNameBox.Font = New-Object System.Drawing.Font("Consolas", 10)
$tabPages["Wi-Fi"].Controls.Add($wifiNameBox)
$script:controls.wifiProfileName = $wifiNameBox

$wifiProfilesList.Add_SelectedIndexChanged({
    if ($script:controls.wifiProfilesList.SelectedItem) {
        $script:controls.wifiProfileName.Text = $script:controls.wifiProfilesList.SelectedItem.ToString()
    }
})

New-ActionButton $tabPages["Wi-Fi"] (P "Pokaz zapisane SSID") 20 74 { Invoke-UiAction (P "Pobieranie profili Wi-Fi...") { Open-WifiProfiles -Log $appendLog } (P "B%l%%a%d odczytu profili Wi-Fi.") } $green $black $green
New-ActionButton $tabPages["Wi-Fi"] (P "Pokaz interfejs Wi-Fi") 380 74 { Invoke-UiAction (P "Pobieranie interfejsu Wi-Fi...") { Open-WifiInterfaces -Log $appendLog } (P "B%l%%a%d odczytu interfejsu Wi-Fi.") } $panel $green $border
New-ActionButton $tabPages["Wi-Fi"] (P "Raport Wi-Fi") 740 74 { Invoke-UiAction (P "Tworzenie raportu Wi-Fi...") { Invoke-WifiProfilesReport -Log $appendLog } (P "B%l%%a%d raportu Wi-Fi.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages["Wi-Fi"] (P "Szczegoly profilu") 20 144 { Invoke-UiAction (P "Pobieranie szczeg%o%l%o%w profilu Wi-Fi...") { Open-WifiProfileDetails -ProfileName $script:controls.wifiProfileName.Text -Log $appendLog } (P "B%l%%a%d odczytu profilu Wi-Fi.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages["Wi-Fi"] (P "Raport kategorii") 380 144 { Invoke-UiAction (P "Tworzenie raportu kategorii Wi-Fi...") { Invoke-CategoryReport -CategoryName "Wi-Fi" -Prefix "raport_wifi" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panel $green $border

New-ActionButton $tabPages["System"] "SFC + DISM" 20 74 { Invoke-UiAction (P "Trwa naprawa systemu...") { Invoke-SystemRepair -Log $appendLog } (P "B%l%%a%d naprawy systemu.") } $green $black $green
New-ActionButton $tabPages["System"] (P "Utw%o%rz punkt przywracania") 380 74 { Invoke-UiAction (P "Tworzenie punktu przywracania...") { Invoke-CreateRestorePoint -Log $appendLog } (P "B%l%%a%d punktu przywracania.") } $panel $green $border
New-ActionButton $tabPages["System"] (P "Napraw drukarki / Spooler") 740 74 { Invoke-UiAction (P "Trwa naprawa drukarek...") { Invoke-PrintersRepair -Log $appendLog } (P "B%l%%a%d naprawy drukarek.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages["System"] (P "Raport autostartu") 20 144 { Invoke-UiAction (P "Tworzenie raportu autostartu...") { Invoke-StartupOverview -Log $appendLog } (P "B%l%%a%d raportu autostartu.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages["System"] (P "Raport kategorii") 380 144 { Invoke-UiAction (P "Tworzenie raportu kategorii System...") { Invoke-CategoryReport -CategoryName "System" -Prefix "raport_system" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panel $green $border

New-ActionButton $tabPages["Windows Update"] (P "Otw%o%rz Windows Update") 20 74 { Invoke-UiAction (P "Otwieranie Windows Update...") { Open-WindowsUpdate -Log $appendLog } (P "B%l%%a%d otwierania Windows Update.") } $green $black $green
New-ActionButton $tabPages["Windows Update"] (P "Skanuj aktualizacje") 380 74 { Invoke-UiAction (P "Uruchamianie skanowania aktualizacji...") { Invoke-WindowsUpdateScan -Log $appendLog } (P "B%l%%a%d skanowania aktualizacji.") } $panel $green $border
New-ActionButton $tabPages["Windows Update"] (P "Raport Windows Update") 740 74 { Invoke-UiAction (P "Tworzenie raportu Windows Update...") { Invoke-WindowsUpdateReport -Log $appendLog } (P "B%l%%a%d raportu Windows Update.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages["Windows Update"] (P "Raport kategorii") 20 144 { Invoke-UiAction (P "Tworzenie raportu kategorii Windows Update...") { Invoke-CategoryReport -CategoryName "Windows Update" -Prefix "raport_windows_update" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panelAlt $greenSoft $border

New-ActionButton $tabPages[(P "Diagnostyka")] (P "Szybka diagnostyka") 20 74 { Invoke-UiAction (P "Tworzenie diagnostyki...") { Invoke-QuickDiagnostics -Log $appendLog } (P "B%l%%a%d diagnostyki.") } $green $black $green
New-ActionButton $tabPages[(P "Diagnostyka")] (P "Raport systemu") 380 74 { Invoke-UiAction (P "Tworzenie raportu systemu...") { Invoke-SystemReport -Log $appendLog } (P "B%l%%a%d raportu systemu.") } $panel $green $border
New-ActionButton $tabPages[(P "Diagnostyka")] (P "Raport profilu sieci") 740 74 { Invoke-UiAction (P "Tworzenie raportu profilu sieci...") { Invoke-NetworkProfileReport -Log $appendLog } (P "B%l%%a%d raportu profilu sieci.") } $panelAlt $greenSoft $border
New-ActionButton $tabPages[(P "Diagnostyka")] (P "Raport kategorii") 20 144 { Invoke-UiAction (P "Tworzenie raportu kategorii Diagnostyka...") { Invoke-CategoryReport -CategoryName (P "Diagnostyka") -Prefix "raport_diagnostyka" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zosta%l% zapisany.") } (P "B%l%%a%d raportu kategorii.") } $panelAlt $greenSoft $border

$searchPathLabel = New-Object System.Windows.Forms.Label
$searchPathLabel.Text = P "Sciezka startowa:"
$searchPathLabel.Location = New-Object System.Drawing.Point(20, 78)
$searchPathLabel.AutoSize = $true
$searchPathLabel.ForeColor = $greenSoft
$searchPathLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Szukaj")].Controls.Add($searchPathLabel)

$searchPathBox = New-Object System.Windows.Forms.TextBox
$searchPathBox.Location = New-Object System.Drawing.Point(170, 74)
$searchPathBox.Size = New-Object System.Drawing.Size(730, 26)
$searchPathBox.BackColor = $panel
$searchPathBox.ForeColor = $textStrong
$searchPathBox.BorderStyle = "FixedSingle"
$searchPathBox.Font = New-Object System.Drawing.Font("Consolas", 10)
$searchPathBox.Text = $env:USERPROFILE
$tabPages[(P "Szukaj")].Controls.Add($searchPathBox)
$script:controls.searchPath = $searchPathBox

$searchPatternLabel = New-Object System.Windows.Forms.Label
$searchPatternLabel.Text = P "Wzorzec / nazwa:"
$searchPatternLabel.Location = New-Object System.Drawing.Point(20, 124)
$searchPatternLabel.AutoSize = $true
$searchPatternLabel.ForeColor = $greenSoft
$searchPatternLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Szukaj")].Controls.Add($searchPatternLabel)

$searchPatternBox = New-Object System.Windows.Forms.TextBox
$searchPatternBox.Location = New-Object System.Drawing.Point(170, 120)
$searchPatternBox.Size = New-Object System.Drawing.Size(360, 26)
$searchPatternBox.BackColor = $panel
$searchPatternBox.ForeColor = $textStrong
$searchPatternBox.BorderStyle = "FixedSingle"
$searchPatternBox.Font = New-Object System.Drawing.Font("Consolas", 10)
$searchPatternBox.Text = "*.log"
$tabPages[(P "Szukaj")].Controls.Add($searchPatternBox)
$script:controls.searchPattern = $searchPatternBox

$searchModeLabel = New-Object System.Windows.Forms.Label
$searchModeLabel.Text = P "Tryb:"
$searchModeLabel.Location = New-Object System.Drawing.Point(560, 124)
$searchModeLabel.AutoSize = $true
$searchModeLabel.ForeColor = $greenSoft
$searchModeLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Szukaj")].Controls.Add($searchModeLabel)

$searchModeBox = New-Object System.Windows.Forms.ComboBox
$searchModeBox.Location = New-Object System.Drawing.Point(620, 120)
$searchModeBox.Size = New-Object System.Drawing.Size(180, 28)
$searchModeBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$searchModeBox.BackColor = $panel
$searchModeBox.ForeColor = $greenSoft
$searchModeBox.Font = New-Object System.Drawing.Font("Consolas", 10)
[void]$searchModeBox.Items.Add("Both")
[void]$searchModeBox.Items.Add("Files")
[void]$searchModeBox.Items.Add("Directories")
$searchModeBox.SelectedItem = "Both"
$tabPages[(P "Szukaj")].Controls.Add($searchModeBox)
$script:controls.searchMode = $searchModeBox

$searchRecurse = New-Object System.Windows.Forms.CheckBox
$searchRecurse.Text = P "Szukaj rekurencyjnie w podfolderach"
$searchRecurse.Location = New-Object System.Drawing.Point(20, 168)
$searchRecurse.Size = New-Object System.Drawing.Size(360, 28)
$searchRecurse.Checked = $true
$searchRecurse.BackColor = $panel
$searchRecurse.ForeColor = $greenSoft
$searchRecurse.FlatStyle = "Flat"
$searchRecurse.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$tabPages[(P "Szukaj")].Controls.Add($searchRecurse)
$script:controls.searchRecurse = $searchRecurse

$searchHint = New-Object System.Windows.Forms.Label
$searchHint.Text = P "Przyklady: *.log, *.pdf, faktura, backup. Bez gwiazdek wyszukiwany jest fragment nazwy."
$searchHint.Location = New-Object System.Drawing.Point(20, 204)
$searchHint.Size = New-Object System.Drawing.Size(860, 28)
$searchHint.ForeColor = $greenDim
$searchHint.Font = New-Object System.Drawing.Font("Consolas", 9)
$tabPages[(P "Szukaj")].Controls.Add($searchHint)

New-ActionButton $tabPages[(P "Szukaj")] (P "Szukaj plikow / folderow") 20 248 {
    Invoke-UiAction (P "Trwa wyszukiwanie plikow i folderow...") {
        Invoke-FileSearch -RootPath $script:controls.searchPath.Text -Pattern $script:controls.searchPattern.Text -Mode $script:controls.searchMode.SelectedItem.ToString() -Recurse $script:controls.searchRecurse.Checked -Log $appendLog
    } (P "Blad wyszukiwania.")
} $green $black $green

New-ActionButton $tabPages[(P "Szukaj")] (P "Uzyj katalogu domowego") 380 248 {
    $script:controls.searchPath.Text = $env:USERPROFILE
    $script:controls.result.Text = P "OPERACJA UDANA"
    $script:controls.result.ForeColor = $black
    $script:controls.result.BackColor = $green
    $script:controls.status.Text = P "Ustawiono katalog domowy jako sciezke startowa."
} $panel $green $border

New-ActionButton $tabPages[(P "Szukaj")] (P "Raport kategorii") 740 248 { Invoke-UiAction (P "Tworzenie raportu kategorii Szukaj...") { Invoke-CategoryReport -CategoryName (P "Szukaj") -Prefix "raport_szukaj" -Log $appendLog -SnapshotResultText (P "OPERACJA UDANA") -SnapshotStatusText (P "Raport kategorii zostal zapisany.") } (P "Blad raportu kategorii.") } $panelAlt $greenSoft $border

$logHead = New-Object System.Windows.Forms.Label
$logHead.Text = "> LOG OPERACJI"; $logHead.Location = New-Object System.Drawing.Point(24, 592); $logHead.AutoSize = $true; $logHead.ForeColor = $green; $logHead.Font = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($logHead)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(180, 596); $progress.Size = New-Object System.Drawing.Size(760, 16); $progress.Style = "Continuous"; $progress.Minimum = 0; $progress.Maximum = 100; $form.Controls.Add($progress); $script:controls.progress = $progress

$cancel = New-Object System.Windows.Forms.Button
$cancel.Text = P "Przerwij"; $cancel.Size = New-Object System.Drawing.Size(150, 32); $cancel.Location = New-Object System.Drawing.Point(964, 624)
$cancel.BackColor = $panelAlt; $cancel.ForeColor = $danger; $cancel.FlatStyle = "Flat"; $cancel.FlatAppearance.BorderColor = $danger; $cancel.FlatAppearance.BorderSize = 1; $cancel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$cancel.Enabled = $false
$cancel.Add_Click({
    if (-not $script:controls.isBusy) { return }
    $script:cancelRequested = $true
    $script:controls.status.Text = P "Zadano przerwanie operacji..."
    & $appendLog (P "Uzytkownik kliknal Przerwij. Trwa zatrzymywanie procesu...")
})
$form.Controls.Add($cancel); $script:controls.cancel = $cancel

$export = New-Object System.Windows.Forms.Button
$export.Text = P "Eksport logu"; $export.Size = New-Object System.Drawing.Size(150, 32); $export.Location = New-Object System.Drawing.Point(964, 584)
$export.BackColor = $panel; $export.ForeColor = $green; $export.FlatStyle = "Flat"; $export.FlatAppearance.BorderColor = $border; $export.FlatAppearance.BorderSize = 1; $export.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$export.Add_Click({ $r = Export-CurrentLog -Text $script:controls.log.Text -Log $appendLog; $script:controls.status.Text = $r.Message }); $form.Controls.Add($export); $script:controls.export = $export

$clear = New-Object System.Windows.Forms.Button
$clear.Text = P "Wyczy%s%%c% log"; $clear.Size = New-Object System.Drawing.Size(150, 32); $clear.Location = New-Object System.Drawing.Point(1138, 584)
$clear.BackColor = $panelAlt; $clear.ForeColor = $greenSoft; $clear.FlatStyle = "Flat"; $clear.FlatAppearance.BorderColor = $border; $clear.FlatAppearance.BorderSize = 1; $clear.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$clear.Add_Click({ $script:controls.log.Clear(); $script:controls.status.Text = (P "Log wyczyszczony.") }); $form.Controls.Add($clear); $script:controls.clear = $clear

$targetOs.Add_SelectedIndexChanged({
    $selected = Get-SelectedTargetOs
    $script:controls.status.Text = ((P "Wybrano profil systemu: {0}") -f $selected)
    $script:controls.result.Text = P "GOTOWE"
    $script:controls.result.ForeColor = $black
    $script:controls.result.BackColor = $green
    & $appendLog ((P "Profil systemu: {0}") -f $selected)
})

& $appendLog "DD&Systems started."
& $appendLog (P "Dost%e%pne modu%l%y: Czyszczenie, Instalacja, Sie%c%, Wi-Fi, System, Windows Update, Diagnostyka, Szukaj.")
& $appendLog ((P "Profil systemu: {0}") -f (Get-SelectedTargetOs))
& $appendLog (P "Tryb pracy: LIVE / zmiany w systemie sa wykonywane od razu.")
Refresh-WifiProfileList -Log $appendLog

[void]$form.ShowDialog()
