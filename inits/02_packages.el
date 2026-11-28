;;; 02_packages.el --- 各種パッケージ設定 -*- lexical-binding: t; -*-
(leaf windmove
  :tag "builtin"
  ;; 矢印でwindow移動
  ;; (setq windmove-wrap-around nil)
  ;; (windmove-default-keybindings)
  :bind
  ("M-<right>" . windmove-right)
  ("M-<left>"  . windmove-left)
  ("M-<up>"    . windmove-up)
  ("M-<down>"  . windmove-down)
)

(leaf viewer
  :ensure t
  :blackout t
  ;; :require t
  :custom
  (view-read-only . t)
  (view-mode-by-default-regexp . "\\.log$\\|\\.data$")

  :config
  ;; モードライン/背景/カーソル/hl-line の色付けは 03_view-visual.el に一本化
  (viewer-stay-in-setup)
  :bind ((:view-mode-map
          ("h" . backward-char)
          ("l" . recenter-top-bottom)
          ("o" . other-window)
          ("J" . next-line)
          ("K" . previous-line)
          ("G" . View-goto-percent)
          ("j" . View-scroll-line-forward)
          ("k" . View-scroll-line-backward)
          ("b" . View-scroll-half-page-forward)
          ("u" . View-scroll-half-page-backward)
          ("SPC" . View-scroll-page-backward)
          ))
  )

;; !! この上の viewer leaf の :bind は現状ひとつも効いていない !!
;; leaf の :bind は (with-eval-after-load 'viewer ...) に展開されるが、viewer は
;; :require していないうえ誰も呼ばないので最後までロードされない。
;; 実測 (emacs --batch -l init.el 直後):
;;   featurep viewer = nil / h = describe-mode / SPC = View-scroll-page-forward
;;   j k J G l = nil (未割り当て)
;; つまり h=backward-char などの vim 風バインドは一度も有効になっていない。
;; 有効化する場合は viewer leaf に :require t を足す (viewer-stay-in-setup も
;; 同時に効き始めるので挙動が変わる)。
;;
;; 下の view (組み込み) への :bind は viewer のロード有無に関係なく効く。
(leaf view
  :bind ((:view-mode-map
          ;; DEL の既定は View-scroll-page-backward。選択して BS で消そうとすると
          ;; 静かに 1 画面戻ってしまい事故るので、理由を知らせるだけにする。
          ;; 後方スクロールは既定の S-SPC に残る。定義は 03_view-visual.el。
          ("DEL" . my/view-refuse-edit)
          ;; C-h はこの設定では delete-backward-char (実質の BS)。view-mode-map では
          ;; 未定義でグローバルに落ち、read-only エラーになるが ring-bell-function が
          ;; ignore なので音も光も出ず「何も起こらない」ように見える。同じ扱いにする。
          ("C-h" . my/view-refuse-edit))))

(leaf avy
  :ensure t
  :bind
  ("C-:" . avy-goto-char)
  ("M-g l" . avy-goto-line)
  ("M-g w" . avy-goto-word-1)
  ("M-g r" . avy-mark-region)
  ("M-s j" . avy-goto-char-timer)
  )

;; js/json/css は組み込みモード (treesit 移行は 30_test-new.el を参照)
(leaf web-mode
  :ensure t
  :defun web-mode-map
  :mode "\\.html?\\'" "\\.php\\'"
  :custom ((web-mode-markup-indent-offset . 2)
           (web-mode-css-indent-offset . 2)
           (web-mode-code-indent-offset . 2)
           (web-mode-indentless-elements . '("code" "pre" "textarea" "style"))
           (web-mode-offsetless-elements . '("html" "body" "tbody" "head")))

  :bind ((:web-mode-map
         ("C-c /" . web-mode-element-close)
         ("C-c a" . web-mode-element-beginning)
         ("C-c e" . web-mode-element-end)
         ("C-c i" . web-mode-element-insert)
         ("C-c n" . web-mode-element-next)
         ("C-c p" . web-mode-element-previous)))
  ;; 要素の移動は C-c のあと n / p / a / e の連打で続ける (repeat-mode、05_editing.el)。
  ;; 以前は smartrep で書いていたが、smartrep は入っておらず web-mode を読んだ時点で
  ;; エラーになっていた (.html を Emacs で開けなかった。2026-11-28 に置き換え)。
  ;; 連打の仕組みは repeat-mode に揃っているので、別パッケージを足して戻さない。
  :defer-config
  (defvar-keymap my/web-mode-element-repeat-map
    :doc "web-mode の要素移動を n / p / a / e の連打で続けるための repeat-map。"
    :repeat t
    "n" #'web-mode-element-next
    "p" #'web-mode-element-previous
    "a" #'web-mode-element-beginning
    "e" #'web-mode-element-end)
  )

(leaf highlight-indent-guides
  :ensure t
  ;;   ;; (defface highlight-indent-guides-odd-face "highlight-indent-guides")
  ;;   ;; :preface (defface highlight-indent-guides-odd-face "highlight-indent-guides")
  ;;   ;; :defvar (highlight-indent-guides . highlight-indent-guides-odd-face)
  :hook
  (((python-mode-hook web-mode-hook) . highlight-indent-guides-mode))
  :custom
  (highlight-indent-guides-method . 'column)
   ;; (highlight-indent-guides-method . 'character)

  ;; (highlight-indent-guides-auto-enabled . t)
   (highlight-indent-guides-responsive . 'top)
   (highlight-indent-guides-delay . 0)
   ;; (highlight-indent-guides-character . ?\|)
   (highlight-indent-guides-auto-odd-face-perc . 15)
   (highlight-indent-guides-auto-even-face-perc . 15)
   ;; (highlight-indent-guides-auto-character-face-perc . 15)

  :custom-face
  (highlight-indent-guides-odd-face . '((t (:background "#666666"))))
  (highlight-indent-guides-even-face . '((t (:background "#666666"))))
  (highlight-indent-guides-top-even-face . '((t (:background "#888866"))))
  (highlight-indent-guides-top-odd-face . '((t (:background "#888866"))))
  :config
  ;; (highlight-indent-guides-mode t)
  (defun my-highlighter (level responsive display)
    (if (> 1 level)
        nil
      (highlight-indent-guides--highlighter-default level responsive display)))

  (setq highlight-indent-guides-highlighter-function 'my-highlighter)
  )

(leaf crux
  :ensure t
  ;; M-o は 02_completion.el で embark-act に割り当てるためここでは外す
  ;; (crux-smart-open-line は 94_keybinds.el の C-@ に割り当て済み)
  :bind (("C-a" . crux-move-beginning-of-line)
         ("<home>" . crux-move-beginning-of-line)
         ("M-O" . crux-smart-open-line-above)
         ("<f11>" . crux-transpose-windows))
  ;; :config ではなく :init に置く。:config は crux がロードされるまで走らないので、
  ;; **その日はじめての C-a には advice が効かない** (実測で advice-member-p が nil
  ;; だった)。advice-add は関数が未定義でも登録できるので先に張っておく。
  :init
  (define-advice crux-move-beginning-of-line
      (:around (orig arg) my/visual-line-aware)
    "`visual-line-mode' のときは表示行の先頭へ動く。

`crux-move-beginning-of-line' は `back-to-indentation' で**論理行**の先頭に動く。
折り返しのあるバッファでは、折り返された行の途中から押すと画面のずっと上にある
論理行頭へ飛んでしまい、カーソルを見失う (markdown の閲覧モードで顕在化した)。
`visual-line-mode' が C-a を `beginning-of-visual-line' へリマップしているのに
効かないのは、こちらがグローバルに束縛して上書きしているため。

表示行頭に既にいるときだけ本来の動作 (インデント位置 ⇄ 論理行頭) に落とす。

着いた先が不可視テキスト (記法を隠しているバッファなど) だったら、可視な文字まで
送る。**不可視位置に置いたポイントはカーソルを動かさない**ので、押しても何も
起きていないように見えてしまう (実測で C-a の前後とも画面座標が同じだった)。"
    (if (bound-and-true-p visual-line-mode)
        (let ((origin (point)))
          (beginning-of-visual-line)
          (while (and (< (point) origin) (invisible-p (point)))
            (goto-char (next-single-char-property-change
                        (point) 'invisible nil origin)))
          (when (= origin (point))
            (funcall orig arg)))
      (funcall orig arg))))

(leaf comment-dwim-2
  :ensure t
  :bind (("M-;" . comment-dwim-2)))

(leaf visual-regexp-steroids
  :ensure t
  :bind (("M-%" . query-replace-regexp)
         ("C-c m" . vr/mc-mark)
         (isearch-mode-map
          ("C-t" . isearch-toggle-regexp)))
  :setq ((vr/engine . 'python)))

(leaf which-key
  :ensure t
  :blackout t
  :config
  ;; hydra の複数打鍵のヘッド (C-f の pr / pD など) は "hydra-buffer-primary/my/..."
  ;; という名前のコマンドになり、which-key の説明欄 (27 桁) では肝心の後半が
  ;; 切れて読めない。先頭の "hydra-名前/" と、抜けるヘッドに付く末尾の
  ;; "-and-exit" を落として本体のコマンド名だけ出す (2026-11-09)。
  ;; leaf の :config は即時実行なので、変数に触るのは which-key-mode (autoload) で
  ;; 本体を読み込んだ後にする。先に触ると void-variable で which-key-mode ごと落ちる。
  (which-key-mode 1)
  (add-to-list 'which-key-replacement-alist
               '((nil . "\\`hydra-[^/]+/\\(.*?\\)\\(?:-and-exit\\)?\\'") . (nil . "\\1"))))

;; helpful: 組み込みの describe-* を置き換える help バッファ。
;; ソース・引数・キーバインド・呼び出し元・値の由来を 1 画面にまとめる。
;; popper (30_test-new.el) の対象に helpful-mode を入れてあるので、
;; ここで入れて初めてあの指定が効く。
;;
;; ★ "C-h f" ではなく help-map に直接載せる理由
;;   C-h は 94_keybinds.el:36 の bind-keys* (override-global-map) で
;;   delete-backward-char に潰してある。C-h から始まるキーは何を割り当てても
;;   届かないので、生きている方の help プレフィックス <f1> 経由で使う。
;;   help-map に載せれば <f1> f / <f1> v で届き、C-h を戻したくなった日には
;;   そのまま C-h f でも使える。
;; ★ :bind ではなく :init の bind-keys を使う理由
;;   leaf の :bind でマップを指定すると `leaf-keys' が :package 付きで展開され、
;;   bind-key 側が「そのパッケージがロードされるまで待つ」eval-after-load に
;;   なる。helpful は遅延ロードなので誰もロードせず、キーが永久に当たらない
;;   (実測: <f1> f が describe-function のままだった)。
;;   helpful-* は package.el の autoload で既に fboundp なので、
;;   help-map へ直接束ねてよい。
(leaf helpful
  :ensure t
  :init
  (bind-keys :map help-map
             ("f" . helpful-callable)   ; 関数・マクロ (describe-function の代替)
             ("v" . helpful-variable)
             ("k" . helpful-key)
             ("x" . helpful-command)    ; interactive なコマンドだけに絞る
             ("." . helpful-at-point))) ; カーソル位置のシンボル

(leaf beacon
  :ensure t
  :blackout t
  :custom
  (beacon-color . "white")
  (beacon-blink-when-window-scrolls . nil)
  :config
  (beacon-mode 1))

;; fill-column 位置の縦線 (fci-mode は廃止された古いパッケージなので組み込みで代替)
;;
;; markdown からは外した (2026-08-11)。markdown-mode が入るまでこのフックは
;; 死んでいて、入れた途端に 70 桁の縦線が本文の右に立った。散文を 70 桁で folding
;; する運用はしておらず (`visual-line-mode' で折り返す)、線が何の位置を指すのか
;; 分からないだけだったため。
(leaf display-fill-column-indicator
  :tag "builtin"
  :hook (git-commit-mode-hook . display-fill-column-indicator-mode))

(leaf minor-mode-hack              ;;;マイナーモード衝突を解決する
  :ensure t)

;; モードラインの整理 (blackout)
(leaf eldoc :blackout t)
(leaf abbrev :blackout t)
(leaf paredit :ensure t :blackout " Pe")


(leaf rainbow-delimiters
  :ensure t
  :defun (rainbow-delimiters-using-stronger-colors)
  :hook (((prog-mode-hook python-mode-hook). rainbow-delimiters-mode)
         (emacs-startup-hook . rainbow-delimiters-using-stronger-colors))
  :config
  (require 'color)
  (rainbow-delimiters-mode t)
  (defun rainbow-delimiters-using-stronger-colors ()
    (interactive)
    (cl-loop
     for index from 1 to rainbow-delimiters-max-face-count
     do
     (let ((face (intern (format "rainbow-delimiters-depth-%d-face" index))))
       (cl-callf color-saturate-name (face-foreground face) 30))))
  )

(leaf rainbow-mode
  :ensure t
  :hook (emacs-lisp-mode-hook web-mode-hook css-mode-hook))


(leaf yasnippet
  :ensure t
  :blackout " Ys"
  ;; :require yasnippet-config
  :config
  (setq yas-snippet-dirs
        '("~/.emacs.d/snippets/mysnippets"
          "~/.emacs.d/snippets/yasnippets"
          "~/.emacs.d/snippets/snippets"))
  (yas-global-mode 1)
  :bind* (("C-x i y" . yas/register-oneshot-snippet)
          ("C-x y" . yas/expand-oneshot-snippet)
          ;; :bind ((yas-minor-mode-map
          ("C-x i i" . yas-insert-snippet)
          ("C-x i n" . yas-new-snippet)
          ("C-x i v" . yas-visit-snippet-file)
          ("C-<tab>" . yas/expand))
  :hydra ((hydra-yas-primary
           (:hint nil)
           "yas-primary"
           ("i" yas-insert-snippet)
           ("n" yas-new-snippet)
           ("v" yas-visit-snippet-file))
          (hydra-yas
           (:color blue :hint "a")
           "
              ^YASnippets^
--------------------------------------------
  Modes:    Load/Visit:    Actions:

 _g_lobal  _d_irectory    _i_nsert

 _m_inor   _f_ile         _t_ryout
 _e_xtra   _l_ist         _n_ew
         _a_ll
"
           ("d" yas-load-directory)
           ("e" yas-activate-extra-mode)
           ("i" yas-insert-snippet)
           ("f" yas-visit-snippet-file :color blue)
           ("n" yas-new-snippet)
           ("t" yas-tryout-snippet)
           ("l" yas-describe-tables)
           ("g" yas/global-mode)
           ("m" yas/minor-mode)
           ("a" yas-reload-all)))

  )

;; company は corfu に置き換え済み。`:disabled t` を外せば再有効化可能。
;; 補完スタイル: スペース区切りで順不同・複数語マッチ (in-buffer / minibuffer 共通)
(leaf orderless
  :ensure t
  :init
  (setq-default completion-styles '(orderless basic)
                completion-category-defaults nil
                completion-category-overrides '((file (styles basic partial-completion))))
  :config
  ;; スペースを「AND 検索の区切り」として確実に認識させる設定
  (setq orderless-component-separator #'orderless-escapable-split-on-space)
  (setq orderless-smart-case t))

(leaf savehist
  :tag "builtin"
  :config
  (savehist-mode 1))

;; corfu: 軽量な in-buffer 補完 UI (child-frame popup)。
(leaf corfu
  :ensure t
  :hook (after-init-hook . global-corfu-mode)
  :custom
  (completion-ignore-case . nil)
  (corfu-auto . t)              ; 自動発火
  (corfu-auto-delay . 0.1)
  (corfu-auto-prefix . 2)
  (corfu-cycle . t)             ; 候補リストを wrap around
  (corfu-preselect . 'prompt)   ; 入力を優先
  (corfu-popupinfo-delay . 0.5) ; ドキュメント表示の遅延
  (corfu-indexed-start . 1)     ; インデックス表示を 1 から開始
  (corfu-quit-at-boundary . nil) ; 境界で補完を終了しない (orderless用)
  (corfu-separator . ?\s)          ; 区切り文字をスペースに設定
  :preface
  (defun my-corfu-indexed-insert (n)
    "インデックス N の候補を選択して挿入する。"
    (interactive)
    (let ((index (+ corfu--scroll n)))
      (when (and (>= index 0) (< index corfu--total))
        (setq corfu--index index)
        (corfu-insert))))
  :config
  (setq-default completion-ignore-case nil)
  (require 'corfu-indexed)
  (require 'corfu-popupinfo)
  (require 'corfu-history)
  (corfu-indexed-mode 1)        ; インデックス数字を表示
  (corfu-popupinfo-mode 1)      ; ドキュメントのポップアップを表示
  (corfu-history-mode 1)        ; 履歴を有効化
  (with-eval-after-load 'savehist
    (add-to-list 'savehist-additional-variables 'corfu-history))
  ;; 独自入力よりバッファ移動を優先するため、リマップと直接バインドを無効化
  (with-eval-after-load 'corfu
    (define-key corfu-map [remap next-line] nil)
    (define-key corfu-map [remap previous-line] nil)
    (define-key corfu-map [down] nil)
    (define-key corfu-map [up] nil)
    (define-key corfu-map (kbd "<down>") nil)
    (define-key corfu-map (kbd "<up>") nil))
  :custom-face
  (corfu-current . '((t (:foreground "#a1ffcd" :background "#007771"))))
  :bind
  (:corfu-map
   ("SPC" . corfu-insert-separator) ; スペースで区切り文字を入力
   ("<return>" . nil)           ; RET で確定しない
   ("RET" . nil)
   ([down] . nil)               ; 矢印下で候補を選択しない
   ([up] . nil)                 ; 矢印上で候補を選択しない
   ("<down>" . nil)
   ("<up>" . nil)
   ("M-j" . corfu-next)
   ("M-k" . corfu-previous)
   ("M-n" . corfu-scroll-up)    ; PageDown (次ページ)
   ("M-p" . corfu-scroll-down)  ; PageUp (前ページ)
   ("M-L" . corfu-complete)
   ("<tab>" . corfu-expand)
   ;; M-1 〜 M-9 でインデックスを選択して確定
   ("M-1" . #'(lambda () (interactive) (my-corfu-indexed-insert 0)))
   ("M-2" . #'(lambda () (interactive) (my-corfu-indexed-insert 1)))
   ("M-3" . #'(lambda () (interactive) (my-corfu-indexed-insert 2)))
   ("M-4" . #'(lambda () (interactive) (my-corfu-indexed-insert 3)))
   ("M-5" . #'(lambda () (interactive) (my-corfu-indexed-insert 4)))
   ("M-6" . #'(lambda () (interactive) (my-corfu-indexed-insert 5)))
   ("M-7" . #'(lambda () (interactive) (my-corfu-indexed-insert 6)))
   ("M-8" . #'(lambda () (interactive) (my-corfu-indexed-insert 7)))
   ("M-9" . #'(lambda () (interactive) (my-corfu-indexed-insert 8)))))


;; アイコン表示
(leaf kind-icon
  :ensure t
  :after corfu
  :custom
  (kind-icon-default-face . 'corfu-default) ; corfuの背景に合わせる
  :config
  (add-to-list 'corfu-margin-formatters #'kind-icon-margin-formatter))

;; cape: capf を拡張するヘルパー集。
;; `cape-file' で文字列内のファイルパス補完 (company-files 相当) を復活させる。
;; `:init' に置くのは、cape.el が遅延ロードされる前に capf リストへ
;; 関数シンボルを登録しておく必要があるため (:config は load 後実行)。
(leaf cape
  :ensure t
  :init
  ;; add-hook は default value を変更する (add-to-list は current-buffer の
  ;; buffer-local 値を触ることがあるため避ける)。abnormal hook である
  ;; `completion-at-point-functions' に対する正規の登録方法。
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file))

(leaf recentf-ext
  :ensure t
  :config
  (setq recentf-max-saved-items 1000)   ;; recentf に保存するファイルの数
  (setq recentf-exclude ;; recentfに含めいないファイルの指定
        '(".recentf"
          ".ido.*"
          ".ipa"))
  ;; cleanup は全エントリを stat するため、TRAMP のリモートファイルが
  ;; 履歴にあると終了時にハングする。cleanup 自体を行わない。
  (setq recentf-auto-cleanup 'never)
  (recentf-mode 1))

;; grep は consult-grep / consult-ripgrep (M-s g / M-s r) に一本化。
;; wgrep: grep/embark-export した結果バッファを直接編集して一括置換する。
;; 使い方: consult-ripgrep → embark-export (C-. E 相当) → e で編集開始 → C-c C-c で適用
(leaf wgrep
  :ensure t
  :custom
  (wgrep-auto-save-buffer . t))

(leaf open-junk-file
  :ensure t
  :config
  (setq open-junk-file-format "~/junk/%Y-%m-%d-%H.")
  (setq ediff-window-setup-function 'ediff-setup-windows-plain))

(leaf ace-window
  :ensure t
  :bind ("C-x o" . ace-window)
  :custom
  (aw-keys . '(?a ?s ?d ?f ?g ?h ?j ?k ?l))
  :custom-face
  (aw-leading-char-face . '((t (:height 4.0 :foreground "#f1fa8c"))))
  )


(leaf eww
  :custom
  (eww-search-prefix . "https://www.google.com/search?q=")
  :bind
  (eww-mode-map
   ("j" . next-line)
   ("k" . previous-line))
  )


(leaf ahk-mode
  :ensure t)

(require 'my-defuns)
;; ブラウザで開く (C-c b / dired の W / embark の u)。キーは各所で割り当てる
(require 'my-open-browser)

(provide '02_packages)

