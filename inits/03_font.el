;;; 03_font.el --- 文字の大きさをディスプレイの解像度に合わせる -*- lexical-binding: t; -*-

;;; Commentary:
;; macOS のみ。文字の見た目の大きさ (実寸) が、どのディスプレイでも一定になるよう
;; フレームごとに `default' の高さを決める。
;;
;; なぜ要るか: macOS の Emacs は 1pt = 画面の 1 論理ピクセルとして描く。論理
;; ピクセルの細かさはディスプレイごとに違い、27 インチの 4K を 3360x1890 で
;; 使うと 1 インチ 142 ピクセルになる。既定の 12pt はそこでは実寸 6pt ほどしか
;; なく、文字が小さい。マウスホイールの拡大 (text-scale) はバッファ単位なので、
;; バッファを開くたびに拡大し直すことになる。
;;
;; やり方: フレームが載っているモニタの論理ピクセル幅と物理幅 (mm) から 1 インチ
;; あたりのピクセル数を出し、`my/font-physical-size' (実寸の pt) になる高さを
;; 求める。フレームを別のモニタへ動かしたときと、モニタの抜き差しで測り直す。
;; text-scale はこの高さに対する倍率なので、バッファ単位の拡大はそのまま使える。
;;
;; フレームのピクセル寸法は変えない (`frame-inhibit-implied-resize' を t に束縛)。
;; 文字を大きくしても桁数と行数が減るだけで、フレームが画面からはみ出さない。
;;
;; Windows は OS の拡大率 (DPI スケーリング) が効くので触らない (win.el)。

;;; Code:

(defcustom my/font-physical-size 7.5
  "文字の実寸の大きさ (pt、1pt = 1/72 インチ)。
ディスプレイの解像度によらず、この大きさに見えるよう `default' の高さを決める。
7.5 は 27 インチ 4K (3360x1890) で 15pt、MacBook の内蔵画面で 13〜14pt になる。
変えるときは M-x my/font-set-physical-size を使う (開いているフレームにすぐ効く)。
常に変えたいなら ~/.emacs.local-inits/ で setq する。"
  :type 'number
  :group 'faces)

(defconst my/font-height-min 100
  "`default' の高さの下限 (1/10 pt)。モニタが物理寸法を誤って返したときの歯止め。")

(defconst my/font-height-max 240
  "`default' の高さの上限 (1/10 pt)。同上。")

(defconst my/font-mm-per-inch 25.4)

(defconst my/font-points-per-inch 72.0)

(defun my/font--monitor-ppi (frame)
  "FRAME が載っているモニタの 1 インチあたりの論理ピクセル数を返す。
モニタが物理寸法を返さないとき (0 や nil) は nil。"
  (let* ((attrs (frame-monitor-attributes frame))
         (px (nth 3 (assq 'geometry attrs)))
         (mm (nth 1 (assq 'mm-size attrs))))
    (when (and (numberp px) (numberp mm) (> px 0) (> mm 0))
      (/ px (/ mm my/font-mm-per-inch)))))

(defun my/font-height-for-frame (frame)
  "FRAME で `my/font-physical-size' に見える `default' の高さ (1/10 pt) を返す。
整数の pt に丸める (半端な大きさはにじみやすい)。測れないときは nil。"
  (when-let* ((ppi (my/font--monitor-ppi frame)))
    (let ((pt (round (* my/font-physical-size
                        (/ ppi my/font-points-per-inch)))))
      (max my/font-height-min (min my/font-height-max (* 10 pt))))))

(defun my/font-apply-to-frame (&optional frame)
  "FRAME の `default' の高さを、載っているモニタに合わせて設定する。
高さが変わらないときは何もしない (フレームを動かすたびに呼ばれるため)。

前回当てた値はフレームパラメータ `my/font-height' に控えて比べる。
`face-attribute' で読み返すと、140 を当てても 141 が返る (実測、macOS) ので
比べる相手にならない。"
  (let ((frame (or frame (selected-frame))))
    (when (frame-live-p frame)
      (when-let* (((display-graphic-p frame))
                  (height (my/font-height-for-frame frame)))
        (unless (eql height (frame-parameter frame 'my/font-height))
          (let ((frame-inhibit-implied-resize t))
            (set-face-attribute 'default frame :height height))
          (set-frame-parameter frame 'my/font-height height))))))

(defun my/font-apply-to-all-frames (&rest _)
  "開いているフレームすべてに `my/font-apply-to-frame' を当てる。"
  (mapc #'my/font-apply-to-frame (frame-list)))

(defun my/font-set-physical-size (size)
  "文字の実寸を SIZE pt にして、開いているフレームすべてに当てる。
今の値は `my/font-physical-size'。0.5 刻みくらいで調整するとよい。"
  (interactive
   (list (read-number "文字の実寸 (pt): " my/font-physical-size)))
  (unless (and (numberp size) (> size 0))
    (user-error "正の数を指定してください: %S" size))
  (setq my/font-physical-size size)
  (my/font-apply-to-all-frames)
  (message "文字の実寸 %.1fpt → このフレームは %dpt"
           size (/ (face-attribute 'default :height) 10)))

(when (eq system-type 'darwin)
  (add-hook 'after-make-frame-functions #'my/font-apply-to-frame)
  ;; 別のモニタへ動かしたとき。ドラッグ中は何度も呼ばれるが、高さが同じ間は
  ;; 何もしない
  (add-hook 'move-frame-functions #'my/font-apply-to-frame)
  ;; モニタの抜き差しと、解像度の変更
  (add-hook 'display-monitors-changed-functions #'my/font-apply-to-all-frames)
  ;; 起動時のフレーム。after-init-hook の時点ではまだ位置が確定していないことが
  ;; あるので、window-setup-hook (フレームの準備が済んだ後) で当てる
  (add-hook 'window-setup-hook #'my/font-apply-to-all-frames))

(provide '03_font)
;;; 03_font.el ends here
