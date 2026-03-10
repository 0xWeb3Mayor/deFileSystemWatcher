param(
    [string]$SourcePath = "C:\Users\hp\Downloads",
    [string]$DestPath   = "C:\Users\hp\Downloads",
    [switch]$Execute
)
$WhatIf = -not $Execute
$animeRoot  = Join-Path $DestPath "Anime"
$tvRoot     = Join-Path $DestPath "TV Series"
$movRoot    = Join-Path $DestPath "Movies"
$otherRoot  = Join-Path $DestPath "Other Videos"

# Skip files already inside our organised folders
$allVideos = Get-ChildItem -Path $SourcePath -Recurse -Include "*.mkv","*.mp4" | Where-Object {
    $p = $_.FullName
    -not ($p -like "*\Anime\*" -or $p -like "*\TV Series\*" -or $p -like "*\Movies\*" -or $p -like "*\Other Videos\*")
}

# Pre-count AnimePahe episodes per series (single-ep = anime movie)
$animeEpCount = @{}
foreach ($f in $allVideos) {
    if ($f.BaseName -match "^AnimePahe_(.+?)_-_\d+") {
        $key = $Matches[1]
        $animeEpCount[$key] = ($animeEpCount[$key] -as [int]) + 1
    }
}

function Clean-Name([string]$raw) {
    $words = ($raw -replace "_"," ").Split(" ") |
        ForEach-Object { if ($_.Length -gt 0) { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() } }
    return ($words -join " ").Trim()
}

$stats   = @{Anime=0;TVSeries=0;Movies=0;Other=0}
$actions = [System.Collections.Generic.List[PSCustomObject]]::new()

foreach ($file in $allVideos) {
    $n = $file.BaseName; $dest = $null; $cat = ""

    # 1. ANIME (AnimePahe prefix)
    if ($n -match "^AnimePahe_(.+?)_-_\d+") {
        $key = $Matches[1]; $seriesName = Clean-Name $key
        if ($animeEpCount[$key] -le 1) { $dest = Join-Path $animeRoot "Anime Movies"; $cat = "Anime Movie" }
        else { $dest = Join-Path $animeRoot $seriesName; $cat = "Anime" }
        $stats.Anime++
    }
    # 2. TV SERIES (SxxExx pattern)
    elseif ($n -match "[Ss](\d{1,2})[Ee]\d{1,2}") {
        $season = [int]$Matches[1]; $sf = "Season {0:D2}" -f $season; $sn = ""
        if      ($n -match "^(.+?)[. _](?:19|20)\d{2}[. _][Ss]\d")    { $sn = $Matches[1] }
        elseif  ($n -match "^(.+?)[. _][Ss]\d{1,2}[Ee]\d{1,2}")        { $sn = $Matches[1] }
        elseif  ($n -match "^(.+?)\s*-\s*[Ss]\d{1,2}[Ee]\d{1,2}")      { $sn = $Matches[1] }
        $sn = (($sn -replace "[._]"," ").Trim() -replace "\s+(19|20)\d{2}\s*$","").Trim()
        $words2 = $sn.Split(" ") | ForEach-Object { if ($_.Length -gt 0) { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() } }
        $sn = ($words2 -join " ").Trim()
        $dest = Join-Path $tvRoot (Join-Path $sn $sf); $cat = "TV Series"; $stats.TVSeries++
    }
    # 3. MOVIES
    elseif ($n -match "fzmovies|BluRay|NaijaPrey|NKIRI|THENKIRI|WEBRip|WEB-DL") {
        $dest = $movRoot; $cat = "Movie"; $stats.Movies++
    }
    # 4. OTHER
    else { $dest = $otherRoot; $cat = "Other"; $stats.Other++ }

    if ($dest) { $actions.Add([PSCustomObject]@{File=$file.Name;Source=$file.FullName;Destination=$dest;Category=$cat}) }
}

if ($WhatIf) {
    Write-Host "`n===  DRY RUN  - NO FILES MOVED  ===" -ForegroundColor Yellow
    foreach ($catName in @("Anime","Anime Movie","TV Series","Movie","Other")) {
        $group = $actions | Where-Object { $_.Category -eq $catName } | Select-Object -First 5
        if ($group) {
            Write-Host "`n-- $catName --" -ForegroundColor Cyan
            foreach ($a in $group) {
                $rel = $a.Destination.Replace($DestPath,"")
                Write-Host "  $($a.File)"
                Write-Host "    -> .$rel" -ForegroundColor Green
            }
        }
    }
    Write-Host "`n=== TOTALS ===" -ForegroundColor Yellow
    Write-Host "  Anime     : $($stats.Anime)"
    Write-Host "  TV Series : $($stats.TVSeries)"
    Write-Host "  Movies    : $($stats.Movies)"
    Write-Host "  Other     : $($stats.Other)"
    Write-Host "  TOTAL     : $($actions.Count)" -ForegroundColor White
} else {
    $moved=0; $errors=0
    foreach ($a in $actions) {
        try {
            if (-not (Test-Path $a.Destination)) { New-Item -ItemType Directory -Path $a.Destination -Force | Out-Null }
            $target = Join-Path $a.Destination $a.File
            if (Test-Path $target) {
                $base=[System.IO.Path]::GetFileNameWithoutExtension($a.File)
                $ext=[System.IO.Path]::GetExtension($a.File); $i=1
                while (Test-Path $target) { $target=Join-Path $a.Destination "${base}_dup${i}${ext}"; $i++ }
            }
            Move-Item -LiteralPath $a.Source -Destination $target -Force
            $moved++; Write-Host "OK  $($a.File)" -ForegroundColor Green
        } catch { $errors++; Write-Host "ERR $($a.File): $_" -ForegroundColor Red }
    }
    Write-Host "`n=== DONE: Moved $moved files, $errors errors ===" -ForegroundColor Yellow
}
