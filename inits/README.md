# inits/ の試用・検証中ファイルについて

このディレクトリには**定着済みの設定**と**試用・検証中の設定**が混在している。
このファイルは後者がどれか、いまどういう状態かを記録するもの。
状態が変わったら(定着・削除・切り出し)ここも更新する。

## 30_test-new.el — 試用中 (セクション単位で評価)

レビューで「不足」と判断した設定の試用ファイル。**セクション単位で動作確認し、
定着したら適切な `NN_name.el` へ移す。合わなければセクションごと削除する**という
運用。現在のセクション:

| # | 内容 | 状態 |
|---|---|---|
| 1 | exec-path-from-shell | 試用中 (macOS のみ) |
| 2 | TRAMP チューニング (2-1〜2-6) | **卒業。`32_tramp.el` へ分離 (2026-07-28)** |
| 3 | popper | 試用中 |
| 4 | treesit / eglot | eglot の自動起動は撤去 (2026-11-09、閲覧運用で不要・TRAMP で重い)。treesit は Rosetta のため grammar 不可 (下記) |
| 5 | diff-hl | 試用中 |
| 6 | go-translate (gt) | 試用中。byte-compile で警告 5 件が既知 |

セクション番号は詰めない (2 は欠番のまま)。この README と `review-notes.md` が
番号で各セクションを参照しているため。

### セクション 4 (treesit) — grammar が読めない (2026-07-27 確定)

`treesit-auto-install` を `'prompt` にしていたため、grammar の無い言語の
ファイルを開くたびにインストール確認が出て、`y` を押すと同期の
git clone + コンパイルで数十秒固まり、最後に必ず警告で失敗していた。

原因は**アーキテクチャの不一致**。`Emacs.app` は x86_64 (Apple Silicon 上の
Rosetta 実行) なのに、そこから spawn された `/usr/bin/cc` はネイティブに
動くため grammar が arm64 で生成される。dlopen で直接確認済み:

```
mach-o file, but is an incompatible architecture (have 'arm64', need 'x86_64')
```

x86_64 プロセスからは開けず、arm64 プロセスからは開ける。**今の Emacs では
何度入れ直しても読めない**。eat のフリーズと同じ Rosetta 由来の問題で、
根治は arm64 ネイティブ Emacs への移行 (review-notes.md 7-7、
`/opt/homebrew/opt/emacs-plus@29` がビルド済み)。

対応: `treesit-auto-install` を nil にして提案自体をやめた。grammar が
無い言語では treesit-auto が黙って元のモード (sh-mode 等) を使うので実害なし。
読める環境に移ったら `M-x treesit-auto-install-all` で明示的に入れる。
`~/.emacs.d/tree-sitter/` の arm64 grammar は移行後に使えるので残してある
(git 管理外にした)。

## 32_tramp.el — TRAMP (リモート編集)

2026-07-28 に `30_test-new.el` のセクション 2 から切り出した。試用ファイルでは
なくなったが、実機未確認の項目が残っているのでここで状態を追う。

節番号は `2-1` 〜 `2-6` のまま (この README と `review-notes.md` の参照先を
生かすため)。内訳はファイル冒頭の Commentary を参照。

### Windows 実機の 2 回目の確認を受けた修正 — 2026-11-12

PR #11 の実機確認 (2026-11-12) で残った 2 件。8 項目中ほかの 7 項目は確認済み。

- 会社の Linux へ `/scp:` (= 既定のメソッド) で繋ぐとログインで止まる。`/sshx:` なら
  繋がる。ssh / scp の login-args には `-t -t` が無く、pty を渡せない Windows では
  リモートのシェルがプロンプトを出さない (32_tramp.el 2-1 節の原因A)。Windows では
  `tramp-default-method` を "sshx" にした (2-8 節)。M-j / C-x C-d の候補も `/sshx:` になる。
  sshx はインライン転送なので、下の scp の節 (2-7 節) は `/scp:` を明示したときだけ効く
- Markdown の閲覧モードで表の縦線が揃わないのは、fixed-pitch ではなく行番号が原因だった。
  `variable-pitch-mode` で行番号までプロポーショナルになり、行番号が 1 桁の行と 2 桁の行で
  本文の書き出しがずれる (9 行目と 10 行目をまたぐ表で縦線がずれる)。閲覧モードでは
  行番号の family を default に固定した (21_markdown.el)。mac の GUI で 9〜11 行目の縦線の
  x が 66 / 74 px に割れていたのが、全行 78 px に揃うことを確認

**Windows 実機では未確認**。mac の GUI と、`system-type` を windows-nt にした batch で確認済み。

### Windows 実機の確認結果を受けた修正 — 2026-11-11

#9 / #10 の確認結果 (Windows 11 / Emacs 30.1 / TRAMP 2.8.2.4 / 会社の Linux へ `/sshx:`) から。
会社の接続は `/sshx:` でインライン転送なので、下の scp の節の修正は普段の操作には効かない。
実際に遅かったのは次の 2 つ。

- リモートの `M-j`: marginalia が候補ごとに権限・サイズ・日時を取りにリモートへ行っていた
  (1 文字打つと最大 18 往復・1.08 秒)。リモートのときだけ属性表示を止めた
  (`my/recursive-file--read`)。疑似リモートで、開いた直後の marginalia の往復が 5 → 0
- リモートの `.py` / `.json` を開くと 2 回読まれていた (5.1 秒 / 4.1 秒)。treesit-auto が
  grammar の無い言語で、入れないのに最後に必ず `revert-buffer` する。
  `treesit-auto-install` が nil の間は確認ごとやめる (30_test-new.el)。疑似リモートで
  往復 9 → 5、読み直し 1 → 0、開く時間は約半分

壊れていたもの:

- TRAMP 2.8 にすると Windows でリモートの dired が開かない
  (`dirvish--make-proc: Spawning child process: Invalid argument`)。TRAMP 2.8 が
  リモートのバッファで `exec-suffixes` を `("")` にし、dirvish が手元で起こす
  `.../bin/emacs` に `.exe` が付かない。Windows では `dirvish-emacs-bin` を `.exe` 付きにした
  (05_dired.el)
- 起動時の TRAMP の更新が、手元のアーカイブ一覧が古いと毎回 404 で失敗していた。
  失敗したら一覧を取り直して 1 回だけやり直す (01_builtin-upgrade.el)。古い一覧・
  空の一覧・最新の一覧・アーカイブ側も古い、の 4 通りを stub で確認
- 同じ dired からリモートの html を 2 つ目に開くと `ftp://` の空のタブ (#8)、
  Windows の md が Emacs に開く、`my/dired-open-browser-app` を指定すると空白入りの
  パスが割れる (#10)。リモートは手元に一時コピーを作ってから `my/open-externally` に
  渡し、`browse-url` を通さない。Windows でアプリを指定したときはパスを `"` で囲む
- Markdown の閲覧モードで、日本語を含む表の縦線が行ごとにずれる (#10)。fixed-pitch が
  Courier New に落ちていた。Windows では fixed-pitch を default と同じフォントにした (win.el)。
  (実機確認で、縦線のずれの本当の原因は行番号と分かった。2026-11-12 の節を参照)

**Windows 実機では未確認** (見た目と実接続)。mac の batch と疑似リモートで確認済み。

### Windows で scp のファイル転送を今の接続に流す — 2026-11-11

Windows の TRAMP で「開く・保存するたびに待たされる」の主因と見て 2-7 節を追加した。
(その後の実機確認で、会社の接続は `/sshx:` = インライン転送と分かった。この修正が
効くのは `/scp:` で開いたときだけ。補完候補の `/scp:host:` から開く場合に備えて残す)
scp メソッドは 10KB を超えるファイルを別の scp プロセスで送り、Windows の OpenSSH
には ControlMaster が無いので 1 ファイルごとに ssh のログインからやり直していた。
Windows だけ `tramp-copy-size-limit` を 4MB にし、それ以下はインライン転送にする。

- 確認済み (mac / 疑似リモート = mock メソッドに 1 往復 30ms とログイン 1 秒を足したもの):
  scp 相当のメソッドで 500KB を開くと、既定では scp を起動し、4MB では新しい
  プロセスを起動せず 0.59 秒。インライン転送は 2MB 0.46 秒 / 10MB 1.05 秒
- 同じ計測で往復回数も見た。ファイルを開く 5〜16 回、dired の移動 7 回、
  カーソル移動とアイドル中は 0 回、接続し直し 61 回 + ログイン、magit status 89 回
- **Windows 実機では未確認**。確認すること: 10KB を超えるファイルを開く・保存する
  ときの待ちが消えたか。切れた接続で固まるなら Windows の `~/.ssh/config` に
  `ServerAliveInterval 30` / `ServerAliveCountMax 3` を足す (2-7 節のコメント)
- 戻すとき: 2-7 節の `when` ブロックを消す

### TRAMP を ELPA 版 (2.8) に上げた — 2026-11-09

`01_builtin-upgrade.el` が起動時に 2.8 未満なら GNU ELPA 版を入れる
(Windows の 30.1 / Tramp 2.7.1 も次の起動で上がる)。mac は 2.8.2.4。

- 確認済み (mac / batch): フル init で ELPA 版が読まれる、設定が参照する
  TRAMP の関数・変数が全部ある、ControlMaster 抑止は新しい変数名
  `tramp-use-connection-share` で効く、補完ソース差し替え、2-3 節の
  接続履歴からの候補生成、mock メソッド (ローカル sh) 経由で
  ファイルを開く・view-mode・dired・リモートでのコマンド実行
- **実 ssh では未確認** (mac から入れるホストが無い)。Windows の
  初回起動で入るか (プロキシで失敗すると警告が出て 2.7.1 のまま)
- 版が変わると TRAMP は接続キャッシュ (`var/tramp/persistency.el`) を
  捨てる。初回だけ 2-3 節の「過去に繋いだホスト」の補完候補が消える
- 戻すとき: `M-x package-delete` で tramp を消し、
  `my/builtin-upgrade-packages` から外す

### 検証状況 — 2026-07-27 時点

- Windows 11 / Emacs 30.1 / Tramp 2.7.1: 実機検証済み
- macOS / Emacs 29.4 / Tramp 2.6 系: 実機検証済み
  (補完ソース 4 本登録、`tramp-use-ssh-controlmaster-options` の boundp 分岐、
  `my/tramp-extra-hosts`、`C-x C-d` の Remote dirs ソース、byte-compile 新規警告なし)

- 2-5 節 (リモートバッファの git 情報を遅延表示、2026-07-27 追加):
  ブランチ表示は実リモートで検証済み。同日に変更量表示を追加した
  (`Git@main +12-3 [4]` = ブランチ / このファイルの追加・削除行数 /
  リポジトリの変更ファイル数)。**変更量部分は実リモートで未確認。**
  ブランチ切替後や他端末の変更を反映したいときは
  `M-x my/tramp-branch-refresh` (結果をエコーエリアに報告するので
  切り分けにも使う)。数字が要らなければ `my/tramp-branch-show-stats` を nil に。

  2026-11-09: 取得を非同期 (start-file-process) から同期の process-file に
  変えた。非同期プロセスは 1 本ごとに ssh セッションを張り直していて、開く
  たびに 1 秒程度固まっていた。今は既存の接続に 1 往復流すだけ (mock 実測
  0.04 秒)。代わりに git の実行中は Emacs が止まるので、巨大な repo で
  引っかかるなら `my/tramp-branch-show-stats` を nil に (git status を飛ばす)。
  **実リモートでは未確認**

未検証で残っているもの:

- 2-6 節 (リモートファイルを view-mode で開く、2026-07-27 追加)。
  ロジックは検証済みだが**実リモートでは未確認**。確認手順: リモートの既存
  ファイルを開いて読み取り専用 (背景色が変わりカーソルが赤) になるか、
  `C-x C-q` 1 回で編集に移れるか、新規パスは書ける状態で開くか。
  やめたいときは `my/tramp-open-read-only` を nil に
- 実 SSH 接続後に `user@host` が 1 候補にまとまるか (mac では実接続で未確認)
- embark のキャッシュ削除 (`M-o X`) の実リモート候補上での動作
  (ローカルパスでの拒否は確認済み)
- 仕事の Linux ホストへの Windows からの TRAMP 接続。ハングしたら
  `my/tramp-windows-force-pty-hosts` に正規表現を足す。それでもダメなら
  `my/tramp-windows-login-shell-hosts` にも足す (詳細は 2-1 節のコメント)

## 03_view-visual.el — カーソル色を一本化 (2026-07-27)

試用ファイルではないが、2-6 節と対になる変更なのでここに記録する。

read-only の目印を「カーソル形状 (hollow)」から「カーソル色」に変えた。

| 状態 | 色 |
|---|---|
| read-only | red |
| 書込可 | cyan |

あわせて **IME 連動のカーソル色制御 (01_setup.el) を廃止した**。
`mac-input-source` による日本語/英数の判定が実運用で安定しなかったのが理由。
`set-cursor-color` はフレーム単位でしか効かないので、IME 連動を残すと
read-only 表示と同じフレームパラメータを奪い合うことになる。
現在カーソル色を触るのは `my/cursor-color-update` だけ。

背景色と hl-line は従来どおり残す。カーソル形状は触らなくなった。
GUI での実表示は未確認 (バッチでは色の決定と `set-cursor-color` の
呼ばれ方まで検証済み)。

## 05_save-buffers.el — 未保存バッファの一括処理 (2026-07-27 追加・試用中)

終了時や `M-x grep` (compile 系) で走る `save-some-buffers` が未保存バッファを
1 個ずつ聞いてくるのをやめ、**対象が 2 個以上のときだけ dired 風の一覧
`*Unsaved Buffers*` に差し替える**。件数の内訳とキーの説明はヘッダー行に
常時出る (`保存N 破棄N 無視N / 全N`)。

| キー | 動作 |
|---|---|
| `s` / `d` / `u` | 保存マーク / 破棄 (kill) マーク / 解除 |
| `S` / `D` / `U` | 全部にマーク / 全解除 |
| `x` | マークを実行して先へ進む (破棄がある場合のみ 1 回確認) |
| `q` / `C-g` | 中止 (終了や grep そのものを取りやめる) |
| `RET` / `=` | 別ウィンドウに表示 / ファイルとの差分 |
| `j` / `k` | 上下移動 (Buffer-menu・grep-mode と同じ) |

**先へ進めるのは `x` だけ**。マークを付けずに `x` を押せば「全部そのまま
無視して先へ」になる。`q` を「無視して続行」にすると、終了しようとして
`q` を押した人から見て Emacs がいきなり終わるように見えるため中止に割り当てた
(2026-07-27 の実使用で指摘を受けて変更)。素の `C-g` (`keyboard-quit`) は
再帰編集を抜けないので、モードのキーマップで `abort-recursive-edit` に潰してある。
一覧から他のバッファへ移ってしまったときの最後の逃げ道は `C-]`。

`M-x my/list-unsaved-buffers` で単独でも呼べる。やめたいときは
`my/unsaved-buffers-menu-enabled` を nil に、常に一覧にしたいときは
`my/unsaved-buffers-threshold` を 1 に。

- 実装上の注意は冒頭 Commentary 参照 (`recursive-edit` を使う理由、
  元の `save-some-buffers` を潰さず後段で呼び直す理由)
- **無視を残したまま `x` で進んだ場合、終了時に "Modified buffers exist;
  exit anyway?" が 1 回だけ出る**。これは Emacs 側の最終確認なので残してある
- バッチ検証済み: 候補収集 / マーク表示・集計 / `x` の保存・kill・無視の
  振り分け / 無視分が元関数に二重で聞かれないこと / 中止が呼び出し元まで伝わり
  元関数が呼ばれないこと / 中止時の後片付け / byte-compile 警告なし。
  **GUI での操作感 (一覧の出方、`recursive-edit` からの復帰) は未確認**

## 31_terminal.el — terminal backend の比較検証中

常用の terminal 設定 (`C-t` → `my/term-here`) と、Ghostel / MisTTY /
shell + coterm / eat を同じ作業ディレクトリから比較するためのテストベンチ
(`C-c T` プレフィックス)。使い方と既知の制約はファイル冒頭の Commentary と
`C-c T ?` の Help を参照。

現在の採用状況:

- **採用中**: `C-t` = `my/term-here` (macOS では mistty、native Windows では
  接続単位 shell)。mistty は fzf/tmux 等の TUI で実証済み
- **Windows local の shell**: 既定は Git Bash (`inits/win.el` でフルパス固定)。
  `my/terminal-windows-local-shell` を `'wsl` にすると `C-t` 自体が WSL の
  ログインシェル (既定 zsh) になる。切り替わるのは対話 shell だけで、
  `shell-file-name` 側 (shell-command / compile / grep / magit) は Git Bash の
  まま。WSL 側の shell と起動ディレクトリは `my/terminal-wsl-shell-command` /
  `my/terminal-wsl-start-in-home` で変えられる。**GUI での実操作は未確認**
  (会社 PC の `emacs -Q --batch` の comint 経路まで。2026-08-12 実測)
- **ガード中**: eat は Rosetta 実行 (x86_64 Emacs) で TUI 出力によりフリーズ
  するため使用不可 (2026-07-24 実測)。arm64 ネイティブ Emacs へ乗り換えたら
  ガードは自動解除される
- **評価対象**: native Windows Emacs → TRAMP → POSIX remote での各 backend の
  比較が主目的。採用判定基準は Commentary 末尾を参照

補足: Commentary に「macOS local (現在は fish)」とあるが、macOS の
ログインシェルは現在 zsh。`my/term-here` はローカルでは `$SHELL` に従うので
動作には影響しない (コメントが古いだけ)。
