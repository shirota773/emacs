# Emacs 設定レビュー・修正記録

> **次回セッションの開始地点:** 現状の詳細採点、既知の問題、改善優先順位、
> 検証・引き継ぎ手順は [`CONFIG_REVIEW.md`](CONFIG_REVIEW.md) を先に参照する。
> このファイルは過去の修正経緯と確定済み判断の記録として使う。

- 日付: 2026-07-03
- ブランチ: `refactor/config-cleanup`(main へは squash merge 予定)
- コミット: `0755189`(一括整理)、`2ae4314`(swiper 復帰)
- 用途: 今後の修正・レビューの参照用(git 管理、リポジトリに含める)

---

## 1. この設定の性格(レビューでの評価)

- 中核は自作 tabspace 群(タブ=プロセス単位のワークスペース運用、約1,000行)。
  セッション/レイアウト永続化、ダッシュボード起動画面、タブ単位ディレクトリジャンプ。
- 補完系はモダン(vertico/consult/embark/orderless/corfu/cape)。
- 日本語・クロスプラットフォーム対応が丁寧(IME カーソル色、全角空白、CRLF 対策)。
- view-mode(読む操作)重視。03_view-visual.el は品質が高い。
- 弱点だったのは「コードを書く支援」(LSP/tree-sitter)、window 配置制御、TRAMP チューニング。

## 2. ユーザーの不満点と対応結果

| 不満 | 原因 | 対応 | 状態 |
|---|---|---|---|
| magit で commit できない | git-commit-mode-hook の廃止パッケージ fci-mode がエラー + server 未起動(Windows のみ start していた) | fci → 組み込み display-fill-column-indicator-mode、server-start を全 OS 化、magit-commit への advice 等の回避策を全撤去 | **解決確認済み** |
| 別ディレクトリのファイルを開くのが手間 | 仕組み(consult-dir/my/global-dirs/dirvish quick-access)はあるが分散、my/global-dirs は custom-file=null-device のため Customize で永続化不能 | 2026-11-09: 起点を「タブ用」(C-f pr/pa/pc) と「グローバル」(C-f ga/gc、var/global-dirs.eld に保存) の 2 本に整理。どちらも C-f f / gj と C-x C-d から選ぶ。詳細は §7 | **試用中** |
| 新規バッファの window 挙動 | display-buffer-alist がほぼ未設定 | popper + 基本ルールを 30_test-new.el に追加 | 試用中 |
| TRAMP が遅い/不安定 | 設定ゼロ。recentf の kill-emacs cleanup がリモート stat でハング | チューニング一式、recentf cleanup 廃止。2026-07-28 に 32_tramp.el へ分離 | 定着 |
| TRAMP で開く・保存するたびに待たされる (Windows) | `tramp-default-method` が "scp" で、補完候補も `/scp:host:`。scp メソッドは 10KB (`tramp-copy-size-limit`) を超えるファイルを張ってある接続とは別の scp で送り、Windows の OpenSSH は ControlMaster が無いので **1 ファイルごとに ssh のログインからやり直していた**。往復回数そのものは疑似リモートで実測して少なかった (ファイルを開く 5〜16、dired 7、カーソル移動 0) | 2026-11-11: Windows だけ上限を 4MB に上げ、それ以下はインライン転送 (32_tramp.el 2-7 節)。あわせて C-x C-j 直後の j が repeat-mode で dired-jump (親へ移動) になっていたのを外した。接続が黙って切れて固まる対策 (ServerAliveInterval) は Windows の ~/.ssh/config 側 | **Windows 実機未確認** |
| リモートの M-j と .py / .json を開くのが遅い (Windows) | 実機確認 (#9) で判明。会社の接続は `/sshx:` なので上の scp の件は効いていなかった。M-j は marginalia が相対パスの候補をリモートと判断できず候補ごとに stat (1 文字 1.08 秒)。.py / .json は treesit-auto が grammar の無い言語で必ず revert-buffer し 2 回読んでいた (5.1 秒 / 4.1 秒) | 2026-11-11: リモートの M-j だけ marginalia の file 注釈を none に。treesit-auto-install が nil の間は `treesit-auto--maybe-install-grammar` を止める | **Windows 実機未確認** |
| TRAMP の `/scp:` がログインで止まる・md 閲覧モードの表の縦線がずれる (Windows) | PR #11 の実機確認 (2026-11-12) で判明。ssh / scp の login-args には `-t -t` が無く、Windows ではリモートのシェルがプロンプトを出さない。`/sshx:` は自前で pty を取るので繋がる。表は fixed-pitch ではなく、`variable-pitch-mode` で行番号までプロポーショナルになり、1 桁と 2 桁の行で本文の書き出しがずれていた | 2026-11-12: Windows の `tramp-default-method` を "sshx" に (32_tramp.el 2-8 節)。閲覧モードでは行番号の family を default に固定 (21_markdown.el) | **Windows 実機未確認** |
| emacs から git が見えない | status ヘッダー削除・magit-git-debug 等 | 撤去 + diff-hl 追加 | 試用中 |
| macOS でタブバーが表示されない | `tab-bar-auto-width-min/max` に Emacs 30 形式 `((N) M)` を設定していた。29 は `(N M)` 形式のため redisplay 中の幅計算が黙って型エラー → tab-bar-lines が 0 に戻され常に非表示 (emacs-mac は無実、-Q 最小再現で特定) | バージョン分岐の setq に修正 (04_tabspace.el → 現 04_bufferlo.el)。**leaf の :custom は値の式を評価できない**(シンボルを変数として nil 設定する)ので式が要る値は :init で setq する | **解決 (2026-07-24)** |

## 3. swiper vs consult-line の結論(重要・再挑戦しないこと)

**C-s は swiper を維持する。consult-line への移行は一度失敗済み(2ae4314 で revert)。**

理由(ソースレベルで確認済み):
- consult-line は候補を「現在行→末尾、先頭→現在行」に**回転**させる
  (`consult--line-candidates`)。バッファの行順にならない。
  `consult-line-start-from-top t` で行順にはなるが開始位置が常にバッファ先頭になる。
- vertico は入力のたびに選択が先頭候補にリセットされ、さらに default 候補を
  リスト先頭へ移動する実装。swiper の「入力中も現在位置付近に留まる」
  「C-s C-s で前回検索を再実行」は再現不能。
- 作者 minad の公式見解: consult-line は isearch/swiper の置き換えではない
  (consult#318, consult#417, emacs-bedrock ML)。要望は繰り返し出て却下されている。
- 代替案があるとすれば swiper でなく**素の isearch**(C-s C-s 再検索・バッファ順は
  isearch の設計そのもの)。近代化するなら isearch-mb + consult-isearch-history。
- vertico-map の C-s → vertico-next は consult-grep 等で有用なので残した。

## 4. 削除したもの(復活させない・理由つき)

| 削除対象 | 理由 |
|---|---|
| orgmode.org/elpa アーカイブ | 2022 年閉鎖。package-refresh が毎回失敗していた。nongnu を追加 |
| autoload 群 (riece/eperiodic/palette/yen/wc/where 等) | auto-install 時代の遺物、ファイル実体も使途もない |
| text-translator | Google 側変更で動作しない。gt (旧 go-translate) へ移行 |
| key-chord | インストールのみで mode 未有効・定義ゼロ |
| smart-tab | TAB を補完/インデント切替するパッケージ。未有効化。corfu があり不要 |
| windata + sdic defadvice | sdic はもう存在しない |
| igrep 残骸 / grep-a-lot / color-moccur (occur-by-moccur) | consult-grep/ripgrep + wgrep に一本化。M-s o は組み込み occur に戻った |
| esup + noflet 計測機構 | 常用設定に不要。必要時に手動 eval で足りる |
| fill-column-indicator (fci-mode) | 廃止パッケージ。**magit commit 不能の原因だった** |
| max-specpdl-size / max-lisp-eval-depth の異常値 | 無限再帰の検出を殺すだけ。specpdl は Emacs 29 で廃止 |
| (setq-default auto-fill-mode t) | auto-fill-mode は変数でないため無効果だった |
| win:other-frame / win-resume-menu (C-x 5 5, C-c 6) | windows.el 未ロードで押すとエラーになるだけだった |
| my/tabspaces-open-project-tree | treemacs 未インストールの死にコード |
| magit-commit への advice / status ヘッダー間引き / magit-git-debug | commit 問題の対症療法。真因解決により不要。Windows の間引きのみ windows-nt-p 分岐で維持 |
| swiper (→ 後に復帰) | 上記 §3 参照。**削除しないこと** |
| eglot の自動起動 (2026-11-09) | 編集をほぼしない閲覧運用になり不要。TRAMP 越しでは .py を開くたびに LSP サーバー探しだけで 44 往復 (.json で 30) していた。eglot 本体は組み込みなので、要るときは M-x eglot |
| visual-fill-column (2026-08-11 に宣言だけ撤去) | markdown 閲覧モードの幅制限に入れたが**一度も有効化せずに終わった**。variable-pitch のバッファで桁の見積もりを外し、121 桁のウィンドウに 80 桁を指定して本文が 64 桁になる。幅の制限は自前の右マージン (`my/markdown-view--apply-margin`) でやる |

## 5. キーバインドの決定事項

### 前提: 入力環境 (2026-08-09 記録。それ以前から運用されていたが未記録だった)

以下の割り当ては**身体的制約が根拠**で、好みではない。

- **Emacs pinky で左小指を痛めた経緯**がある。一般的な対処 (A の横に Control) でも
  小指を使うため、カスタムキーボードで **Space を oneshot 化**し、Space キーに
  Control modifier と Space 入力を兼ねさせている。**Ctrl 修飾は親指**で押すので、
  `C-` 和音そのものを避ける必要は無い。
- **`mod + h/j/k/l` に vim 形式の矢印**を割り当てている (実体は `~/dotfiles/karabiner/`)。
  カーソル移動が右手ホームポジションから出るため、**1 文字移動コマンドが不要**になった。
- 作業姿勢は**右手マウス・左手キーボード**。判断軸は使用頻度ではなく
  **その操作にマウス経路があるか**。マウスで 1 クリックで済む操作 (ファイラのタブ切替など)
  のキーは、両手がキーボードにあるときの副経路なので右手側でもよい。
  マウス経路が無い操作 (sort、表示切替、絞り込み) は左手側に寄せる。

この前提から、**`C-f` / `C-b` / `C-h` は意図的に潰してある**。空いた一等地を主要機能の
入口に充てたもので、ミスではない。標準に戻さないこと。

| キー | 割り当て | 場所 |
|---|---|---|
| `C-f` | `hydra-buffer-primary/body` (bufferlo) | `inits/04_bufferlo.el` |
| `C-b` | `hydra-puni/body` (構造編集) | `inits/05_editing.el` |
| `C-h` | `delete-backward-char` | `inits/94_keybinds.el` |

`C-n` / `C-p` は生きている。`M-f` / `M-b` は `right-word` / `left-word`。
`C-h` を潰した帰結 (`C-h` 始まりのキーが届かないので help は `<f1>` 経由) は
`inits/02_packages.el:147` に記録済み。

一次ソースは `~/obsidian/my-vault/30_Knowledge/2026-08-09-入力環境と身体的制約.md`。
`inits/94_keybinds.el` の冒頭にも要約を置いた。

### 個別の決定

- `C-.` = my/dabbrev-expand-or-completing-read(embark-act は M-o のみ)
- `C-x C-b` = ibuffer に一本化
- `M-s h` は dirvish-history-jump / puni-beginning-of-sexp とも削除(両方未使用)
  - puni の M-s l と *puni-repeat も同時に削除
- `M-s o` = 組み込み occur(moccur 廃止に伴い標準に戻った)
- `C-s`(vertico-map 内)= vertico-next
- `C-x M-t` = gt-do-translate(翻訳)
- puni hydra (`C-b`) の `c` = **存在しないコマンドを指していた** (2026-07-30 修正)。
  `puni-clone-thing-at-point` は puni に無く (パッケージ全ファイルに `clone` の
  文字列すら無い、`fboundp` = nil)、押すと void-function になっていた。
  ヒントには `_c_: clone` と表示されていたので気付きにくい状態だった。
  - 代替として `r` = `puni-raise` を割当 (囲みを捨てて中身を昇格。paredit の
    `M-r` 相当で、構造編集では最も出番が多い)
  - あわせて vim の `ci`/`ca`/`yi`/`ya` 相当を `ci`/`co`/`yi`/`yo` に追加
  - `puni-read-char-for-change-inner` = t にした。既定の nil は区切り文字を
    `read-string` で聞くため minibuffer が開き、`:config` の
    `minibuffer-setup-hook` → `hydra-keyboard-quit` で hydra が閉じてしまう。
    引き換えに複数文字の区切りは使えない
  - 未採用のまま残っている高価値コマンド: `puni-transpose` / `puni-split` /
    `puni-convolute` / `puni-splice-killing-forward`/`-backward` /
    `puni-wrap-square`/`-curly`/`-angle` (`w` = round のみ使用)
  - hydra 内の `a` (`puni-beginning-of-sexp`) と `d` (`puni-forward-kill-word`) は
    puni-mode-map 既定の `C-M-a` / `M-d` と重複。キーを他に回せる
  - `l` (`puni-mark-list-around-point`) はバインド済みだがヒント未掲載
- `C-r` / `C-t`(vertico-map)の 2 症状を修正 (2026-07-31、`navigation-util.el`)。
  どちらも原因は**グローバル変数 `my/c-r-state` で「今どちらの UI を出して
  いるか」を追跡していた設計**。
  - **症状1: `C-r C-r` 連打で開く UI が安定しない。** `my/minibuffer-exit-run`
    が minibuffer を閉じてから **0.05 秒後**に次の UI を開いていた。この隙間に
    届いた 2 打目は `minibufferp` が nil = 「minibuffer の外」と判定され、
    state のトグルではなく `'local` へのリセットが走る。打鍵速度で結果が
    変わっていた。→ `run-at-time` を 0 (次のイベントループ) に短縮。
    **隙間が縮むだけで根治ではない**ので、再発したら state を
    minibuffer ローカルにする等の作り直しが要る
  - **症状2: `C-t` が無関係なディレクトリから find-file を始める。**
    分岐が `my/c-r-state` だけで決まり、候補の中身を一切見ていなかった。
    state と UI がズレて「state=recentf なのに候補はバッファ名」になると
    `(expand-file-name "05_editing.el")` が `default-directory` 基準で
    展開され、`~/` から find-file が始まる (実機報告と batch で再現一致)。
    → `my/candidate-directory` を新設し**候補の形だけで判定**する:
    絶対パスならその親、バッファ名ならそのバッファの `default-directory`、
    どちらでもなければ従来の "Select directory:" に fallback。
    副次的に **`C-r` 1 回 (バッファリスト) でも `C-t` が効く**ようになった
    (従来は else 分岐に落ちて "Select directory:" が出ていた)
- `C-c o` = OS 既定アプリで開く (2026-07-31 に新設・統合、08-01 に最小構成へ)。
  html/md をブラウザやプレビューで見たいとき用。対象は**カレントのファイル**
  (dired ならポイント下)。dired の `E` も同じコマンドに付け替えた。
  入口は 3 つだけに絞ってある:

  | 呼び方 | 動作 |
  |---|---|
  | `C-c o` | カレントを既定アプリで開く |
  | `M-x my/open-externally-with-app` | カレントをアプリを選んで開く |
  | `M-o a` | embark の候補をアプリを選んで開く |

  - **ファイルを選んで開く版は作らない** (2026-08-01 に撤去)。旧
    `my/open-externally-select` (`C-c O`) と、対象が決まらないときの
    `read-file-name` フォールバックを両方外し、訪問中でなければ user-error に
    した。ファイルを選んでから開きたいときは find-file なり embark なりで
    候補に辿り着いてから `M-o a` を使う
  - prefix 引数 (`C-u` でアプリ選択) も撤去。M-x から使うとき `C-u M-x ...` に
    なってかえって面倒で、独立コマンド名のほうが速い
  - **同じことをする実装が 3 つに散っていた**のを `my/open-externally`
    (my-defuns.el) に集約: `open-file-in-external-app` (my-defuns.el)、
    `my/dired-open-externally` (05_dired.el)、パッケージの `crux-open-with`。
    プラットフォーム分岐も 2 箇所に重複していた。前 2 つは**キーに繋がって
    おらず M-x でしか呼べない**状態だった (これが「カレントを開く手段が無い」
    の正体)。`crux-open-with` は `pcase` に `windows-nt` が無く Windows では
    毎回コマンド名を聞かれるため採用しない
  - **TRAMP ガードは `file-exists-p` より必ず先に置く**。リモートパスに
    `file-exists-p` を呼ぶと実接続を試みて待たされるが、`file-remote-p` は
    文字列を見るだけで接続しない。batch 検証で存在しないホストを渡しても
    全体 0.12 秒で user-error に落ちることを確認済み
  - 既定アプリはディスク上の内容を読むため、未保存の変更があれば保存を尋ねる
  - **アプリ指定** (2026-08-01 追加)。md の既定がエディタでも、ブラウザや
    専用ビューアー (Obsidian 等) で見たいときのため。
    - macOS は `open -a APP FILE`、Windows は `w32-shell-execute "open" APP FILE`、
      Linux は APP を直接実行
    - 候補は `/Applications` `/System/Applications`
      `/System/Applications/Utilities` `~/Applications` から動的に列挙する
      (実測 133 件)。**固定リストを持たない**のはメンテが要るうえ、
      vertico + orderless なら数文字で絞れるため。候補に無いものも入力でき
      (Windows/Linux はこれで実行ファイル名を直接指定する)、選択履歴
      `my/open-external-app-history` で前回選んだものが上に出る
    - **embark (`M-o`) からも呼べる**: `M-o a` = アプリを選んで開く
      (`my/embark-open-with-app`、割当は 02_completion.el)。`a` は
      embark-file-map の既定で未使用 (実測 nil)。embark のアクションは
      commandp かつ対象を受け取れる必要があるので `(interactive "f")` にする
      - **既定アプリで開くだけなら embark 標準の `M-o x`
        (`embark-open-externally`) が最初からある** (Windows 対応済み、
        `[a-z]+://` を見て URL も扱う)。足したのはアプリ選択版のみ
      - ただし `embark-open-externally` に **TRAMP ガードは無い**。リモート
        ファイルに `x` を押すとローカルの `open` に渡って黙って失敗する。
        自作の `a` は `my/open-externally` 経由なので user-error で弾く
    - 検証は `call-process` を差し替えて引数の組み立てだけを見た
      (実際にアプリを起動せずに済ませるため)

- magit の入口を `C-c g` / `C-c f` に移した (2026-11-08)。**`C-x M-g` / `C-c M-g`
  には戻さない**。Ctrl も Alt も左親指で押す配列なので、1 つのキー列の中で
  親指を押し替えることになり押しづらいのが理由 (好みではない)。

  | キー | 割り当て |
  |---|---|
  | `C-x g` | `magit-status` (変更なし) |
  | `C-c g` | `magit-dispatch` |
  | `C-c f` | `magit-file-dispatch` — 開いているファイルの diff/log/blame/旧リビジョン |

  - magit 自身が `magit-define-global-key-bindings` の `'recommended` として
    用意している 3 つと同一。この値にすると magit 側が Alt 版を足さなくなる
    (`magit.el` の `magit-maybe-define-global-key-bindings`)
  - `C-c f` / `C-c g` は global-map・override-global-map ともに空きを実測して選んだ
  - **単打鍵の一等地には移せない**: 左手側で空いているのは `C-q` / `C-z` だけで、
    どちらも痛めた左小指を使う (`C-v` は cua-scroll-up、`C-d` は delete-char、
    `C-r` は navigation-util.el の UI、`C-t` は my/term-here)
  - `magit-file-dispatch` は閲覧運用の主入口。`d` 差分 / `l` ログ / `b` blame /
    `p` `n` で旧リビジョンの blob を遡る / `t` 定義の変遷。dired でも効く。
    これがあるので **git-timemachine は入れない** (blob 操作で足りる)

- 移動系のキーをどのモードでも同じ動作にした (2026-11-08)。**移動系のグローバルキーを
  足すときは `94_keybinds.el` 末尾の `dolist` に加える**。素の `bind-key*` にはしない。
  view-mode で `C-j` が 1 行スクロールになるなど、読むだけのバッファほどキーが
  モード側に奪われていた (実測した上書きは同ファイルのコメント参照)。

  | 対象キー | `C-j` `C-f` `C-r` `C-;` `M-w` `M-←/→/↑/↓` |
  |---|---|
  | 置き場所 | override-global-map (bind-key* と同じ最優先) |
  | 素通しする場所 | ミニバッファ / 端末 (term・mistty・eat・vterm) |

  - 素通しは menu-item の `:filter` (`my/motion-key-filter`) で実現。ミニバッファの
    `C-j` = vertico-exit-input、`C-r` = 一覧切替、端末に渡すべきキーを奪わない
  - 代償: `*scratch*` の `C-j` (eval-print)、org の `C-j` / `M-←` などの構造編集、
    magit の `M-w` (リビジョンのコピー) が使えない。編集はほぼしないので許容
  - `C-t` (ターミナル) は移動系ではないので対象外。dired / ibuffer では従来どおり
    画像表示用のキーが優先される
- ミニバッファから別の一覧へ移るキーで dired が開くバグを直した (2026-11-08)。
  find-file 中の `M-j` / `C-r` / `C-t` で、切り替え先が出る前に裏で今の
  ディレクトリの dired が開いていた。`my/minibuffer-exit-run` が入力を空にして
  **確定**していたのが原因で、**取り消し** (`abort-recursive-edit`) に変えた。
  あわせて `C-r` でバッファ一覧側へ切り替えると何も出なかったバグ
  (`bufferlo-switch-to-buffer` を引数なしで呼んでいた) も直した。
  切り替えの瞬間にエコー領域へ "Quit" が出るのは取り消しの副作用で、正常。
- `M-j` の一括候補の先頭に `.` (起点そのもの) を置いた (2026-11-08)。普通の
  find-file で 1 行目を選ぶとそのディレクトリが開くのと同じ操作ができる。
  `./` にしないのは vertico が file カテゴリの候補から `./` `../` を取り除くため。
- `C-f` → `pD` でプロセスルート (`pr` で設定) も消せるようにした (2026-11-08)。
  候補に `[root] パス` の形で出る。それまでは個別登録 (`pa` / `pc`) しか消せなかった。
- find-file 中の `C-x C-j` (fd で配下を検索) は覚えなくてよい (2026-11-08)。
  3 文字打つまで候補が出ない方式で、`M-j` は巨大なツリーで自動的に 1 段ずつ
  降りる動きに切り替わるので代わりになる。ミニバッファの外の `C-x C-j` は
  dired-jump (今のファイルの場所を開く) で別物。
- リモート (TRAMP) でも `M-j` を一括候補にした (2026-11-09)。それまでは
  絞り込み検索 (consult-find) に回していて、1 文字打つたびにリモートの find が
  起き直し、そのたびに ssh セッションが新しく張られていた。今は起点から
  **4 階層まで** (`my/recursive-file-remote-depth`) を 1 回だけ列挙する。
  それより深いファイルは、途中のディレクトリを選んで `M-j` し直す。
  `.git` / `node_modules` / `.venv` / `__pycache__` の中は出ない
  (リモートでは .gitignore が効かないので名前で除外)

## 6. 構造変更

- tabspace-util.el (818行) を分割:
  - `tabspace-util.el` … コア(session save/load/delete, layout, winner 同期, advice)
  - `tabspace-list-ui.el` … *Tab Sessions* / *Tabspaces Buffers* の special-mode 2つ
  - ASCII アートヘッダーは `my/tab-util--insert-ascii-header` に共通化
  - 01_setup.el の my/startup-screen は tabspace-list-ui を require するよう変更
- 各 inits ファイルに (provide 'NN_name) を補完(02_packages, 05_dired, 05_editting, 94_keybinds)
- web-mode の対象を html/php に縮小(js/json/css は組み込みモードへ)
- bookmark: 自由変数 `bookmark` 依存の hook → bookmark-jump への :after advice
- completion-ignore-case の矛盾(t→nil の二重設定)を整理: コード補完=区別する、
  ファイル名/バッファ名=区別しない

### ファイル名を実態に合わせた (2026-07-28)

パッケージ乗り換えや設定の増築でファイル名と中身がずれていたものを直した。
番号は変えていないのでロード順への影響はない。

| 旧 | 新 | 理由 |
|---|---|---|
| `04_tabspace.el` | `04_bufferlo.el` | tabspaces は 2026-07-23 に撤去済み。中身は tab-bar + bufferlo |
| `02_vertico.el` | `02_completion.el` | 実態は swiper / vertico / marginalia / consult / consult-dir / embark 一式 |
| `05_editting.el` | `05_editing.el` | スペルミス。あわせて欠けていた `lexical-binding` cookie を追加 |

あわせて `30_test-new.el`(1,451行)から TRAMP 設定を **`32_tramp.el`(1,324行)**
へ分離した。実機検証を終えて「試用中」ではなくなっていたため。

- 節番号は `2-1` 〜 `2-6` のまま残す。この記録と `inits/README.md` が番号で
  参照しているので、振り直すと参照先が消えるだけになる。同じ理由で
  `30_test-new.el` 側のセクション 2 も欠番のままにした
- 分離後の検証: フルロードで `init-loader-error-log` が空、`consult-dir-sources`
  の並び(タブ2本 → 既定 → Remote dirs)、`tramp-completion-function-alist`
  の ssh 4 本、embark の `X`、`find-file-hook` 3 本、`32_tramp.el` の
  byte-compile 警告ゼロを確認

### TRAMP を ELPA 版に上げる仕組み (2026-11-09)

`inits/01_builtin-upgrade.el` を追加。同梱パッケージのうち ELPA の新しい版を
使いたいものを、最低バージョンより古ければ起動時に入れる。今は tramp (2.8 以上)
だけ。Emacs 本体 (mac port 29.4) は据え置きのまま TRAMP 2.8 の改善を得るため。

- leaf の `:ensure t` では上げられない。`package-installed-p` が同梱版を見て
  導入済みと答えるため。ELPA 版の package-desc を `package-install` に渡す
- 01 番台の先頭に置くのは、31/32 が `(require 'tramp)` する前に入れるため。
  後から入れるとそのセッションは古い版のまま動く
- 検証状況と戻し方は `inits/README.md` の 32_tramp.el 節

## 7. 試用中 — 判定待ち

セクション単位で「定着なら NN_name.el へ昇格 / 不要なら削除」する。

### 起点ディレクトリの 2 本立て (2026-11-09)

閲覧中心の運用 (会社で TRAMP 越しに Claude が作ったものを確認する) で、
「ワークスペースごとの起点から数階層たどる」ための登録先を 2 本に整理した。

| 種類 | 登録 (C-f の後) | 削除 | 選ぶ | 保存先 |
|---|---|---|---|---|
| タブ用 | `pr` ルート / `pa` 個別 / `pc` 今の場所 | `pD` (ルートも可) | `f` (旧 `pj`) | var/tab-dirs.eld (タブ名ごと) |
| グローバル | `ga` 個別 / `gc` 今の場所 | `gD` | `gj` | var/global-dirs.eld |

- **判定待ち: `f` にグローバルも出すか**。`pg` で切り替えられる (既定は出す、
  再起動で既定に戻る)。出す場合は「タブ: 名前」「グローバル」の見出しで分かれる。
  使ってみて決めたら `my/tab-dir-jump-include-global` の既定値を固定し、
  `pg` を消すかどうかも決める
- グローバル起点は実在確認をしない。リモートのパスを登録したとき、一覧を出す
  たびに TRAMP の接続が走るのを避けるため
- コードで書く `my/global-dirs` (~/.emacs.local-inits 向け) も残してあり、
  登録した分と合わせて出る (ラベルが重なったら登録した方)
- `C-x C-d` にも「Tab dirs」「Global dirs」として出る

### dired のファイラ化は全体が仮仕様 (2026-08-10)

**目的は Emacs を OS 標準ファイラの代わりに使うこと。** 2026-08-08〜10 に入れた
一式 (`inits/my-utils/my-dired-{mouse,tabs,sidebar,view,open}.el` と
`inits/05_dired.el` の該当部分) は、**実際に使ってみないと良し悪しが判断できない
たぐいのもの**なので、確定仕様として扱わない。特に次の 2 つ:

- **クリック時の挙動** — 左クリックで入る/開く、行頭のマーク桁でマーク、
  ▶ で展開、中クリックで新しいタブ、Alt+クリックでマーク、サイドボタンで戻る/進む
- **拡張子ごとの開き先** — 動画・画像・PDF・Office は OS 既定アプリ、
  html/md は Vivaldi、それ以外は Emacs。打ち消しは `v` と C-u 前置

**今後、実運用で不足している機能と使いづらい点を洗い出してフィードバックする予定。**
それを受けて仕様を変える前提なので、ここに挙げた挙動は「決まったこと」ではない。
現時点で確定しているのは**目的**(ファイラ置き換え)と**キー割り当ての前提**
(§5 の入力環境。身体的制約が根拠なので動かさない)だけ。

判定の観点になりそうなもの: マウスだけで完結するか / キーボードだけでも完結するか /
OS のファイラに戻りたくなる場面が残っていないか / 誤爆する操作が無いか。

### Markdown ビューア (2026-08-10 導入。3 案を併置して使用感を見る)

これまで .md は Emacs に持ち込まず dired から Vivaldi に投げていた。Emacs 内で
読めるようにするため `markdown-mode` を新規導入し、`inits/21_markdown.el` と
`inits/my-utils/my-markdown-{preview,columns,fold}.el` を新設。**閲覧手段を 3 つ
併置している。どれが定着するか分からないので、この時点では 1 つに寄せない。**

| キー | 手段 | 性格 |
|---|---|---|
| `C-c C-v` | `markdown-view-mode` (記法を隠したテキスト表示) | 外部プロセス無しで即座に開く。TRAMP 越しでも動く |
| `C-c C-c x` | pandoc + xwidget で Emacs 内に HTML 描画 | 表・脚注まで忠実。pandoc の起動ぶん遅い |
| `C-c C-c p` | 従来どおりブラウザ (markdown-mode 標準) | |

- `.md` のメジャーモードは **gfm-mode** (GFM 派生)。読む対象が Obsidian vault と
  GitHub のリポジトリで、表・チェックボックスが効く方言が実態に合う。
  pandoc 側の `--from=gfm` と揃えてある
- `markdown-enable-wiki-links` を有効にし Obsidian の `[[...]]` を辿れるようにした
- xwidget 側の CSS は `my/markdown-preview-css`。`prefers-color-scheme` で明暗
  両対応にしてあるのは、xwidget が OS のテーマに従い Emacs のテーマを見ないため
- **dired からクリックしたときの開き先は変えていない** (.md はブラウザのまま)。
  上の 3 手段を使ってみてから決める。変えるなら `my/dired-open-browser-exts`
- 02_packages.el の `display-fill-column-indicator-mode` は markdown から**外した**。
  markdown-mode 導入で初めて生きたが、散文を 70 桁で folding する運用はしておらず
  (`visual-line-mode` で折り返す)、線が何の位置を指すのか分からないだけだった
- **Markdown に無い記法を閲覧モードで 2 つ足している** (2026-08-11)。標準の記法
  ではないので、定着しなければ書いた .md ごと捨てることになる点に注意
  - `::: cols` … `:::` (pandoc の fenced div) を**横並びに組み直す**。Markdown に
    横並びの手段が表しか無いため。overlay で見た目だけ差し替えるので元の
    テキストは変わらない。幅を変えたら `C-c l` で組み直す
  - `<details>` … Notion のトグルリストのように開閉する
- 未確認: **xwidget の実描画は GUI でしか確かめられない**。HTML 生成 (pandoc +
  CSS 差し込み) までは batch で検証済み。macOS の xwidget は不安定という報告が
  あるので、落ちるようなら `C-c C-c p` のブラウザに戻す

判定の観点: view-mode の見た目で足りるか / xwidget を開くまでの待ちが許容できるか /
dired のクリックを Emacs 側に寄せたくなるか。

1. **exec-path-from-shell** (macOS) — GUI Emacs の PATH を fish と一致させる
2. **TRAMP チューニング** — locks 抑止 / vc 無効化 / recentf・save-place の終了時
   ハング対策 / リモートで whitespace auto-cleanup 無効化。
   さらに高速化: ~/.ssh/config に ControlMaster auto + ControlPersist 10m
   2026-07-28: **昇格して `inits/32_tramp.el` へ分離**(節番号 2-1〜2-6 は据え置き)。
   残る実機未確認項目は `inits/README.md` の 32_tramp.el 節を参照
3. **popper** — C-` トグル / M-` 巡回 / C-M-` 種別切替。JIS 配列だとキーが押し
   にくい可能性 → 不評ならキー変更
4. **treesit-auto + eglot** — LSP サーバーは別途 (pyright, typescript-language-server)。
   treesit-autoのautoload不足は `:require t` で解消済み (2026-07-14)
   2026-07-27: **treesit の grammar は現状読めないと確定**。Emacs.app が
   x86_64 (Rosetta) なのに、そこから spawn される `/usr/bin/cc` はネイティブ
   実行のため grammar が arm64 で生成される。dlopen で直接確認:
   `incompatible architecture (have 'arm64', need 'x86_64')`。
   下記 7 の eat と同じ Rosetta 由来で、arm64 Emacs 移行が根治。
   それまで `treesit-auto-install` は nil (インストール提案を出さない)
5. **diff-hl** — fringe に git 変更表示、magit 連動
6. **gt** (旧 go-translate、2024年頃改名) — C-x M-t
7. **terminal比較 (`inits/31_terminal.el`)** — 2026-07-14追加。
   主用途をnative Windows Emacs→TRAMP remote workstationと確定し、既存F12を
   維持したままGhostel (`C-c T g`)、MisTTY (`C-c T m`)、shell+coterm
   (`C-c T c`)を同じremote bufferから比較する。`C-c T r`で採点表、
   `C-c T ?`でHelp。Windows仕事PCでの接続・resize・TUI・日本語・終了処理を
   実機採点してから本採用を決める。
   2026-07-23: eat (NonGNU ELPA 0.9.4) を追加 (`C-c T e`)。macOS local/TRAMP/
   claude等TUIの本命候補として、常用キー `C-t` (`my/eat-here`、default-directory
   でlocal/remoteを判定し接続単位バッファを再利用) も最初から割当。
   native Windows非対応のためコマンド側でガード。
   2026-07-24 (最終結論): **eatフリーズの真因はRosettaライブロックと確定**。
   eatの出力処理は出力キューが空くまでイベントループへ戻らない設計のため、
   Rosetta実行 (x86_64 EmacsをM4で実行) ではfzf/tmux等の連続TUI出力に
   処理が追いつかず永久フリーズする (スタック実測: timer内Lisp実行が
   継続)。シェル種別や設定は無関係で、TUIを動かすまで発症しない。
   - 確定再現手順: eat + zsh + fzf(tm)。x86_64では -Q でも即再現
   - arm64ネイティブでは同手順で正常 (emacs-plus@29 をビルド済み:
     /opt/homebrew/opt/emacs-plus@29、リンクは既存Emacsと衝突するため未実施)
     → **arm64版Emacsへの乗り換えが根治**
   - **misttyは冤罪** (x86_64でも同手順で無事)。TUI用途の本命候補に復帰。
     当初の「misttyも同症状」は検証スクリプト不備による誤判定だった
   - shell/comint (C-t = my/term-here) はTUI描画を解釈しないため安全
   - 対応: my/eat-hereのガードを「darwin + x86_64」条件に精密化 (arm64
     移行で自動解除)、M-x eat直接起動には y-or-n-p 確認 advice
   - 再フリーズ時の救出手順: シェル子プロセスを kill -9 → Emacs へ
     kill -USR2 を連打 (タイマーにエラー注入) → 回復
   - fish補足: fish 4.x は comint (dumb端末) でDA1クエリ応答を10秒待つ
     警告が出る + プロンプト後に空行が入る (comintとの相性、別課題)
   2026-07-24: 上記を受けて **C-t (my/term-here) をmistty/shell分岐に更新**。
   macOSはmistty (fzf/tmuxを捌けることを実証済み)、native Windowsはshellに
   自動分岐。接続単位バッファ (*mistty:scope* / *shell:scope*)。
   仕事PCのWindows実機判定 (C-c T r 採点表) でmisttyが動けば一本化を検討。
   eatはWindows非対応+Rosettaフリーズのためクロス統一の軸から除外
   (arm64移行後もmacOS専用のおまけ扱い)。

8. **bufferlo (GNU ELPA 1.2)** — 2026-07-23移行。tabspaces + 自作 tabspace 群の
   置き換え。GUI で実機確認してから判定する項目:
   - タブ bookmark 運用: hydra `s`/`C-s`/`d` (保存/読込/削除)、`S` 一括保存、
     閉じ時 when-bookmarked 自動保存、起動時 'all 復元
     (定期保存タイマーは 2026-07-30 に無効化。下記参照)
   - `C-;` の Local Buffers ソース最優先表示、`C-r` トグル、`C-f` hydra 新構成
   - レイアウト切替 (同一タブで別名 bookmark をロード) の使用感
   - bufferlo-anywhere-mode は未使用 (素の C-x b はフィルタされない)。
     厳密なフィルタが欲しくなったら試す
   - 旧データ: var/tabspace-sessions/ と var/tabspaces-session.eld は
     動作確認後に手動削除してよい (テストデータのみ)
   2026-07-28 (実機で判明した2点、いずれも対応済み):
   - **タブ bookmark にゴミが溜まる**。終了時の自動保存がタブに居るバッファを
     丸ごと拾うため、テスト保存した "emacs" bookmark の中身が
     `*scratch*` / `" *Minibuf-1*"` / `*Bookmark List*` だけになり、起動の
     たびに中身の無いタブが復元されていた (起動時に `*scratch*` タブが出る
     原因)。`bufferlo-bookmark-buffers-exclude-filters` で再生成できる
     バッファと内部バッファ (先頭が空白の名前) を除外。既存の "emacs"
     bookmark は削除した
   - **重複 load のプロンプトが不親切**。既定の
     `bufferlo-bookmark-tab-duplicate-policy` = `'prompt` は
     "already active: Allow, Clear, Ignore, Raise" を説明無しで出す。
     bufferlo の load は必ず新しいタブを作る (= 今のタブの reload ではない)
     ので、この場面でやりたいのはほぼ「そのタブに行く」。`'raise` に固定した。
     開き直したいときはタブを閉じてから load する
   - 何も保存していない状態なら復元対象ゼロで起動画面のタブ1枚だけになる。
     終了時の 'all 保存も「既に bookmark 名が付いたタブ」を更新するだけで、
     新しい bookmark は作らない
   2026-07-30:
   - **ウィンドウ undo/redo を winner から tab-bar-history-mode へ移した**。
     `tab-bar-history-mode` 自体は移行時 (2026-07-23) から有効だったが、
     `M-w` / `M-s M-w` が `winner-undo` / `winner-redo` のまま残っていて
     機能が繋がっていなかった。winner はフレーム単位で履歴を持つため
     タブ切り替えも構成変化として記録され、別タブに移ってから undo すると
     前タブの構成が今のタブに復元される (tabspaces 時代に自作の winner
     同期を書いていたのはこれを避けるため)。`tab-bar.el` は winner に
     一切触れないので両者は独立に並走していた。キーを
     `tab-bar-history-back` / `-forward` に付け替え、`winner-mode`
     (01_setup.el) は撤去。履歴は `tab-bar-history-limit` (既定 10) 件
   - **定期保存タイマーを無効化** (`bufferlo-bookmarks-auto-save-interval`
     600 → 0。0 が無効値で bufferlo の既定値も 0)。作業中の一時的な
     バッファ構成を 600 秒ごとに bookmark へ焼き込んでしまうため。
     保存タイミングは終了時 ('all) とタブ閉じ時 (when-bookmarked) に限定し、
     任意の時点で残したいときは hydra の `s` / `S` で明示保存する

### パッケージ追加と死にコード掃除 (2026-07-28)

**追加**

- **helpful** — `30_test-new.el` の popper 設定が `helpful-mode` を指していたのに
  未インストールで、あの指定はずっと空振りしていた。
  - キーは `help-map` に直接束ねる。`C-h` は 94_keybinds.el:36 の `bind-keys*`
    (override-global-map) で `delete-backward-char` に潰してあるため、
    `C-h f` 形式では**永久に届かない**。生きているのは `<f1>` 側だけ
  - **leaf の `:bind` でマップ指定をしてはいけない**。`leaf-keys` が
    `:package helpful` 付きに展開され、bind-key 側が「helpful がロードされる
    まで待つ」eval-after-load になる。遅延ロードなので誰もロードせず、
    `<f1> f` が `describe-function` のままだった (実測)。`:init` の
    `bind-keys` で束ねる
  - 同じ理由で **`C-h B` (embark-bindings, 02_completion.el:87) も死んでいる**。
    使いたければ `<f1> B` に移すこと
- **doom-modeline** — `init.el:62` の `doom-modeline-bar` の `:custom-face` だけが
  あって本体が無く、これも空振りしていた。`inits/03_modeline.el` を新設。
  - `01_setup.el` の総行数表示 (`my-mode-line-format` → `mode-line-position`)
    は削除。doom-modeline は `mode-line-format` ごと差し替えるので効かない。
    同じことは `doom-modeline-total-line-number` で表現する
  - **リモート git 表示 (32_tramp.el 2-5 節) の出力先を `vc-mode` から
    `mode-line-misc-info` へ変更**。doom-modeline の vcs セグメントは vc-mode の
    文字列を出さず、`vc-backend` が backend を返したときだけ自前で組み立て直す
    (doom-modeline-segments.el:699-700)。TRAMP 設定が `vc-ignore-dir-regexp` に
    `tramp-file-name-regexp` を足しているのでリモートでは vc-backend が必ず
    nil → doom-modeline では確実に消えていた。misc-info なら素のモードラインと
    doom-modeline の両方が表示する (bufferlo も同じ変数に同じ形で登録している)
  - nerd-icons のフォントは `Symbols Nerd Font Mono` が既定だが、この Mac には
    `MesloLG* Nerd Font` しか入っていない。入っているファミリを探して使い、
    無ければ `doom-modeline-icon` を nil に落とす (Windows 機を想定)

**掃除**

- `02_packages.el` の `company` ブロック (`:disabled t` の 61 行) を削除。
  corfu へ一本化済みで、elpa にも実体が無かった
- 設定を失っていたパッケージ実体を削除:
  tabspaces / color-moccur / grep-a-lot / key-chord / smart-tab / esup /
  noflet / fill-column-indicator (いずれも逆依存ゼロを確認)
- `01_setup.el` の `frame-title-format`: 上の行をコメントアウトしたときに
  `format` の引数だけが残っていた (byte-compile 警告)。`"%f"` に直した

**§8 の「不要になったパッケージ実体の掃除」はこれで完了。**
ivy / swiper と visual-regexp は使用中なので残す。

## 8. 未対応・保留リスト(次回レビューの候補)

- [x] 別ディレクトリ問題の本命対応: **bookmark 運用で整備 (2026-07-04)**。
      dired で C-x r m → ディレクトリをブックマーク、C-x r b (consult-bookmark、
      プレビュー付き) でジャンプ。consult-dir (C-x C-d) にもブックマークが出る。
      あわせて dired/dirvish を拡充: C-x C-j (dired-jump)、dwim-target、ゴミ箱削除、
      dired-mode-map に a (quick-access) / "/" (narrow) / s (quicksort) / H (履歴) /
      E (OSで開く) / l (find-file)。
      (my/global-dirs の ~/.emacs.local-inits setq 案は不採用のまま保留)
- [x] bookmark のタブ/レイアウトスコープ化 **(2026-07-04)**。
      tabspace-bookmark-util.el 新設: bookmark-set 時に現タブ名・現レイアウト名を
      props (tabspace / tabspace-layout) へ自動記録し、hydra (C-f) の
      bj (現タブ) / bl (現レイアウト) / bm (登録) でスコープ付きジャンプ。
      「現在のレイアウト」は save/load-layout の直近の名前を
      tabspace-util.el の my/tabspace--active-layout で追跡 (起動直後は nil)。
      保存先は従来どおりグローバル1ファイルで C-x r b は全件のまま。
      既存 bookmark はどのタブにも属さないグローバル扱い。
- [x] `M-.` の競合を解消 **(2026-07-14)**。`xref-find-definitions` へ戻し、
      xrefの定義・参照候補表示を `consult-xref` へ統一。
- [x] tabspaces 組み込みセッション自動復元と自作セッション機構の二重管理
      **(2026-07-23 解消)**。tabspaces と自作セッション/レイアウト/winner 同期
      (tabspace-util.el)・ダッシュボード UI (tabspace-list-ui.el) を全撤去し、
      bufferlo のタブ bookmark に一本化 (`refactor/tabspaces-to-bufferlo`)。
      - セッション/レイアウト = タブ bookmark。レイアウトは
        「タブ名/レイアウト名」(例 work/dev) の別名保存で表現する
      - winner タブ同期 → 標準 tab-bar-history-mode (copy-tree の vector 共有
        バグも同時解消)。日本語タブ名のセッションファイル衝突も消滅
      - 起動画面 → bookmark-bmenu-list (B-Tab 行を RET で復元)
      - dir-util は tab-dir-util.el として独立 (var/tab-dirs.eld)、bookmark
        スコープは tab-bookmark-util.el (アクティブタブ bookmark 名を参照)
- [ ] custom-file = null-device の副作用: package-selected-packages が保存されず
      package-autoremove / 新マシン一括導入が機能しない
- [x] 不要になったパッケージ実体の掃除(key-chord, smart-tab, color-moccur,
      grep-a-lot, esup, noflet, fill-column-indicator, tabspaces)
      **(2026-07-28 完了)**。**ivy/swiper は削除しないこと**(C-s で使用中)
- [ ] whitespace-action auto-cleanup はローカルでも共有リポジトリでは diff 汚染の
      リスク(現状リモートのみ無効化)
- [ ] 05_editing.el の isearch-mode-map C-t (visual-regexp-steroids) は C-s が
      swiper のため実質死にバインド
- [ ] magit をリモートで開くと status 1 回で 89 往復 (疑似リモート実測、2026-11-11)。うち 23 往復は `magit--git-insert` が git 1 回ごとにリモートに stderr 用の一時ファイルを作って消す分。Windows はタグ・未 push・未 pull の節を既に間引いている (06_magit.el)。リモートで magit を常用するなら、リモートのときだけ一時ファイルを使わない advice を検討
- [ ] Windows に pandoc が無く `C-c C-c p` が使えない (#10)。`winget install JohnMacFarlane.Pandoc` で入る。リモートの md でも手元の pandoc を探す (markdown-mode は `executable-find` を REMOTE なしで呼ぶ)
- [ ] dired の中では `C-t` が image-dired の前置キーで `my/term-here` が動かない (#9)。`C-t e` は `image-dired-thumbnail-storage` が void のエラー
- [ ] `C-c C-c x` の XWIDGETS 無しのメッセージの先頭に `if:` が付く (#10)
- [ ] embark の `M-o X` (接続キャッシュの削除) で `tramp-recentf-cleanup` が走り、存在しない手元のファイルが recentf から外れる (#9)
- [ ] インストール済みだが古いもの: minor-mode-hack, viewer 等は動いているので現状維持

## 9. 検証方法(この修正で使ったコマンド)

2026-07-14のP0修正後、`init-loader-error-log` が空であること、`M-.` と
`consult-xref` の配線、`global-treesit-auto-mode`、
`init-loader-show-log-after-init=error-only` をバッチで確認済み。
GUIでの操作感は次回の通常起動時に確認する。

```sh
# フルロード + init-loader エラーログ確認(新パッケージも自動インストールされる)
emacs --batch -l ~/.emacs.d/init.el \
  --eval '(princ (concat "ERRORS:\n" (or (init-loader-error-log) "") "\n"))'

# 括弧整合性のみの簡易チェック
emacs --batch --eval '(with-temp-buffer (insert-file-contents "FILE") (emacs-lisp-mode) (check-parens))'
```

- init-loader はファイル単位でエラーを握って続行するため、起動できても
  エラーログの確認が必須。
- MELPA のパッケージ名は変わることがある(go-translate → gt で実際に遭遇)。
  `package-archive-contents` で存在確認してから leaf を書く。

## 10. 参考リンク

- consult#318 (n/N 移動の要望・却下): https://github.com/minad/consult/issues/318
- consult#417 (swiper-isearch 相当の要望): https://github.com/minad/consult/issues/417
- emacs-bedrock「consult-line を isearch 代替に勧めるのをやめては」:
  https://lists.sr.ht/~ashton314/emacs-bedrock/%3CCAKdxknyKAd4fjOWw=MXpjFeqHHgXaDpZ=N2wfjZsNnhN_VGVpg@mail.gmail.com%3E
- isearch-mb: https://elpa.gnu.org/packages/isearch-mb.html
