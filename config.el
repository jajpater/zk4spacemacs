;;; config.el --- zk4spacemacs layer configuration -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;;; License: GPLv3

;;; Commentary:
;; Configuration variables for the zk4spacemacs layer.

;;; Code:

(defgroup zk4spacemacs nil
  "Spacemacs integration for zk note-taking."
  :group 'tools
  :prefix "zk4s-")

;; Layer variables (set via :variables in dotspacemacs-configuration-layers)
(defvar zk4s-notebook-dir nil
  "Default path to the zk notebook directory.
This is the fallback notebook used when:
- Current buffer is not in a notebook
- No notebook has been selected via `zk4s-select-notebook'
- ZK_NOTEBOOK_DIR environment variable is not set

Set this in your .spacemacs if you have a primary notebook:
  (zk4spacemacs :variables zk4s-notebook-dir \"~/notes\")")

(defvar zk4s-lsp-init-options '()
  "Initialization options for the zk LSP server.")

(defvar zk4s-default-edit-action 'current-window
  "How notes are opened.
Options: current-window, other-window, split-below, split-right")

(defvar zk4s-enable-markdown-bindings nil
  "If non-nil, add zk keybindings under SPC m z in markdown-mode.
This adds an extra shortcut in addition to the standard SPC o z bindings.
Default: nil (disabled).")

(defvar zk4s-helm-note-format "%t"
  "Format for notes in Helm.
%t = title, %p = path")

;; Internal variables
(defvar zk4s--lsp-client-id nil
  "ID of the active zk LSP client.")

(defvar zk4s--notebook-root-cache nil
  "Cache for the notebook root directory.")

;;; config.el ends here
