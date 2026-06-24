# Screenshot Sync

Auto-forward newly created screenshots (or any image files) from a **Windows** folder to a **Mac shared folder over SMB**, with automatic timestamp renaming.

> 🇯🇵 日本語版は [README.ja.md](README.ja.md) を参照してください。
> ⚠️ Before using, read [DISCLAIMER.md](DISCLAIMER.md).

---

## What this is

A small PowerShell script plus two `.bat` launchers that:

- Watch a Windows folder (default: `Pictures\スクリーンショット` or `Pictures\Screenshots`)
- Detect newly added image files (`.png` / `.jpg` / `.jpeg` / `.bmp` / `.gif`)
- Rename each file to `yyyy-MM-dd_HH-mm-ss.png` (with `_2`, `_3` suffixes for files created in the same second)
- Copy the result to a Mac shared folder via SMB (UNC path like `\\192.168.0.10\Desktop`)
- Optionally keep or delete the original on the Windows side

Setup is a one-time interactive dialog. After that, double-click the start `.bat` to run.

---

## Who this is for

Anyone who routinely takes screenshots on a Windows machine and reviews them on a Mac. Typical situations:

- A Windows app you use only on Windows (a game, a trading platform, a CAD/CAM tool, a legacy line-of-business app) where screenshots pile up in `Pictures\スクリーンショット` but the rest of your work lives on a Mac.
- A second machine being used as a capture box / kiosk / test rig, where you want output to land on your main Mac automatically.
- A Bootcamp / Parallels Windows install that doesn't share storage with the host cleanly.

It does not care what app produced the screenshots. Anything that drops PNG/JPG into the watched folder is fair game.

---

## Why this exists

Screenshots usually pile up in `Pictures\スクリーンショット` and never make it to the machine you actually review them on. Manually dragging them to a Mac share over SMB every day gets old. This script polls the source folder every 2 seconds and pushes new files across as they appear.

It's deliberately **not** a real-time `FileSystemWatcher` build, because that's unreliable on OneDrive-synced folders and network drives. Polling at 2 s is simple, robust, and good enough for capturing screenshots as they happen.

---

## What this is (and isn't)

- **A personal automation script**, shared as-is. Not a polished product.
- **Push direction is one-way**: Windows → Mac. It does not pull files back, sync deletions, or resolve conflicts.
- **Authentication is delegated to Windows.** If you can already browse `\\<MacIP>\Share` in Explorer without a password prompt, the script will work. Otherwise, save the SMB credentials in Windows Credential Manager first (`cmdkey /add:<MacIP> /user:<MacUser> /pass:<password>`).
- **LAN use only.** SMB-over-WAN is not in scope and is a bad idea anyway. Use a VPN if you must.
- **Source filtering is by file extension only.** It does not inspect file contents, OCR, or filter by aspect ratio.

---

## Requirements

| Side | Requirement |
|---|---|
| Windows | Windows 10 / 11, PowerShell 5+ (shipped by default). No extra modules. |
| Mac | macOS with **System Settings → General → Sharing → File Sharing** turned on. The target folder must be a configured SMB share. |
| Network | Same LAN. Both machines reachable by IP. Mac firewall must allow SMB (port 445). |

---

## Install

1. Download or clone this repo:
   ```bash
   git clone https://github.com/tkdesign-jp/screenshot-sync.git
   ```
2. Drop the folder anywhere on your Windows machine (e.g. `C:\Tools\screenshot-sync\`).
3. Confirm you can open `\\<MacIP>\<share>` in Windows Explorer without being prompted for a password. If you are prompted, save credentials first:
   ```cmd
   cmdkey /add:<MacIP> /user:<MacShortUserName> /pass:<password>
   ```

---

## Usage

### First run

Double-click `ScreenshotSync_Start.bat`.

The script walks you through two steps:

1. **Watch folder (Windows side)**
   - `A` — Pick via folder browser dialog
   - `B` — Type a full path manually
   - `C` — Use the default (`Pictures\スクリーンショット`, falls back to `Pictures\Screenshots`, then `Pictures` itself)
2. **Destination folder (Mac side)**
   - `A` — Network browser dialog
   - `B` — Type a UNC path like `\\192.168.0.10\Desktop` (recommended; the dialog is finicky over SMB)

Settings are saved to:

```
%APPDATA%\ScreenshotSync\config.json
```

After saving, the watcher starts immediately.

### Day-to-day

Just double-click `ScreenshotSync_Start.bat` whenever you want it running. Close the window (or `Ctrl+C`) to stop.

The terminal prints:

- `[DETECT]` when a new file appears
- `[OK]` when the copy succeeds, with the new filename
- `[HEARTBEAT]` once per minute so you can see it's still alive
- `[WARN]` / `[ERROR]` for write-lock timeouts or copy failures

### Changing settings

Double-click `ScreenshotSync_Reset.bat`. This deletes `config.json` and re-runs the first-run wizard.

---

## How it works (short version)

```
Windows folder  ── polled every 2s ──┐
                                     │
                              new file detected
                                     │
                              wait for write lock to release (up to 10s)
                                     │
                              rename → yyyy-MM-dd_HH-mm-ss.png
                                     │
                              Copy-Item to \\Mac\share
                                     │
                              optionally delete original
```

A few details worth knowing:

- Only files that appear **after** the script starts are processed. Pre-existing files in the watch folder are remembered at startup and ignored forever. This is deliberate — it means you can re-run the script on a folder full of old screenshots without re-uploading them.
- The script supports `.png` / `.jpg` / `.jpeg` / `.bmp` / `.gif`. Extension matching is case-insensitive (PowerShell default).
- If two files are created in the same second, the second one becomes `yyyy-MM-dd_HH-mm-ss_2.png`, then `_3`, etc.
- The output extension is always `.png` regardless of the source extension. (Easy to change in the script if you want to preserve the original extension.)

---

## Security notes

- **SMB credentials are not stored by this script.** They live wherever Windows usually stores them (Credential Manager). This is intentional — no plaintext password in `config.json`.
- `config.json` does contain the Mac's UNC path (so your internal IP). Keep it out of git; `.gitignore` already excludes it.
- The script does no integrity checking on the copy beyond what `Copy-Item` provides. If your network is flaky, run a checksum afterwards.

---

## Known limitations

- **Polling, not event-driven.** A burst of files appearing within 2 s of each other will all be picked up on the next tick, which is fine for screenshots but not designed for high throughput.
- **No retry / queue.** If the SMB destination is offline, the copy fails and the file is marked as known anyway. Restart the script to pick it up again.
- **Windows only on the source side.** It uses PowerShell, COM-based folder dialogs (`Shell.Application`), and Windows-native UNC paths.
- **Time format is hard-coded** to `yyyy-MM-dd_HH-mm-ss`. Edit the script if you want a different convention.

---

## License

[MIT](LICENSE) — do what you like, no warranty. See also [DISCLAIMER.md](DISCLAIMER.md).
