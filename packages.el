;;; packages.el --- zk4spacemacs layer packages -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;; Author: Ported from zk-nvim
;; URL: https://github.com/zk-org/zk-nvim
;;
;; This file is not part of GNU Emacs.
;;
;;; License: GPLv3

;;; Commentary:
;; Spacemacs layer for zk (https://github.com/zk-org/zk) note-taking CLI.
;; This is an LSP-based port of zk-nvim.

;;; Code:

(defconst zk4spacemacs-packages
  '(
    lsp-mode
    helm
    markdown-mode
    ))

(defun zk4spacemacs/post-init-lsp-mode ()
  "Configure lsp-mode for zk."
  (require 'zk4s-lsp)
  (zk4s-lsp-register-client))

(defun zk4spacemacs/post-init-helm ()
  "Configure Helm sources for zk."
  (require 'zk4s-helm))

(defun zk4spacemacs/post-init-markdown-mode ()
  "Configure markdown-mode integration for zk."
  ;; Auto-start LSP in markdown files within zk notebooks
  (add-hook 'markdown-mode-hook
            (lambda ()
              (when (zk4s--in-notebook-p)
                (lsp-deferred)))))

;;; packages.el ends here
