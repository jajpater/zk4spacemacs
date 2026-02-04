;;; keybindings.el --- zk4spacemacs layer keybindings -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;;; License: GPLv3

;;; Commentary:
;; Keybindings for the zk4spacemacs layer.
;; All bindings are under SPC o z (user -> zk).

;;; Code:

;; Declare the prefix for which-key
(spacemacs/declare-prefix "oz" "zk")

;; Global keybindings (work everywhere)
(spacemacs/set-leader-keys
  ;; Notes
  "ozn" 'zk4s-notes             ; :ZkNotes
  "ozN" 'zk4s-new-note          ; :ZkNew
  "ozb" 'zk4s-buffers           ; :ZkBuffers
  "ozt" 'zk4s-tags              ; :ZkTags
  "ozi" 'zk4s-index-notebook    ; :ZkIndex
  "ozc" 'zk4s-cd                ; :ZkCd
  "ozs" 'zk4s-select-notebook   ; Select notebook
  "oz?" 'zk4s-lsp-status        ; Show LSP status (debug)

  ;; Links
  "ozl" 'zk4s-links             ; :ZkLinks (forward links)
  "ozL" 'zk4s-backlinks         ; :ZkBacklinks
  "ozI" 'zk4s-insert-link       ; :ZkInsertLink
  )

;; Visual mode keybindings (for selections)
(spacemacs/set-leader-keys
  "ozT" 'zk4s-new-from-title-selection    ; :ZkNewFromTitleSelection
  "ozC" 'zk4s-new-from-content-selection  ; :ZkNewFromContentSelection
  "ozm" 'zk4s-match                       ; :ZkMatch
  )

;; Optional markdown-mode keybindings (SPC m z ...)
;; Only loaded if zk4s-enable-markdown-bindings is non-nil
(when zk4s-enable-markdown-bindings
  (spacemacs/declare-prefix-for-mode 'markdown-mode "mz" "zk")
  (spacemacs/set-leader-keys-for-major-mode 'markdown-mode
    "zn" 'zk4s-notes
    "zN" 'zk4s-new-note
    "zl" 'zk4s-links
    "zL" 'zk4s-backlinks
    "zI" 'zk4s-insert-link
    "zt" 'zk4s-tags
    "zi" 'zk4s-index-notebook
    "zb" 'zk4s-buffers
    "zc" 'zk4s-cd))

;; Evil ex-commands (vim-style :ZkNotes, :ZkNew, etc.)
(with-eval-after-load 'evil
  (evil-ex-define-cmd "ZkNotes" 'zk4s-notes)
  (evil-ex-define-cmd "ZkNew" 'zk4s-new-note)
  (evil-ex-define-cmd "ZkTags" 'zk4s-tags)
  (evil-ex-define-cmd "ZkLinks" 'zk4s-links)
  (evil-ex-define-cmd "ZkBacklinks" 'zk4s-backlinks)
  (evil-ex-define-cmd "ZkInsertLink" 'zk4s-insert-link)
  (evil-ex-define-cmd "ZkIndex" 'zk4s-index-notebook)
  (evil-ex-define-cmd "ZkBuffers" 'zk4s-buffers)
  (evil-ex-define-cmd "ZkCd" 'zk4s-cd)
  (evil-ex-define-cmd "ZkMatch" 'zk4s-match)
  (evil-ex-define-cmd "ZkNewFromTitleSelection" 'zk4s-new-from-title-selection)
  (evil-ex-define-cmd "ZkNewFromContentSelection" 'zk4s-new-from-content-selection)
  (evil-ex-define-cmd "ZkInsertLinkAtSelection" 'zk4s-insert-link-at-selection))

;;; keybindings.el ends here
