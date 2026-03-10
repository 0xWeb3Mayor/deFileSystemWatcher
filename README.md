# Video Organiser – FileSystemWatcher Automation

Automatically organises `.mkv` and `.mp4` files dropped into `C:\Users\hp\Downloads`
into categorised subfolders in real time, using a persistent background watcher.

---

## Folder Structure After Organisation

```
C:\Users\hp\Downloads\
├── Anime\
│   ├── Bocchi The Rock\
│   ├── Shingeki No Kyojin\
│   ├── Golden Kamuy\
│   ├── ... (one subfolder per series)
│   └── Anime Movies\          ← single-episode anime films
│
├── TV Series\
│   ├── Mr Robot\
│   │   ├── Season 01\
│   │   ├── Season 02\
│   │   └── ...
│   ├── Person Of Interest\
│   ├── The 100\
│   └── ... (one subfolder per show, with Season XX subfolders)
│
├── Movies\                    ← standalone films
├── Other Videos\              ← clips, tutorials, recordings, social media
└── Logs\
    └── watcher.log            ← real-time log of every move
```

---

## Files in This Folder

| File | Purpose |
|---|---|
| `Watch-Downloads.ps1` | **Main watcher** — persistent background process that monitors Downloads and moves files automatically |
| `Setup-Watcher.ps1` | **One-click setup** — registers the watcher as a Windows Task Scheduler logon task |
| `Organize-Videos.ps1` | **Batch organiser** — run manually to organise all existing files at once |
| `fix-literal.ps1` | **Bracket fix** — rescues files with `[square brackets]` in names that the batch script missed |
| `fix-brackets.ps1` | **Diagnostic** — lists any video files still sitting unorganised in Downloads root |

---

## How the Watcher Works

1. `Watch-Downloads.ps1` runs silently in the background using Windows `FileSystemWatcher`
2. When a new `.mkv` or `.mp4` file appears in Downloads root, it is detected immediately
3. The watcher **waits** until the download is fully complete:
   - Handles Chrome (`.crdownload` → `.mkv` rename), Firefox (`.part` → `.mkv`), and direct downloads
   - Polls every 3 seconds until the file is no longer write-locked and its size is stable
   - Hard timeout: 5 minutes (to avoid hanging on corrupted downloads)
4. Once ready, the file is **classified** by name pattern and **moved** to the correct subfolder

### Classification Rules

| Category | Detection Logic | Example |
|---|---|---|
| **Anime** | Filename starts with `AnimePahe_` | `AnimePahe_Shingeki_no_Kyojin_-_01_...mp4` → `Anime\Shingeki No Kyojin\` |
| **Anime Movie** | `AnimePahe_` prefix, only 1 episode found | `AnimePahe_Kimi_no_Na_wa._-_01_...mp4` → `Anime\Anime Movies\` |
| **TV Series** | Contains `SxxExx` or `sxxexx` pattern | `Mr.Robot.S01E01.mkv` → `TV Series\Mr Robot\Season 01\` |
| **Movie** | Keywords: `BluRay`, `WEBRip`, `WEB-DL`, `fzmovies`, `NKIRI`, `THENKIRI`, `NaijaPrey` | `Inception_2010_BluRay_720p.mkv` → `Movies\` |
| **Other** | Everything else | `tutorial-clip.mp4` → `Other Videos\` |

> **Note:** Files with `[square brackets]` in names (e.g. `[9jaRocks.Com]`) are handled
> correctly using PowerShell's `-LiteralPath` parameter.

---

## Setup & Usage

### First-Time Setup (run once)

Open PowerShell and run:

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Setup-Watcher.ps1"
```

This will:
- Register a Task Scheduler task named `WatchDownloads-VideoOrganiser`
- Start the watcher immediately (no reboot needed)
- Auto-start the watcher on every future Windows logon

### Verify It's Running

```powershell
Get-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser" | Select-Object State, LastRunTime
```

Expected: `State = Running`

### Watch the Live Log

```powershell
Get-Content "C:\Users\hp\Downloads\Logs\watcher.log" -Wait -Tail 20
```

Sample log output:
```
[2026-03-10 18:32:08] [INFO] === Watch-Downloads.ps1 started. Watching: C:\Users\hp\Downloads ===
[2026-03-10 18:32:08] [INFO] Watcher active. Ready for .mkv and .mp4 files...
[2026-03-10 18:45:12] [INFO] Detected: Foundation.s04e01.(NKIRI.COM).mkv
[2026-03-10 18:45:18] [INFO] MOVED [TV Series]  Foundation.s04e01.(NKIRI.COM).mkv  ->  C:\Users\hp\Downloads\TV Series\Foundation\Season 04\Foundation.s04e01.(NKIRI.COM).mkv
```

---

## Managing the Watcher

| Action | Command |
|---|---|
| **Stop** the watcher | `Stop-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser"` |
| **Start** the watcher | `Start-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser"` |
| **Remove** the task entirely | `Unregister-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser" -Confirm:$false` |
| **Re-run setup** (after editing scripts) | `powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Setup-Watcher.ps1"` |
| **Batch organise** existing files | `powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Organize-Videos.ps1" -Execute` |

---

## Manually Organising Existing Files (Batch Mode)

Use `Organize-Videos.ps1` to organise files already in Downloads in one shot.

**Dry run (preview only — no files moved):**
```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Organize-Videos.ps1"
```

**Execute (actually moves files):**
```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Organize-Videos.ps1" -Execute
```

---

## Troubleshooting

### A file wasn't moved automatically
1. Check the log: `Get-Content "C:\Users\hp\Downloads\Logs\watcher.log" -Tail 30`
2. Check the watcher is still running: `Get-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser" | Select State`
3. If stopped, restart it: `Start-ScheduledTask -TaskName "WatchDownloads-VideoOrganiser"`
4. As a fallback, run the batch organiser manually with `-Execute`

### Files with `[square brackets]` ended up in the wrong place
Run the bracket fix script:
```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\fix-literal.ps1"
```

### Check what files are still unorganised in Downloads root
```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\fix-brackets.ps1"
```

### The watcher keeps crashing
Task Scheduler is configured to auto-restart it up to 3 times. If it still fails,
check the log for `[ERROR]` entries and re-run setup:
```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\hp\Downloads\FileSystemWatcher\Setup-Watcher.ps1"
```

---

## Technical Notes

- The watcher uses `IncludeSubdirectories = $false` — it only watches the **root** of Downloads, not the organised subfolders. This prevents feedback loops when files are being moved.
- Both `Created` and `Renamed` events are monitored to cover all browser download patterns.
- The Task Scheduler task runs with `ExecutionTimeLimit = 0` (no time limit) so it never gets killed automatically.
- All file operations use `-LiteralPath` to correctly handle filenames containing `[`, `]`, `(`, `)` and other special characters.
