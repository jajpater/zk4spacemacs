;;; zk4s-lsp.el --- LSP client for zk -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;;; License: GPLv3

;;; Commentary:
;; LSP client registration and communication for zk.

;;; Code:

(require 'lsp-mode)

;;;; LSP Client Registration

(defun zk4s-lsp-register-client ()
  "Register the zk LSP client with lsp-mode."
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("zk" "lsp"))
    :major-modes '(markdown-mode)
    :server-id 'zk-lsp
    :priority -1  ; Let other markdown LSPs take precedence if needed
    :initialization-options (lambda () zk4s-lsp-init-options)
    :activation-fn (lambda (filename _mode)
                     (and filename
                          (zk4s--in-notebook-p filename))))))

;;;; LSP Communication

(defun zk4s--lsp-execute-command (command path options callback)
  "Execute a zk LSP command.
COMMAND is a string like \"zk.new\", \"zk.list\", etc.
PATH is the notebook path (first argument to zk LSP commands).
OPTIONS is a hash-table or plist with command options (second argument).
CALLBACK is called with the result."
  (let ((workspace (zk4s--get-lsp-workspace)))
    (if workspace
        (progn
          (message "zk4s: Executing LSP command: %s" command)
          (with-lsp-workspace workspace
            ;; zk LSP expects: arguments = [path, options]
            (let ((params (list :command command
                                :arguments (vector path (zk4s--ensure-hash-table options)))))
              (lsp-request-async
               "workspace/executeCommand"
               params
               (lambda (result)
                 (message "zk4s: LSP command completed: %s" command)
                 (funcall callback result))
               :mode 'detached
               :error-handler (lambda (err)
                                (message "zk4s: LSP error for %s: %s" command err))))))
      ;; No workspace - try to start LSP or use fallback
      (message "zk4s: No LSP workspace found, trying to start...")
      (zk4s--start-lsp-and-retry command path options callback))))

(defun zk4s--start-lsp-and-retry (command path options callback)
  "Start LSP and retry the command.
COMMAND, PATH, OPTIONS, and CALLBACK are passed to `zk4s--lsp-execute-command'."
  (let* ((notebook-root (zk4s--ensure-notebook))
         (dummy-file (expand-file-name ".zk4s-lsp-init.md" notebook-root)))
    ;; Create a temporary markdown file to trigger LSP
    (unless (file-exists-p dummy-file)
      (with-temp-file dummy-file
        (insert "# zk4spacemacs LSP init\n")))
    ;; Open it in a buffer to start LSP
    (let ((buf (find-file-noselect dummy-file)))
      (with-current-buffer buf
        (lsp)
        ;; Wait for LSP to initialize, then retry
        (run-with-timer
         2.0 nil
         (lambda ()
           (let ((ws (zk4s--get-lsp-workspace)))
             (if ws
                 (progn
                   (message "zk4s: LSP started successfully")
                   (zk4s--lsp-execute-command command path options callback))
               (message "zk4s: Failed to start LSP. Is 'zk' installed and in PATH?")))))))))

(defun zk4s--lsp-execute-command-sync (command path options)
  "Execute a zk LSP command synchronously.
COMMAND is a string like \"zk.new\", \"zk.list\", etc.
PATH is the notebook path (first argument to zk LSP commands).
OPTIONS is a hash-table or plist with command options (second argument).
Returns the result directly."
  (let ((workspace (zk4s--get-lsp-workspace)))
    (if workspace
        (with-lsp-workspace workspace
          (let ((params (list :command command
                              :arguments (vector path (zk4s--ensure-hash-table options)))))
            (lsp-request "workspace/executeCommand" params)))
      (error "zk4s: No LSP workspace available. Open a markdown file in your notebook first, or run SPC o z s to select a notebook"))))

;;;; LSP Workspace Management

(defun zk4s--get-lsp-workspace ()
  "Get the zk LSP workspace if available."
  (or (lsp-find-workspace 'zk-lsp)
      ;; Also check for any workspace in the notebook root
      (when-let ((notebook (ignore-errors (zk4s--ensure-notebook))))
        (cl-find-if (lambda (ws)
                      (string-prefix-p notebook (lsp--workspace-root ws)))
                    (lsp-workspaces)))))

;;;; Diagnostic function

(defun zk4s-lsp-status ()
  "Show the status of the zk LSP connection."
  (interactive)
  (let ((workspace (zk4s--get-lsp-workspace))
        (notebook (ignore-errors (zk4s--ensure-notebook))))
    (message "zk4s LSP Status:\n  Notebook: %s\n  Workspace: %s\n  zk in PATH: %s"
             (or notebook "NOT FOUND")
             (if workspace "CONNECTED" "NOT CONNECTED")
             (if (executable-find "zk") "YES" "NO"))))

;;;; Helper Functions

(defun zk4s--ensure-hash-table (args)
  "Convert ARGS to a hash-table if it's a plist, or return as-is if hash-table.
If ARGS is nil, return an empty hash-table."
  (cond
   ((null args) (make-hash-table))
   ((hash-table-p args) args)
   ((listp args) (zk4s--plist-to-hash-table args))
   (t (error "zk4s: Invalid arguments type: %s" (type-of args)))))

(defun zk4s--plist-to-hash-table (plist)
  "Convert PLIST to a hash-table."
  (let ((ht (make-hash-table :test 'equal)))
    (while plist
      (let ((key (substring (symbol-name (car plist)) 1)) ; Remove leading ':'
            (value (cadr plist)))
        (puthash key value ht))
      (setq plist (cddr plist)))
    ht))

(provide 'zk4s-lsp)
;;; zk4s-lsp.el ends here
