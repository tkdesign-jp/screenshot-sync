# Disclaimer

## English

This repository contains a Windows PowerShell script and `.bat` launchers that copy image files from a local Windows folder to a remote SMB share. Read this before running anything in this repository.

### Risk

What this script does, plainly:

- Polls a folder you specify, every 2 seconds, indefinitely
- Copies new image files to a network destination you specify
- Optionally deletes the original after a successful copy

Things to be aware of:

- **You point this at your own folders.** If you pick the wrong watch folder or the wrong destination, the script will obediently copy files anyway. There is no undo.
- **SMB copies happen over your LAN in clear text unless your transport encrypts them.** Do not use this over an untrusted network. Use a VPN if you must reach across networks.
- **The optional delete-original feature destroys data on success.** It is OFF by default (`-KeepOriginal $true`). Only turn it off if you understand that "success" means "Copy-Item returned without throwing" — not "the file is verified at the destination byte-for-byte."
- **No retry queue.** A transient SMB outage means a file is logged as failed and never retried. The script will move on. If you need reliable replication, use a real tool (rsync, Syncthing, etc.).
- **`Read-Host` / `Write-Host` UX.** This script is built around a console window. If the window is closed, the script stops. If Windows is rebooted, the script stops. There is no service / scheduled-task wrapper provided. Add one yourself if you need persistence.

### Credentials

The script does **not** store SMB credentials in its config file. It relies on Windows Credential Manager. If your Mac SMB share requires authentication and you have not saved credentials in advance, the copy will fail with an "access denied" error and the script will continue running but not transfer anything.

`config.json` contains the Mac UNC path (which includes the Mac's IP or hostname). Keep this file out of version control. `.gitignore` does not — and cannot — exclude the file from `%APPDATA%\ScreenshotSync\`, because it lives outside the repo. The `.gitignore` here only protects you from accidentally committing a copy inside the repo directory.

### Compatibility

- Tested on Windows 11 sending to macOS Sonoma over SMB on a home LAN.
- Not tested with: Windows Server, macOS Server, SMB1, mixed Workgroup/AD setups, OneDrive Personal Vault, BitLocker-encrypted watch folders.
- The default watch path (`Pictures\スクリーンショット`) assumes a Japanese Windows install. English installs fall back to `Pictures\Screenshots`. Other locales fall back to `Pictures`.

### Responsibility

By using anything in this repository, you accept that:

- **You are solely responsible** for data loss, unauthorized disclosure, network misuse, or any other consequence of running this script.
- The author (**T.K DΞSIGN**) provides this material **as-is**, with **no warranty** of any kind, express or implied.
- The author has **no obligation** to provide support, fixes, or compensation if something goes wrong.
- This is a personal project shared as a reference, not a commercial product.

### Before applying

Recommended precautions:

1. Run it once with a **disposable test folder** as both the watch and destination. Drop a test image in and confirm what arrives on the destination side.
2. Keep `-KeepOriginal $true` (default) until you are confident in the destination path.
3. Verify SMB access from Explorer first, with the actual UNC path, before pointing the script at it.
4. Do not commit `%APPDATA%\ScreenshotSync\config.json` to any repository — it contains your network topology.

---

## 日本語

このリポジトリには、Windows のローカルフォルダから SMB 経由でリモート共有へ画像ファイルをコピーする PowerShell スクリプトと `.bat` ランチャーが含まれます。実行前に必ず読むこと。

### リスク

このスクリプトがやっていることを率直に書くと:

- 指定したフォルダを2秒間隔で永続的にポーリングする
- 指定したネットワーク先へ新規画像ファイルをコピーする
- 設定によりコピー成功後に元ファイルを削除する

承知しておくべき点:

- **監視先と転送先は利用者が指定する**。間違ったフォルダを指定しても、スクリプトは黙々とコピーする。undo は無い。
- **SMB コピーは LAN 内を平文で流れる**(トランスポート側で暗号化されていない限り)。信頼できないネットワークで使ってはならない。複数ネットワークをまたぐなら VPN を使うこと。
- **元ファイル削除オプションはコピー成功時にデータを消す**。デフォルトは OFF(`-KeepOriginal $true`)。ON にする場合は、ここで言う「成功」とは「`Copy-Item` が例外を投げなかった」だけであって、「転送先でバイト単位検証が通った」ではないことを理解した上で行うこと。
- **リトライキューは無い**。一時的な SMB 切断で失敗したファイルは再試行されない。スクリプトはそのまま次へ進む。信頼性が要るなら rsync や Syncthing 等の専用ツールを使うこと。
- **`Read-Host` / `Write-Host` ベースの UX**。コンソールウィンドウありき。ウィンドウを閉じたら止まる。Windows を再起動したら止まる。サービス化やタスクスケジューラ化のラッパーは同梱していない。常駐させたい場合は自分で組むこと。

### 認証情報

このスクリプトは SMB 認証情報を**設定ファイルに保存しない**。Windows 資格情報マネージャーに任せている。Mac SMB 共有に認証が要る環境で事前登録を行っていない場合、コピーは「アクセス拒否」で失敗し続けるが、スクリプト自体は走り続ける(何も転送されないだけ)。

`config.json` には Mac の UNC パス(IP またはホスト名を含む)が入る。バージョン管理に乗せないこと。`.gitignore` は `%APPDATA%\ScreenshotSync\` の本体を除外できない(リポジトリ外なので)。同梱の `.gitignore` はあくまでリポジトリ内に同名ファイルを置いた場合の事故防止用。

### 互換性

- 動作確認は Windows 11 → macOS Sonoma、家庭 LAN 上の SMB 経由のみ。
- 未検証: Windows Server、macOS Server、SMB1、Workgroup/AD 混在環境、OneDrive Personal Vault、BitLocker 暗号化された監視フォルダ。
- デフォルト監視先 `Pictures\スクリーンショット` は日本語版 Windows 前提。英語版は `Pictures\Screenshots` へフォールバック。それ以外のロケールは `Pictures` 直下にフォールバック。

### 責任

このリポジトリ内の何かを利用することで、あなたは以下に同意したものとする:

- **データ損失、意図しない情報開示、ネットワーク不正利用、その他のあらゆる結果は利用者の自己責任**である。
- 作者(**T.K DΞSIGN**)は、明示・黙示を問わず**いかなる保証も伴わず現状渡し**で本リソースを提供する。
- 作者には、問題発生時のサポート、修正、補償の**いかなる義務も無い**。
- これは個人プロジェクトの参考公開であり、商用製品ではない。

### 実運用前の推奨手順

1. 監視先と転送先を**使い捨てのテストフォルダ**にして1回試運転。テスト画像を置いて、転送先に何が届くかを確認する。
2. 転送先パスに自信が持てるまで `-KeepOriginal $true`(デフォルト)のまま使う。
3. スクリプトに渡す前に、**実際の UNC パス**でエクスプローラから SMB 接続できることを必ず確認する。
4. `%APPDATA%\ScreenshotSync\config.json` をどのリポジトリにもコミットしないこと。ネットワーク構成情報が含まれる。
