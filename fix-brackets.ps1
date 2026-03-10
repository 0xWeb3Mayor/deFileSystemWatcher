# Find all video files still in root Downloads (bracket filenames missed by Move-Item -Path)
$root = "C:\Users\hp\Downloads"
$stuck = Get-ChildItem -Path $root -Recurse -Filter "*.mkv" | Where-Object { $_.DirectoryName -eq $root }
$stuck += Get-ChildItem -Path $root -Recurse -Filter "*.mp4" | Where-Object { $_.DirectoryName -eq $root }

Write-Host "Files still in root Downloads: $($stuck.Count)"
$stuck | ForEach-Object { Write-Host "  $($_.Name)" }
