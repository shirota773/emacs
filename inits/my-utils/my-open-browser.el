;;; my-open-browser.el --- ファイルをブラウザに渡す -*- lexical-binding: t; -*-

;; html / md は Emacs で開くのが既定 (2026-11-28)。dired のクリックで Vivaldi に
;; 飛ばしていたが、編集したいときに毎回打ち消すことになり使いにくかった。
;; ブラウザで見たいときだけ、自分で選んで送る。入口は 3 つ:
;;
;;   C-c b      訪問中のバッファ (dired ならポイント下) をブラウザで開く
;;   W (dired)  同上。dired 標準の W (browse-url-of-dired-file) を置き換える
;;   M-o u      find-file などの候補をブラウザで開く (embark)
;;
;; ブラウザへは `browse-url-of-file' を使わずに渡す。
;; - macOS の open は file:// URL を「拡張子の既定アプリ」で開くので、.md は
;;   エディタに吸われる。確実にブラウザへ渡すにはブラウザを名指しする
;; - `browse-url' の既定のハンドラは .html で終わらない file:// URL を
;;   `browse-url-emacs' で Emacs に開く (md がブラウザに行かない)
;; - リモートの一時コピーの記録 `browse-url-temp-file-name' がバッファローカルで
;;   残り、同じバッファから 2 つ目を開くと ftp://... の URL になる
;; 手元に一時コピーを作ってから `my/open-externally' に渡せば、どれも起きない。

(require 'my-defuns)

(defcustom my/browser-app (and (eq system-type 'darwin) "Vivaldi")
  "ブラウザで開くときに名指しするアプリ。nil なら拡張子の既定アプリに委ねる。
値は `my/open-externally' の APP に渡す (macOS はアプリ名、Windows は実行ファイル名)。
nil のとき .md がどこに開くかは OS の関連付けで決まる (macOS ではエディタ)。
既定ブラウザを変えたらここも変える。機種ごとに違うなら ~/.emacs.local-inits で setq する。"
  :type '(choice (const :tag "OS の既定アプリに委ねる" nil) string)
  :group 'browse-url)

(defvar my/open-browser--temp-files nil
  "ブラウザに渡すために作ったリモートファイルの一時コピー。終了時に消す。")

(defun my/open-browser--delete-temp-files ()
  "`my/open-browser--temp-files' を消す。`kill-emacs-hook' 用。"
  (dolist (f my/open-browser--temp-files)
    (ignore-errors (delete-file f)))
  (setq my/open-browser--temp-files nil))

(add-hook 'kill-emacs-hook #'my/open-browser--delete-temp-files)

(defun my/open-browser--local-file (file)
  "FILE が手元にあれば絶対パスを、リモートなら手元の一時コピーのパスを返す。
一時コピーは拡張子を保つ (tramp.XXXXXX.html) ので、関連付けはそのまま効く。
単体のコピーなので、相対パスの CSS や画像は出ない。"
  (if (not (file-remote-p file))
      (expand-file-name file)
    (let ((copy (file-local-copy file)))
      (push copy my/open-browser--temp-files)
      copy)))

(defun my/open-in-browser (file)
  "FILE をブラウザ (`my/browser-app'、nil なら既定アプリ) で開く。
embark (M-o u) からも呼ぶ。interactive spec の \"f\" は embark が対象を流し込むのに要る。"
  (interactive "fファイル: ")
  (when (file-directory-p file)
    (user-error "フォルダはブラウザで開けません: %s" file))
  (my/open-externally (my/open-browser--local-file file) my/browser-app))

(defun my/open-in-browser-dwim ()
  "現在の対象をブラウザで開く。dired ならポイント下、そうでなければ訪問中のファイル。
ブラウザはディスク上の内容を読むので、未保存の変更があれば先に保存を尋ねる。"
  (interactive)
  (my/open-in-browser (my/open-externally--current-file)))

(provide 'my-open-browser)
;;; my-open-browser.el ends here
