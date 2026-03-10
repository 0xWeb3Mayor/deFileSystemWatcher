# Fix: Move files with [square brackets] in names using -LiteralPath
$root   = "C:\Users\hp\Downloads"
$tvRoot = Join-Path $root "TV Series"
$movRoot= Join-Path $root "Movies"

$stuck = @()
$stuck += Get-ChildItem -Path $root -Recurse -Filter "*.mkv" | Where-Object { $_.DirectoryName -eq $root }
$stuck += Get-ChildItem -Path $root -Recurse -Filter "*.mp4" | Where-Object { $_.DirectoryName -eq $root }

$moved = 0; $errors = 0

foreach ($file in $stuck) {
    $n = $file.BaseName
    $dest = $null

    # TV SERIES (SxxExx pattern)
    if ($n -match "[Ss](\d{1,2})[Ee]\d{1,2}") {
        $season = [int]$Matches[1]; $sf = "Season {0:D2}" -f $season; $sn = ""
        if      ($n -match "^(.+?)[. _](?:19|20)\d{2}[. _][Ss]\d")    { $sn = $Matches[1] }
        elseif  ($n -match "^(.+?)[. _][Ss]\d{1,2}[Ee]\d{1,2}")        { $sn = $Matches[1] }
        $sn = (($sn -replace "[._]"," ").Trim() -replace "\s+(19|20)\d{2}\s*$","").Trim()
        $words = $sn.Split(" ") | ForEach-Object { if ($_.Length -gt 0) { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() } }
        $dest = Join-Path $tvRoot (Join-Path ($words -join " ").Trim() $sf)
    }
    # MOVIES
    elseif ($n -match "NaijaPrey|fzmovies|BluRay|NKIRI|THENKIRI|WEBRip|WEB-DL") {
        $dest = $movRoot
    }

    if ($dest) {
        try {
            if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            $target = Join-Path $dest $file.Name
            if (Test-Path -LiteralPath $target) {
                $base=[System.IO.Path]::GetFileNameWithoutExtension($file.Name)
                $ext=[System.IO.Path]::GetExtension($file.Name); $i=1
                while (Test-Path -LiteralPath $target) { $target=Join-Path $dest "${base}_dup${i}${ext}"; $i++ }
            }
            Move-Item -LiteralPath $file.FullName -Destination $target -Force
            $moved++
            Write-Host "OK  $($file.Name) -> $dest"
        } catch {
            $errors++
            Write-Host "ERR $($file.Name): $_"
        }
    }
}

Write-Host "`n=== DONE: Moved $moved, Errors $errors ==="
