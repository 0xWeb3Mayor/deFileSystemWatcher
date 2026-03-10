# Watch-Downloads.ps1
# Real-time watcher: organises .mkv/.mp4 files as they land in Downloads.
# Run persistently via Task Scheduler logon trigger (Setup-Watcher.ps1).

$DownloadsPath   = "C:\Users\hp\Downloads"
$LogFile         = "C:\Users\hp\Downloads\Logs\watcher.log"
$StabilityWait   = 3
$StabilityPasses = 2
$MaxWaitSeconds  = 300
$TempExtensions  = @('.crdownload', '.part', '.tmp', '.download', '.partial')

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $ts   = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] [$Level] $Message"
    try { Add-Content -LiteralPath $LogFile -Value $line -Encoding UTF8 -ErrorAction Stop } catch {}
    Write-Host $line
}

function Wait-FileReady {
    param([string]$FilePath)
    $elapsed = 0; $stableCount = 0; $lastSize = -1
    while ($elapsed -lt $MaxWaitSeconds) {
        Start-Sleep -Seconds $StabilityWait
        $elapsed += $StabilityWait
        if (-not (Test-Path -LiteralPath $FilePath)) {
            Write-Log "File gone (browser renamed it): $FilePath" "WARN"
            return $false
        }
        try {
            $stream = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
            $stream.Close(); $stream.Dispose()
            $currentSize = (Get-Item -LiteralPath $FilePath).Length
            if ($currentSize -eq $lastSize) {
                $stableCount++
                if ($stableCount -ge $StabilityPasses) { return $true }
            } else { $stableCount = 0; $lastSize = $currentSize }
        } catch { $stableCount = 0; $lastSize = -1 }
    }
    Write-Log "Timeout waiting for: $FilePath" "WARN"
    return $false
}

function Clean-Name([string]$raw) {
    $words = ($raw -replace "_", " ").Split(" ") |
        ForEach-Object { if ($_.Length -gt 0) { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() } }
    return ($words -join " ").Trim()
}

function Test-IsAlreadyOrganised([string]$FilePath) {
    return ($FilePath -like "*\Anime\*" -or $FilePath -like "*\TV Series\*" -or
            $FilePath -like "*\Movies\*" -or $FilePath -like "*\Other Videos\*")
}

function Invoke-ClassifyAndMove {
    param([System.IO.FileInfo]$FileObj)
    $animeRoot = Join-Path $DownloadsPath "Anime"
    $tvRoot    = Join-Path $DownloadsPath "TV Series"
    $movRoot   = Join-Path $DownloadsPath "Movies"
    $otherRoot = Join-Path $DownloadsPath "Other Videos"
    $n = $FileObj.BaseName; $dest = $null; $cat = ""

    if ($n -match "^AnimePahe_(.+?)_-_\d+") {
        $key = $Matches[1]; $seriesName = Clean-Name $key
        $sibCount = @(Get-ChildItem -Path $DownloadsPath -File |
            Where-Object { $_.BaseName -match ("^AnimePahe_" + [regex]::Escape($key) + "_-_\d+") }).Count
        if ($sibCount -le 1) { $dest = Join-Path $animeRoot "Anime Movies"; $cat = "Anime Movie" }
        else { $dest = Join-Path $animeRoot $seriesName; $cat = "Anime" }
    }
    elseif ($n -match "[Ss](\d{1,2})[Ee]\d{1,2}") {
        $season = [int]$Matches[1]; $sf = "Season {0:D2}" -f $season; $sn = ""
        if      ($n -match "^(.+?)[. _](?:19|20)\d{2}[. _][Ss]\d") { $sn = $Matches[1] }
        elseif  ($n -match "^(.+?)[. _][Ss]\d{1,2}[Ee]\d{1,2}")     { $sn = $Matches[1] }
        elseif  ($n -match "^(.+?)\s*-\s*[Ss]\d{1,2}[Ee]\d{1,2}")   { $sn = $Matches[1] }
        $sn = (($sn -replace "[._]", " ").Trim() -replace "\s+(19|20)\d{2}\s*$", "").Trim()
        $words2 = $sn.Split(" ") | ForEach-Object { if ($_.Length -gt 0) { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() } }
        $sn = ($words2 -join " ").Trim()
        $dest = Join-Path $tvRoot (Join-Path $sn $sf); $cat = "TV Series"
    }
    elseif ($n -match "fzmovies|BluRay|NaijaPrey|NKIRI|THENKIRI|WEBRip|WEB-DL") {
        $dest = $movRoot; $cat = "Movie"
    }
    else { $dest = $otherRoot; $cat = "Other" }

    if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
    $target = Join-Path $dest $FileObj.Name
    if (Test-Path -LiteralPath $target) {
        $base = [System.IO.Path]::GetFileNameWithoutExtension($FileObj.Name)
        $ext  = [System.IO.Path]::GetExtension($FileObj.Name); $i = 1
        while (Test-Path -LiteralPath $target) { $target = Join-Path $dest "${base}_dup${i}${ext}"; $i++ }
    }
    try {
        Move-Item -LiteralPath $FileObj.FullName -Destination $target -Force
        Write-Log "MOVED [$cat]  $($FileObj.Name)  ->  $target"
    } catch { Write-Log "ERROR moving $($FileObj.Name): $_" "ERROR" }
}

$onFileEvent = {
    $fullPath = $Event.SourceEventArgs.FullPath
    $name     = [System.IO.Path]::GetFileName($fullPath)
    $ext      = [System.IO.Path]::GetExtension($name).ToLower()
    if ($TempExtensions -contains $ext)      { return }
    if ($ext -notin @('.mkv', '.mp4'))       { return }
    if (Test-IsAlreadyOrganised $fullPath)   { return }
    Write-Log "Detected: $name"
    if (-not (Wait-FileReady -FilePath $fullPath)) { return }
    if (-not (Test-Path -LiteralPath $fullPath)) {
        Write-Log "File gone after wait: $fullPath" "WARN"; return
    }
    Invoke-ClassifyAndMove -FileObj (Get-Item -LiteralPath $fullPath)
}

$logDir = Split-Path $LogFile -Parent
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

Write-Log "=== Watch-Downloads.ps1 started. Watching: $DownloadsPath ==="

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $DownloadsPath
$watcher.Filter = "*.*"
$watcher.IncludeSubdirectories = $false
$watcher.NotifyFilter = ([System.IO.NotifyFilters]::FileName -bor [System.IO.NotifyFilters]::LastWrite)

Register-ObjectEvent -InputObject $watcher -EventName "Created" -SourceIdentifier "FSW_Created" -Action $onFileEvent | Out-Null
Register-ObjectEvent -InputObject $watcher -EventName "Renamed" -SourceIdentifier "FSW_Renamed" -Action $onFileEvent | Out-Null

$watcher.EnableRaisingEvents = $true
Write-Log "Watcher active. Ready for .mkv and .mp4 files..."

try {
    while ($true) { Start-Sleep -Seconds 10 }
} finally {
    Unregister-Event -SourceIdentifier "FSW_Created" -ErrorAction SilentlyContinue
    Unregister-Event -SourceIdentifier "FSW_Renamed" -ErrorAction SilentlyContinue
    $watcher.EnableRaisingEvents = $false
    $watcher.Dispose()
    Write-Log "=== Watcher stopped ==="
}
