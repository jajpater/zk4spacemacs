;;; funcs.el --- zk4spacemacs layer functions -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;;; License: GPLv3

;;; Commentary:
;; Core functions for the zk4spacemacs layer.

;;; Code:

;; Add local directory to load-path
(let ((local-dir (expand-file-name "local" (file-name-directory load-file-name))))
  (add-to-list 'load-path local-dir))

;;;; Notebook Detection

(defvar zk4s--current-notebook nil
  "The currently active notebook directory.
Set via `zk4s-select-notebook' or auto-detected.")

(defun zk4s--get-global-config-path ()
  "Return the path to the global zk config.toml."
  (let ((xdg-config (or (getenv "XDG_CONFIG_HOME")
                        (expand-file-name "~/.config"))))
    (expand-file-name "zk/config.toml" xdg-config)))

(defun zk4s--read-notebook-from-global-config ()
  "Read the notebook directory from ~/.config/zk/config.toml.
Returns the directory path or nil if not found."
  (let ((config-file (zk4s--get-global-config-path)))
    (when (file-exists-p config-file)
      (with-temp-buffer
        (insert-file-contents config-file)
        (goto-char (point-min))
        ;; Look for [notebook] section and dir = "..." line
        (when (re-search-forward "^\\[notebook\\]" nil t)
          (let ((section-end (save-excursion
                               (if (re-search-forward "^\\[" nil t)
                                   (match-beginning 0)
                                 (point-max)))))
            (when (re-search-forward "^dir\\s-*=\\s-*\"\\([^\"]+\\)\"" section-end t)
              (let ((dir (match-string 1)))
                ;; Expand ~ and environment variables
                (setq dir (substitute-env-vars dir))
                (setq dir (expand-file-name dir))
                dir))))))))

(defun zk4s--in-notebook-p (&optional path)
  "Return the notebook root if PATH is in a zk notebook, nil otherwise.
If PATH is nil, use current buffer or directory."
  (let ((check-path (or path
                        buffer-file-name
                        default-directory)))
    (when check-path
      (locate-dominating-file check-path ".zk"))))

(defun zk4s--notebook-root (&optional path)
  "Find the root of the zk notebook for PATH."
  (let ((root (zk4s--in-notebook-p path)))
    (when root
      (file-name-as-directory root))))

(defun zk4s--validate-notebook (dir)
  "Check if DIR is a valid zk notebook (contains .zk directory)."
  (and dir
       (file-directory-p dir)
       (file-directory-p (expand-file-name ".zk" dir))))

(defun zk4s--ensure-notebook ()
  "Ensure we are in a notebook, or prompt user to select one.
Returns the notebook root directory.

Detection order:
1. Current buffer/directory (auto-detect .zk)
2. Runtime selected notebook (`zk4s-select-notebook')
3. Configured `zk4s-notebook-dir'
4. Environment variable ZK_NOTEBOOK_DIR
5. Global config ~/.config/zk/config.toml [notebook] dir
6. Prompt user to select"
  (let ((notebook (or
                   ;; 1. Try current buffer/directory
                   (zk4s--notebook-root)
                   ;; 2. Try explicitly set current notebook
                   (and zk4s--current-notebook
                        (zk4s--validate-notebook zk4s--current-notebook)
                        zk4s--current-notebook)
                   ;; 3. Try configured notebook-dir
                   (and zk4s-notebook-dir
                        (zk4s--validate-notebook zk4s-notebook-dir)
                        zk4s-notebook-dir)
                   ;; 4. Try environment variable
                   (let ((env-dir (getenv "ZK_NOTEBOOK_DIR")))
                     (and env-dir
                          (zk4s--validate-notebook env-dir)
                          env-dir))
                   ;; 5. Try global zk config.toml
                   (let ((config-dir (zk4s--read-notebook-from-global-config)))
                     (and config-dir
                          (zk4s--validate-notebook config-dir)
                          config-dir))
                   ;; 6. Prompt user to select
                   (zk4s--prompt-for-notebook))))
    (unless notebook
      (error "zk4s: No notebook selected. Use `zk4s-select-notebook' or set `zk4s-notebook-dir'"))
    (file-name-as-directory notebook)))

(defun zk4s--prompt-for-notebook ()
  "Prompt user to select a notebook directory."
  (let ((dir (read-directory-name "Select zk notebook directory: " nil nil t)))
    (if (zk4s--validate-notebook dir)
        (progn
          (setq zk4s--current-notebook (file-name-as-directory dir))
          (message "zk4s: Selected notebook: %s" zk4s--current-notebook)
          zk4s--current-notebook)
      (if (y-or-n-p (format "'%s' is not a zk notebook. Initialize one here? " dir))
          (progn
            (shell-command (format "zk init '%s'" dir))
            (setq zk4s--current-notebook (file-name-as-directory dir))
            zk4s--current-notebook)
        nil))))

;;;###autoload
(defun zk4s-select-notebook (dir)
  "Select DIR as the active zk notebook.
When called interactively, prompts for a directory."
  (interactive "DSelect zk notebook: ")
  (if (zk4s--validate-notebook dir)
      (progn
        (setq zk4s--current-notebook (file-name-as-directory dir))
        (message "zk4s: Notebook set to %s" zk4s--current-notebook))
    (error "zk4s: '%s' is not a valid zk notebook (no .zk directory found)" dir)))

;;;; Helper Functions

(defun zk4s--open-note (path)
  "Open note at PATH according to zk4s-default-edit-action."
  (pcase zk4s-default-edit-action
    ('current-window (find-file path))
    ('other-window (find-file-other-window path))
    ('split-below (progn (split-window-below) (other-window 1) (find-file path)))
    ('split-right (progn (split-window-right) (other-window 1) (find-file path)))
    (_ (find-file path))))

(defun zk4s--current-note-path ()
  "Return the path of the current note, or nil."
  (when (and buffer-file-name
             (zk4s--in-notebook-p buffer-file-name))
    buffer-file-name))

(defun zk4s--get-selection ()
  "Return the current selection as a string, or nil."
  (when (use-region-p)
    (buffer-substring-no-properties (region-beginning) (region-end))))

(defun zk4s--lsp-location-at-point ()
  "Return LSP location for the cursor position."
  (list :uri (lsp--buffer-uri)
        :range (list :start (list :line (1- (line-number-at-pos))
                                  :character (current-column))
                     :end (list :line (1- (line-number-at-pos))
                                :character (current-column)))))

(defun zk4s--lsp-location-from-selection ()
  "Return LSP location for the current selection."
  (when (use-region-p)
    (let ((start (region-beginning))
          (end (region-end)))
      (list :uri (lsp--buffer-uri)
            :range (list :start (list :line (1- (line-number-at-pos start))
                                      :character (save-excursion
                                                   (goto-char start)
                                                   (current-column)))
                         :end (list :line (1- (line-number-at-pos end))
                                    :character (save-excursion
                                                 (goto-char end)
                                                 (current-column))))))))

;;;; Core API Functions

(defun zk4s-index (&optional callback)
  "Index the notebook.
CALLBACK is called after completion."
  (interactive)
  (require 'zk4s-lsp)
  (message "zk4s: Indexing notebook...")
  (zk4s--lsp-execute-command
   "zk.index"
   (zk4s--ensure-notebook)
   nil  ; no options needed for index
   (lambda (_result)
     (message "zk4s: Notebook indexed")
     (when callback (funcall callback)))))

(defun zk4s-new (&optional options callback)
  "Create a new note.
OPTIONS is a plist with :title, :content, :dir, :group, :template, etc.
CALLBACK is called with the path to the new note."
  (interactive)
  (require 'zk4s-lsp)
  (let* ((title (or (plist-get options :title)
                    (read-string "Title: ")))
         (notebook (zk4s--ensure-notebook))
         (opts (list :title title
                     :edit t)))  ; Ask zk to return edit info
    ;; Add optional arguments if provided
    (when-let ((content (plist-get options :content)))
      (setq opts (plist-put opts :content content)))
    (when-let ((dir (plist-get options :dir)))
      (setq opts (plist-put opts :dir dir)))
    (when-let ((group (plist-get options :group)))
      (setq opts (plist-put opts :group group)))
    (when-let ((template (plist-get options :template)))
      (setq opts (plist-put opts :template template)))
    (when-let ((extra (plist-get options :extra)))
      (setq opts (plist-put opts :extra extra)))

    (zk4s--lsp-execute-command
     "zk.new"
     notebook
     opts
     (lambda (result)
       (when-let ((path (plist-get result :path)))
         (zk4s--open-note path)
         (message "zk4s: Created note: %s" path)
         (when callback (funcall callback path)))))))

(defun zk4s-list (&optional options callback)
  "List notes based on OPTIONS.
OPTIONS can contain: :match, :tag, :mention, :linkedBy, :linkTo, etc.
CALLBACK is called with the list of notes."
  (require 'zk4s-lsp)
  (let ((notebook (zk4s--ensure-notebook))
        (opts (list :select (vector "title" "absPath" "path" "filename"))))
    ;; Merge in any additional options
    (when options
      (dolist (key '(:match :tags :mention :linkedBy :linkTo :hrefs
                     :limit :sort :recursive))
        (when-let ((value (plist-get options key)))
          ;; These fields expect arrays in the zk LSP
          (setq opts (plist-put opts key value)))))

    (zk4s--lsp-execute-command
     "zk.list"
     notebook
     opts
     (lambda (result)
       (message "zk4s: zk.list result type: %s, length: %s"
                (type-of result)
                (if (or (vectorp result) (listp result)) (length result) "N/A"))
       (message "zk4s: zk.list first item: %S" (if (vectorp result) (aref result 0) (car result)))
       (when callback
         ;; Result is a vector of notes, convert to list
         (funcall callback (append result nil)))))))

(defun zk4s-tag-list (&optional callback)
  "List all tags.
CALLBACK is called with the list of tags."
  (require 'zk4s-lsp)
  (zk4s--lsp-execute-command
   "zk.tag.list"
   (zk4s--ensure-notebook)
   nil  ; no options needed
   (lambda (result)
     (message "zk4s: tag.list first item: %S" (if (vectorp result) (aref result 0) (car result)))
     (when callback
       ;; Result is a vector of tags, convert to list
       (funcall callback (append result nil))))))

(defun zk4s-link (target &optional options callback)
  "Create a link to TARGET note.
TARGET is the path of the note to link to.
OPTIONS can contain :location for where the link should be inserted.
CALLBACK is called after completion."
  (require 'zk4s-lsp)
  (let ((notebook (zk4s--ensure-notebook))
        ;; zk.link expects 'path' to be the target note path
        (opts (list :path target)))
    (when-let ((location (plist-get options :location)))
      (setq opts (plist-put opts :location location)))
    (when-let ((title (plist-get options :title)))
      (setq opts (plist-put opts :title title)))

    (message "zk4s: zk.link target=%s notebook=%s opts=%S" target notebook opts)
    (zk4s--lsp-execute-command
     "zk.link"
     notebook
     opts
     (or callback #'ignore))))

;;;; Interactive Commands

;;;###autoload
(defun zk4s-notes ()
  "Open notes picker (equivalent of :ZkNotes)."
  (interactive)
  (require 'zk4s-helm)
  (zk4s-helm-notes))

;;;###autoload
(defun zk4s-new-note ()
  "Create a new note (equivalent of :ZkNew)."
  (interactive)
  (zk4s-new))

;;;###autoload
(defun zk4s-new-from-title-selection ()
  "Create note with selection as title (equivalent of :ZkNewFromTitleSelection)."
  (interactive)
  (if-let ((title (zk4s--get-selection)))
      (zk4s-new (list :title title))
    (user-error "No text selected")))

;;;###autoload
(defun zk4s-new-from-content-selection ()
  "Create note with selection as content (equivalent of :ZkNewFromContentSelection)."
  (interactive)
  (if-let ((content (zk4s--get-selection)))
      (zk4s-new (list :content content))
    (user-error "No text selected")))

;;;###autoload
(defun zk4s-insert-link ()
  "Insert link at cursor position (equivalent of :ZkInsertLink)."
  (interactive)
  (require 'zk4s-helm)
  (zk4s-helm-insert-link))

;;;###autoload
(defun zk4s-insert-link-at-selection ()
  "Replace selection with link (equivalent of :ZkInsertLinkAtSelection)."
  (interactive)
  (unless (use-region-p)
    (user-error "No text selected"))
  (require 'zk4s-helm)
  (zk4s-helm-insert-link-at-selection))

;;;###autoload
(defun zk4s-backlinks ()
  "Show notes that link to the current note (equivalent of :ZkBacklinks)."
  (interactive)
  (require 'zk4s-helm)
  (if-let ((path (zk4s--current-note-path)))
      (zk4s-helm-notes (list :linkTo (vector path)))
    (user-error "Not in a zk note")))

;;;###autoload
(defun zk4s-links ()
  "Show notes linked by the current note (equivalent of :ZkLinks)."
  (interactive)
  (require 'zk4s-helm)
  (if-let ((path (zk4s--current-note-path)))
      (zk4s-helm-notes (list :linkedBy (vector path)))
    (user-error "Not in a zk note")))

;;;###autoload
(defun zk4s-tags ()
  "Open tags picker (equivalent of :ZkTags)."
  (interactive)
  (require 'zk4s-helm)
  (zk4s-helm-tags))

;;;###autoload
(defun zk4s-match ()
  "Filter notes matching selection (equivalent of :ZkMatch)."
  (interactive)
  (require 'zk4s-helm)
  (if-let ((selection (zk4s--get-selection)))
      (zk4s-helm-notes (list :match (vector selection)))
    (user-error "No text selected")))

;;;###autoload
(defun zk4s-buffers ()
  "Show zk notes that are open in buffers (equivalent of :ZkBuffers)."
  (interactive)
  (require 'zk4s-helm)
  (let ((paths (cl-remove-if-not
                (lambda (path) (and path (zk4s--in-notebook-p path)))
                (mapcar #'buffer-file-name (buffer-list)))))
    (if paths
        (zk4s-helm-notes (list :hrefs paths))
      (user-error "No zk notes open in buffers"))))

;;;###autoload
(defun zk4s-cd ()
  "Change to notebook root (equivalent of :ZkCd)."
  (interactive)
  (let ((root (zk4s--ensure-notebook)))
    (cd root)
    (message "Changed to %s" root)))

;;;###autoload
(defun zk4s-index-notebook ()
  "Index the notebook (equivalent of :ZkIndex)."
  (interactive)
  (zk4s-index))

;;; funcs.el ends here
