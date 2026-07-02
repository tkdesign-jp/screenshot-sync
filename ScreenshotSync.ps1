# ============================================================
#  ScreenshotSync.ps1
#  Windows の任意フォルダ → Mac (SMB) へ自動転送
#  - 新規ファイル検知
#  - 日付時刻でリネーム
#  - SMB 経由で Mac 共有へコピー
# ============================================================
#
# 使い方:
#   通常起動    : ScreenshotSync_Start.bat をダブルクリック
#   設定リセット: ScreenshotSync_Reset.bat をダブルクリック
#                 (初回ダイアログが再表示される)
#
# 設定ファイル:
#   %APPDATA%\ScreenshotSync\config.json
#
# ============================================================

param(
    [switch]$Reset,
    [switch]$KeepOriginal = $true  # 元ファイル保持(デフォルトON)
)

# UTF-8 出力設定(日本語対応)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ============================================================
# 設定ファイル管理
# ============================================================
$configDir  = "$env:APPDATA\ScreenshotSync"
$configPath = "$configDir\config.json"

# Reset フラグで設定削除
if ($Reset -and (Test-Path $configPath)) {
    Remove-Item $configPath -Force
    Write-Host "[INFO] 設定をリセットしました" -ForegroundColor Yellow
}

# ============================================================
# 初回起動: ダイアログでMac転送先フォルダ選択
# ============================================================
if (-not (Test-Path $configPath)) {
    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " 初回設定" -ForegroundColor Cyan
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host ""

    # ===============================================================
    # STEP 1: 監視先フォルダ(Windows側、スクショ保存先)を選択
    # ===============================================================
    Write-Host "--- STEP 1/2: 監視先フォルダ (Windows側) ---" -ForegroundColor Cyan
    Write-Host ""

    # デフォルト推奨パス(よくあるスクショ保存先)
    $defaultPics    = [Environment]::GetFolderPath("MyPictures")
    $defaultScrShot = Join-Path $defaultPics "スクリーンショット"
    $defaultScrEN   = Join-Path $defaultPics "Screenshots"

    Write-Host "よく使われる保存先:"
    if (Test-Path $defaultScrShot) {
        Write-Host "  $defaultScrShot  ← デフォルト推奨" -ForegroundColor Green
    }
    if (Test-Path $defaultScrEN) {
        Write-Host "  $defaultScrEN" -ForegroundColor Green
    }
    Write-Host "  $defaultPics  (ピクチャトップ)"
    Write-Host ""
    Write-Host "選択方法:"
    Write-Host "  [A] ダイアログでフォルダ選択"
    Write-Host "  [B] パス直接入力"
    Write-Host "  [C] デフォルト推奨を使う (スクリーンショットサブフォルダ)"
    Write-Host ""
    $watchMethod = Read-Host "A / B / C を入力 (デフォルト: C)"
    if ([string]::IsNullOrWhiteSpace($watchMethod)) { $watchMethod = "C" }
    $watchMethod = $watchMethod.ToUpper()

    $watchPath = $null

    if ($watchMethod -eq "C") {
        # 自動でデフォルト選択
        if (Test-Path $defaultScrShot) {
            $watchPath = $defaultScrShot
        } elseif (Test-Path $defaultScrEN) {
            $watchPath = $defaultScrEN
        } else {
            $watchPath = $defaultPics
        }
        Write-Host "[INFO] 監視先: $watchPath (デフォルト)" -ForegroundColor Green
    } elseif ($watchMethod -eq "B") {
        Write-Host ""
        Write-Host "監視先のフルパスを入力してください"
        Write-Host "例: C:\Users\<ユーザー名>\OneDrive\画像\スクリーンショット"
        Write-Host ""
        $watchPath = Read-Host "パス"
        $watchPath = $watchPath.Trim()
        if ([string]::IsNullOrWhiteSpace($watchPath)) {
            Write-Host "[CANCEL] パスが空でした" -ForegroundColor Red
            Read-Host "Enter で終了"
            exit
        }
    } else {
        Write-Host ""
        Write-Host "ダイアログで監視先フォルダを選択してください..."
        Start-Sleep -Seconds 1

        $shell = New-Object -ComObject Shell.Application
        $watchObj = $shell.BrowseForFolder(0,
            "監視先フォルダを選択 (スクショの保存先)",
            0xC0,
            0x11)

        if ($watchObj -eq $null) {
            Write-Host "[CANCEL] 監視先が選択されませんでした" -ForegroundColor Red
            Read-Host "Enter で終了"
            exit
        }
        $watchPath = $watchObj.Self.Path
    }

    # 監視先 アクセス確認
    Write-Host ""
    Write-Host "監視先: $watchPath"
    if (-not (Test-Path $watchPath)) {
        Write-Host "[ERROR] 監視先にアクセスできません" -ForegroundColor Red
        Read-Host "Enter で終了"
        exit
    }
    Write-Host "[OK] 監視先確認" -ForegroundColor Green
    Write-Host ""

    # ===============================================================
    # STEP 2: 転送先フォルダ(Mac側)を選択
    # ===============================================================
    Write-Host "--- STEP 2/2: 転送先フォルダ (Mac側) ---" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "事前準備:" -ForegroundColor Yellow
    Write-Host " 1. Mac で [システム設定 → 一般 → 共有 → ファイル共有] を ON"
    Write-Host " 2. エクスプローラのアドレス欄に \\<MacのIP> を入力してアクセス確認"
    Write-Host "    (例: \\192.168.0.10)"
    Write-Host ""
    Write-Host "選択方法:"
    Write-Host "  [A] ネットワーク参照ダイアログ"
    Write-Host "  [B] UNCパス直接入力 (例: \\192.168.0.10\Desktop)"
    Write-Host ""
    $destMethod = Read-Host "A または B を入力 (デフォルト: B)"
    if ([string]::IsNullOrWhiteSpace($destMethod)) { $destMethod = "B" }
    $destMethod = $destMethod.ToUpper()

    $destPath = $null

    if ($destMethod -eq "B") {
        Write-Host ""
        Write-Host "Mac共有フォルダのUNCパスを入力してください"
        Write-Host "例1: \\192.168.0.10\Desktop"
        Write-Host "例2: \\MyMac\Screenshots"
        Write-Host ""
        $destPath = Read-Host "パス"
        $destPath = $destPath.Trim()
        if ([string]::IsNullOrWhiteSpace($destPath)) {
            Write-Host "[CANCEL] パスが空でした" -ForegroundColor Red
            Read-Host "Enter で終了"
            exit
        }
    } else {
        Write-Host ""
        Write-Host "ダイアログでフォルダを選択してください..."
        Start-Sleep -Seconds 1

        $shell = New-Object -ComObject Shell.Application
        $folderObj = $shell.BrowseForFolder(0,
            "Mac側の転送先フォルダを選択 (ネットワーク全体も選べます)",
            0xC0,
            0x11)

        if ($folderObj -eq $null) {
            Write-Host "[CANCEL] フォルダ選択がキャンセルされました" -ForegroundColor Red
            Write-Host "次回は B (UNCパス直接入力) を試してみてください"
            Read-Host "Enter で終了"
            exit
        }
        $destPath = $folderObj.Self.Path
    }

    # 転送先 アクセス確認
    Write-Host ""
    Write-Host "転送先: $destPath"
    if (-not (Test-Path $destPath)) {
        Write-Host "[ERROR] 転送先にアクセスできません: $destPath" -ForegroundColor Red
        Write-Host "  - Mac の電源/Wi-Fi/ファイル共有設定を確認"
        Write-Host "  - Windows のエクスプローラで \\MacのIP にアクセスできるか確認"
        Read-Host "Enter で終了"
        exit
    }
    Write-Host "[OK] 転送先確認" -ForegroundColor Green
    Write-Host ""

    # ===============================================================
    # 設定保存
    # ===============================================================
    if (-not (Test-Path $configDir)) {
        New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    }
    $config = [PSCustomObject]@{
        WatchPath    = $watchPath
        DestPath     = $destPath
        KeepOriginal = [bool]$KeepOriginal
        CreatedAt    = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    }
    $config | ConvertTo-Json | Out-File $configPath -Encoding UTF8

    Write-Host ""
    Write-Host "[OK] 設定を保存しました:" -ForegroundColor Green
    Write-Host "     監視先:   $watchPath"
    Write-Host "     転送先:   $destPath"
    Write-Host ""
}

# ============================================================
# 設定読み込み
# ============================================================
$config = Get-Content $configPath -Encoding UTF8 | ConvertFrom-Json
$watchPath    = $config.WatchPath
$script:destPath     = $config.DestPath
$script:keepOriginal = $config.KeepOriginal
# コマンドラインで -KeepOriginal / -KeepOriginal:$false が明示された場合は
# config.json の値より優先する(未指定なら config の値を使う)
if ($PSBoundParameters.ContainsKey('KeepOriginal')) {
    $script:keepOriginal = [bool]$KeepOriginal
}
# 短縮ローカル変数(Test-Path 等で使う)
$destPath     = $script:destPath
$keepOriginal = $script:keepOriginal

# ============================================================
# 起動時チェック
# ============================================================
if (-not (Test-Path $watchPath)) {
    Write-Host "[ERROR] 監視先フォルダが見つかりません: $watchPath" -ForegroundColor Red
    Write-Host "Enterキーで終了"
    Read-Host
    exit
}
if (-not (Test-Path $destPath)) {
    Write-Host "[ERROR] 転送先フォルダにアクセスできません: $destPath" -ForegroundColor Red
    Write-Host "Macの電源状態とファイル共有設定を確認してください"
    Write-Host "設定を変更するには ScreenshotSync_Reset.bat を実行"
    Write-Host "Enterキーで終了"
    Read-Host
    exit
}

# ============================================================
# 起動ログ
# ============================================================
Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host " Screenshot Sync 稼働中" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  監視先     : $watchPath"
Write-Host "  転送先     : $destPath"
Write-Host "  元ファイル : $(if($keepOriginal){'保持'}else{'削除'})"
Write-Host "  リネーム   : yyyy-MM-dd_HH-mm-ss.<元の拡張子>"
Write-Host ""
Write-Host "  終了するには Ctrl+C または このウィンドウを閉じる"
Write-Host "  設定変更は ScreenshotSync_Reset.bat を実行"
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""

# ============================================================
# ファイル処理サブルーチン
# ============================================================
function Copy-NewFile {
    param([string]$srcFile, [string]$srcName)

    Start-Sleep -Milliseconds 500  # 書き込み開始待ち

    # ファイル書き込み完了待ち(最大10秒)
    $maxWait = 20
    $waited  = 0
    while ($waited -lt $maxWait) {
        try {
            $stream = [System.IO.File]::Open($srcFile, 'Open', 'Read', 'None')
            $stream.Close()
            break
        } catch {
            Start-Sleep -Milliseconds 500
            $waited++
        }
    }
    if ($waited -ge $maxWait) {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] [WARN] 書き込み待ちタイムアウト: $srcName" -ForegroundColor Yellow
        return
    }

    # リネーム(日付時刻ベース、元ファイルの拡張子を保持)
    $srcExt    = [System.IO.Path]::GetExtension($srcFile).ToLower()
    $timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
    $newName   = "$timestamp$srcExt"
    $destFile  = Join-Path $script:destPath $newName

    # 同一秒に複数ファイルできた場合の連番対応
    $counter = 2
    while (Test-Path $destFile) {
        $newName  = "${timestamp}_$counter$srcExt"
        $destFile = Join-Path $script:destPath $newName
        $counter++
    }

    # 転送実行
    try {
        Copy-Item -Path $srcFile -Destination $destFile -Force -ErrorAction Stop
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] [OK] $srcName -> $newName" -ForegroundColor Green

        # 元ファイル削除(設定による)
        if (-not $script:keepOriginal) {
            Remove-Item -Path $srcFile -Force -ErrorAction Stop
            Write-Host "                       元ファイル削除済み" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] [ERROR] 転送失敗: $_" -ForegroundColor Red
    }
}

# ============================================================
# ポーリング方式の監視ループ
# (OneDrive・ネットワーク・ローカルすべてに対応)
# ============================================================

# 監視対象の拡張子
$extensions = @("*.png", "*.jpg", "*.jpeg", "*.bmp", "*.gif")

# 起動時に既存ファイルを記録(これら以前のファイルは無視)
$knownFiles = @{}
foreach ($ext in $extensions) {
    Get-ChildItem -Path $watchPath -Filter $ext -ErrorAction SilentlyContinue | ForEach-Object {
        $knownFiles[$_.FullName] = $_.LastWriteTime
    }
}

Write-Host "[INFO] 起動時の既存ファイル数: $($knownFiles.Count)" -ForegroundColor Cyan
Write-Host "[INFO] これ以降に追加されたファイルだけを処理します" -ForegroundColor Cyan
Write-Host "[INFO] ポーリング間隔: 2秒 (OneDrive・ネットワーク対応モード)" -ForegroundColor Cyan
Write-Host ""

# ポーリングループ
$pollInterval = 2  # 秒
$tickCount = 0

try {
    while ($true) {
        Start-Sleep -Seconds $pollInterval
        $tickCount++

        # 1分に1回 ハートビート表示(動作確認用)
        if ($tickCount % 30 -eq 0) {
            Write-Host "[$(Get-Date -Format 'HH:mm:ss')] [HEARTBEAT] 監視中... 既知ファイル数: $($knownFiles.Count)" -ForegroundColor DarkGray
        }

        # 5分に1回 既知リストの掃除(削除済みファイルのエントリを除去)
        # → 長時間稼働でも $knownFiles が無限に増えないようにする
        if ($tickCount % 150 -eq 0) {
            $gone = @($knownFiles.Keys | Where-Object { -not (Test-Path $_) })
            foreach ($key in $gone) { $knownFiles.Remove($key) }
        }

        # フォルダ内をスキャン
        foreach ($ext in $extensions) {
            $currentFiles = Get-ChildItem -Path $watchPath -Filter $ext -ErrorAction SilentlyContinue
            foreach ($file in $currentFiles) {
                if (-not $knownFiles.ContainsKey($file.FullName)) {
                    # 新規ファイル発見!
                    Write-Host "[$(Get-Date -Format 'HH:mm:ss')] [DETECT] 新規ファイル検知: $($file.Name)" -ForegroundColor Yellow
                    Copy-NewFile -srcFile $file.FullName -srcName $file.Name
                    $knownFiles[$file.FullName] = $file.LastWriteTime
                }
            }
        }
    }
} finally {
    Write-Host ""
    Write-Host "[INFO] 監視を停止しました" -ForegroundColor Yellow
}
