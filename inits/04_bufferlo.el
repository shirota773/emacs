;;; 04_bufferlo.el --- tab-bar / bufferlo 設定 -*- lexical-binding: t; -*-
;; タブローカルなバッファリストとタブ bookmark (セッション/レイアウト) は
;; bufferlo に任せる。旧 tabspaces + 自作セッション/レイアウト/winner 同期
;; (tabspace-util.el) からの移行 (2026-07-23)。
;;   - セッション/レイアウト = タブ bookmark。レイアウトは
;;     「タブ名/レイアウト名」の別名保存で表現する
;;   - タブ内のウィンドウ履歴は tab-bar-history-mode (標準)
(require 'tab-dir-util)
(require 'tab-bookmark-util)

(leaf tab-bar
  :init
  ;; 値の形式は Emacs 29 が (PIXELS COLUMNS)、30+ が ((PIXELS) COLUMNS)。
  ;; 形式を誤ると redisplay 中の幅計算が黙って失敗し、tab-bar-lines が 0 に
  ;; 戻されてタブバーが一切表示されなくなる (macOS で長年の非表示の真因)。
  ;; leaf の :custom は値の式を評価できないため setq で分岐する。
  (setq tab-bar-auto-width-min (if (>= emacs-major-version 30) '((10) 2) '(10 2)))
  (setq tab-bar-auto-width-max (if (>= emacs-major-version 30) '((100) 10) '(100 10)))
  :custom
  (tab-bar-auto-width . t)
  ;; 1 (2タブ以上で表示) は復元経路で tab-bar-lines の再計算が漏れると
  ;; 非表示のままになる (emacs-mac で確認済み)。常時表示に固定する。
  (tab-bar-show . t)
  ;; 既定の先頭にある tab-bar-format-history (履歴の < > ボタン) を外す。
  ;; 使う場面が無く、戻る/進むは M-w / M-s M-w (94_keybinds.el) で足りる。
  (tab-bar-format . '(tab-bar-format-tabs tab-bar-separator tab-bar-format-add-tab))
  :custom-face
  (tab-bar . '((t (:inherit default))))
  (tab-bar-tab . '((t (:foreground "yellow" :weight bold :box nil))))
  (tab-bar-tab-inactive . '((t (:foreground "gray60" :box nil))))
  :bind
  ("C-c t" . tab-bar-switch-to-tab)
  :config
  (tab-bar-mode 1)
  ;; タブごとのウィンドウ構成履歴 (自作 winner 同期の後継)
  (tab-bar-history-mode 1))

(leaf bufferlo
  :ensure t
  ;; 起動時復元フックは init 読み込み中 (after-init-time が nil のうち) に
  ;; bufferlo-mode を有効化した場合しか登録されないため、遅延せず即ロードする
  :require t
  :preface
  (defun my/tab-bar-new-tab-with-name ()
    "Create new-tab with input from minibuffer."
    (interactive)
    (let ((tab-name (read-string "New tab name: ")))
      (tab-bar-new-tab-to -1)
      (tab-bar-rename-tab tab-name))
    (ibuffer)
    (bufferlo-clear))
  (defun my/project-switch-advice (orig-fn &rest args)
    "Create project automatically after new tab created."
    (let* ((project-dir (car args))
           (project-name (file-name-nondirectory (directory-file-name project-dir))))
      (tab-bar-new-tab)
      (tab-bar-rename-tab project-name)
      (apply orig-fn args)))
  (defun my/bufferlo-remove-current-buffer ()
    "現在のバッファをこのタブのローカルリストから外す。"
    (interactive)
    (bufferlo-remove (current-buffer)))
  :custom
  (bufferlo-prefer-local-buffers . t)
  ;; タブ bookmark の自動保存・復元
  (bufferlo-bookmarks-load-at-emacs-startup . 'all)
  (bufferlo-bookmarks-save-at-emacs-exit . 'all)
  ;; 定期保存タイマーは無効 (0 が無効値、bufferlo の既定値も 0) (2026-07-30)
  ;; 作業中の一時的なバッファ構成をタイマーが勝手に bookmark へ焼き込むため、
  ;; 保存タイミングを終了時とタブ閉じ時 (下の save-on-close) に限定する。
  ;; 任意の時点で残したいときは hydra の `s' / `S' で明示保存する。
  (bufferlo-bookmarks-auto-save-interval . 0)
  (bufferlo-bookmark-tab-save-on-close . 'when-bookmarked)
  ;; 既に開いているタブ bookmark をもう一度 load したときの動作 (2026-07-28)
  ;; 既定の 'prompt は "already active: Allow, Clear, Ignore, Raise" という
  ;; 選択を毎回出すが、説明が無く何を選ぶべきか分からない。
  ;; そもそも bufferlo の load は必ず新しいタブを作るので「今のタブを
  ;; reload する」機能ではない。既に開いているものを load しようとした時点で
  ;; やりたいのはほぼ「そのタブに行く」なので raise (既存タブへ切り替え) に固定。
  ;; 保存内容で開き直したいときは、そのタブを閉じてから load する。
  (bufferlo-bookmark-tab-duplicate-policy . 'raise)
  ;; タブ bookmark に入れないバッファ (2026-07-28)
  ;; 既存の "emacs" bookmark の中身が *scratch* / " *Minibuf-1*" /
  ;; *Bookmark List* だけになっていた。終了時の自動保存がその時点で
  ;; タブに居るバッファを丸ごと拾うため、こういう再生成できるバッファや
  ;; 内部バッファまで保存され、起動のたびに中身の無いタブが復元されていた。
  ;; 先頭が空白のバッファ名は Emacs の内部バッファ (本来保存対象ではない)。
  (bufferlo-bookmark-buffers-exclude-filters
   . '("\\` "                            ; 内部バッファ ( *Minibuf-1* など)
       "\\`\\*scratch\\*\\'"
       "\\`\\*Bookmark List\\*\\'"
       "\\`\\*Messages\\*\\'"
       "\\`\\*Warnings\\*\\'"
       "\\`\\*Compile-Log\\*\\'"
       "\\`\\*Help\\*\\'"))
  :bind
  (("C-f" . hydra-buffer-primary/body)
   ("C-j" . bufferlo-switch-to-buffer))
  :hydra (hydra-buffer-primary
          (:color blue :hint nil :exit nil)
          "
^buffer & tab (bufferlo)^
[_h_]: prev-tab [_n_]: new-tab   [_L_]: move-tab-left  |
[_l_]: next-tab [_k_]: close-tab [_H_]: move-tab-right |
[_j_]: select-tab [_f_]: jump-dir (起点へ)
-----------------------------------------------------------------------------
               [_r_]: remove-buffer-current  | [_C-K_]: close-tab&kill-buffers
[_C-f_]:find-buffer&tab    [_R_]: remove-buffer-selected | [_i_]:   isolate-project
[_s_]:  save-tab-bookmark  [_C-s_]: load-tab-bookmark    | [_d_]:   delete-bookmark
[_S_]:  save-all-active    [_B_]: local-ibuffer          |
-----------------------------------------------------------------------------
[_pr_]: set-proc-root  [_pa_]: add-dir  [_pc_]: add-current  [_pD_]: remove-dir
[_ga_]: add-global     [_gc_]: add-current-global  [_gD_]: remove-global  [_gj_]: jump-global  [_pg_]: f に global 表示 (切替)
[_bm_]: bookmark-set   [_bj_]: bookmark-jump(tab)  [_bl_]: bookmark-jump(layout)
layout = タブ bookmark の別名保存 (命名: タブ名/レイアウト名)

 "
          ("h" tab-bar-switch-to-prev-tab :exit nil)
          ("l" tab-bar-switch-to-next-tab :exit nil)
          ("H" tab-bar-move-tab-backward :exit nil)
          ("L" tab-bar-move-tab :exit nil)
          ("n" my/tab-bar-new-tab-with-name)
          ("k" tab-bar-close-tab)
          ("j" tab-bar-select-tab-by-name)
          ("C-f" bufferlo-find-buffer-switch)
          ("r" my/bufferlo-remove-current-buffer)
          ("R" bufferlo-remove)
          ("C-K" bufferlo-tab-close-kill-buffers)
          ("s" bufferlo-bookmark-tab-save)
          ("C-s" bufferlo-bookmark-tab-load)
          ("d" bookmark-delete)
          ("S" bufferlo-bookmarks-save)
          ("B" bufferlo-ibuffer)
          ("i" bufferlo-isolate-project)
          ("pr" my/tab-dir-set-process-root)
          ("pa" my/tab-dir-add-dir)
          ("pc" my/tab-dir-add-current)
          ("pD" my/tab-dir-remove)
          ;; 起点へのジャンプは閲覧運用の主入口なので C-f f に置く (2026-11-09)。
          ;; 以前は pj。f にあったバッファ切替 (bufferlo-switch-to-buffer) は
          ;; C-r (タブのバッファ / recentf の切替) と重複していたので外した。
          ("f" my/tab-dir-jump)
          ;; グローバル起点 (どのタブからでも使う。ドキュメント・KB など)
          ("ga" my/global-dir-add)
          ("gc" my/global-dir-add-current)
          ("gD" my/global-dir-remove)
          ("gj" my/global-dir-jump)
          ("pg" my/tab-dir-toggle-jump-global)
          ("bm" bookmark-set)
          ("bj" my/bookmark-jump-local)
          ("bl" my/bookmark-jump-layout)
          ("q" nil "exit"))
  :config
  (bufferlo-mode 1)
  (advice-add 'project-switch-project :around #'my/project-switch-advice))

;; 全バッファタブ (2026-11-28)
;; 起動時に Bookmark List を出していた最初のタブは使っていなかったので、
;; bufferlo のタブローカル絞り込みを外し、全タブのバッファを扱うタブにする。
;; 名前は my/startup-screen (01_setup.el) が起動時に付ける。判定はタブ名で行う。
;; C-j (bufferlo-switch-to-buffer)・consult の Local Buffers・buffer-predicate は
;; すべて `bufferlo-buffer-list' を経由するので、そこだけ差し替えれば揃う。
(defconst my/all-buffers-tab-name "all"
  "全タブのバッファを扱うタブの名前。このタブでは bufferlo の絞り込みが効かない。")

(defun my/all-buffers-tab-p (&optional frame)
  "FRAME の現在のタブが全バッファタブなら non-nil。"
  (equal (alist-get 'name (tab-bar--current-tab-find nil frame))
         my/all-buffers-tab-name))

(defun my/bufferlo-buffer-list-in-all-tab (orig-fn &optional frame tabnum include-hidden)
  "全バッファタブにいるとき `bufferlo-buffer-list' (ORIG-FN) を全バッファにする。
TABNUM を指定した問い合わせ (他タブのバッファ検索) は元の関数に任せる。
INCLUDE-HIDDEN が nil なら `bufferlo-hidden-buffers' に当たるものは除く。"
  (if (not (and (null tabnum) (my/all-buffers-tab-p frame)))
      (funcall orig-fn frame tabnum include-hidden)
    (let ((buffers (buffer-list frame))
          (hidden (mapconcat (lambda (re) (concat "\\(?:" re "\\)"))
                             (cons "a^" bufferlo-hidden-buffers) "\\|")))
      (if include-hidden
          buffers
        (seq-remove (lambda (b) (string-match-p hidden (buffer-name b)))
                    buffers)))))

(advice-add 'bufferlo-buffer-list :around #'my/bufferlo-buffer-list-in-all-tab)

;; consult-buffer (C-;) の先頭にタブローカルバッファのソースを足す
(with-eval-after-load 'consult
  (defvar my/consult--source-local-buffers
    `(:name "Local Buffers"
      :narrow ?l
      :category buffer
      :face consult-buffer
      :history buffer-name-history
      :state ,#'consult--buffer-state
      :default t
      :items ,(lambda ()
                (consult--buffer-query :predicate #'bufferlo-local-buffer-p
                                       :sort 'visibility
                                       :as #'buffer-name)))
    "現タブの bufferlo ローカルバッファを返す consult ソース。")
  (add-to-list 'consult-buffer-sources 'my/consult--source-local-buffers))

(provide '04_bufferlo)
