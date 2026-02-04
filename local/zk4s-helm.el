;;; zk4s-helm.el --- Helm integration for zk -*- lexical-binding: t; -*-
;;
;; Copyright (c) 2025
;;
;;; License: GPLv3

;;; Commentary:
;; Helm sources and commands for zk note-taking.

;;; Code:

(require 'helm)
(require 'helm-source)

;;;; Variables

(defvar zk4s-helm--notes-cache nil
  "Cache for notes in the current Helm session.")

(defvar zk4s-helm--tags-cache nil
  "Cache for tags in the current Helm session.")

(defvar zk4s-helm--pending-callback nil
  "Callback waiting for async LSP response.")

;;;; Note Formatting

(defun zk4s-helm--get-field (obj field)
  "Get FIELD from OBJ, which can be a hash-table or plist.
FIELD should be a string for hash-tables or keyword for plists."
  (cond
   ((hash-table-p obj) (gethash field obj))
   ((listp obj) (plist-get obj (intern (concat ":" field))))
   (t nil)))

(defun zk4s-helm--format-note (note)
  "Format NOTE for display in Helm.
Returns a cons cell (display-string . note)."
  (let* ((title (or (zk4s-helm--get-field note "title")
                    (zk4s-helm--get-field note "filename")
                    "Untitled"))
         (path (zk4s-helm--get-field note "path")))
    (cons (if path
              (format "%s  [%s]" title path)
            title)
          note)))

(defun zk4s-helm--format-tag (tag)
  "Format TAG for display in Helm.
Returns a cons cell (display-string . tag)."
  (let ((name (zk4s-helm--get-field tag "name"))
        (count (zk4s-helm--get-field tag "note_count")))
    (cons (format "%s (%d)" name (or count 0)) tag)))

;;;; Helm Sources

(defclass zk4s-helm-notes-source (helm-source-sync)
  ((candidates :initform 'zk4s-helm--notes-candidates)
   (candidate-transformer :initform 'zk4s-helm--notes-transformer)
   (action :initform 'zk4s-helm--notes-actions)
   (persistent-action :initform 'zk4s-helm--note-preview)
   (persistent-help :initform "Preview note")
   (multiline :initform nil)
   (volatile :initform t)
   (requires-pattern :initform nil)))

(defclass zk4s-helm-tags-source (helm-source-sync)
  ((candidates :initform 'zk4s-helm--tags-candidates)
   (candidate-transformer :initform 'zk4s-helm--tags-transformer)
   (action :initform 'zk4s-helm--tags-actions)
   (persistent-action :initform 'ignore)  ; No preview for tags
   (persistent-help :initform "No preview available")
   (multiline :initform nil)
   (volatile :initform t)))

;;;; Candidates Functions

(defun zk4s-helm--notes-candidates ()
  "Return candidates for the notes Helm source."
  zk4s-helm--notes-cache)

(defun zk4s-helm--notes-transformer (candidates)
  "Transform CANDIDATES for display."
  (mapcar (lambda (note)
            (zk4s-helm--format-note note))
          candidates))

(defun zk4s-helm--tags-candidates ()
  "Return candidates for the tags Helm source."
  zk4s-helm--tags-cache)

(defun zk4s-helm--tags-transformer (candidates)
  "Transform tag CANDIDATES for display."
  (mapcar (lambda (tag)
            (zk4s-helm--format-tag tag))
          candidates))

;;;; Actions

(defvar zk4s-helm--notes-actions
  '(("Open note" . zk4s-helm--action-open)
    ("Open in other window" . zk4s-helm--action-open-other-window)
    ("Insert link to note" . zk4s-helm--action-insert-link))
  "Actions for note candidates.")

(defvar zk4s-helm--tags-actions
  '(("Filter notes by tag" . zk4s-helm--action-filter-by-tag)
    ("Filter notes by marked tags" . zk4s-helm--action-filter-by-tags))
  "Actions for tag candidates.")

(defun zk4s-helm--action-open (note)
  "Open NOTE."
  (when-let ((path (zk4s-helm--get-field note "absPath")))
    (zk4s--open-note path)))

(defun zk4s-helm--action-open-other-window (note)
  "Open NOTE in other window."
  (when-let ((path (zk4s-helm--get-field note "absPath")))
    (find-file-other-window path)))

(defun zk4s-helm--action-insert-link (note)
  "Insert a link to NOTE at point."
  ;; zk.link expects relative path, not absPath
  (when-let ((path (zk4s-helm--get-field note "path")))
    (zk4s-link path (list :location (zk4s--lsp-location-at-point)))))

(defun zk4s-helm--action-filter-by-tag (tag)
  "Filter notes by TAG."
  (when-let ((name (zk4s-helm--get-field tag "name")))
    (zk4s-helm-notes (list :tags (vector name)))))

(defun zk4s-helm--action-filter-by-tags (_tag)
  "Filter notes by all marked tags."
  (let ((tags (mapcar (lambda (t) (zk4s-helm--get-field t "name"))
                      (helm-marked-candidates))))
    (zk4s-helm-notes (list :tags (vconcat tags)))))

;;;; Preview

(defun zk4s-helm--note-preview (note)
  "Preview NOTE in a temporary buffer."
  (when-let ((path (zk4s-helm--get-field note "absPath")))
    (when (file-exists-p path)
      (let ((helm-window (selected-window)))
        (with-current-buffer (get-buffer-create "*zk4s preview*")
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert-file-contents path nil 0 4000)
            (goto-char (point-min))
            (markdown-mode)
            (setq buffer-read-only t))
          (display-buffer (current-buffer)
                          '(display-buffer-use-some-window
                            (inhibit-same-window . t))))
        ;; Ensure focus stays in Helm window
        (select-window helm-window)))))

;;;; Main Entry Points

(defun zk4s-helm-notes (&optional options)
  "Open Helm interface for notes.
OPTIONS is passed to `zk4s-list' for filtering."
  (interactive)
  (message "zk4s: Loading notes...")
  (zk4s-list
   options
   (lambda (notes)
     (message "zk4s: Received %d notes" (length notes))
     (if notes
         (progn
           (setq zk4s-helm--notes-cache notes)
           (message "zk4s: Opening Helm with %d notes" (length zk4s-helm--notes-cache))
           (helm :sources (helm-make-source "zk Notes" 'zk4s-helm-notes-source)
                 :buffer "*helm zk notes*"
                 :prompt "Note: "))
       (message "zk4s: No notes found")))))

(defun zk4s-helm-tags ()
  "Open Helm interface for tags."
  (interactive)
  (message "zk4s: Loading tags...")
  (zk4s-tag-list
   (lambda (tags)
     (if tags
         (progn
           (setq zk4s-helm--tags-cache tags)
           (helm :sources (helm-make-source "zk Tags" 'zk4s-helm-tags-source)
                 :buffer "*helm zk tags*"
                 :prompt "Tag: "))
       (message "zk4s: No tags found")))))

(defun zk4s-helm-insert-link ()
  "Open Helm to select a note and insert a link."
  (interactive)
  (let ((location (zk4s--lsp-location-at-point)))
    (message "zk4s: Loading notes for link insertion...")
    (zk4s-list
     nil
     (lambda (notes)
       (if notes
           (progn
             (setq zk4s-helm--notes-cache notes)
             (helm :sources (helm-make-source "Insert link to" 'zk4s-helm-notes-source
                              :action `(("Insert link" .
                                         (lambda (note)
                                           (when-let ((path (zk4s-helm--get-field note "path")))
                                             (zk4s-link path (list :location ',location)))))))
                   :buffer "*helm zk insert link*"
                   :prompt "Link to: "))
         (message "zk4s: No notes found"))))))

(defun zk4s-helm-insert-link-at-selection ()
  "Open Helm to select a note and link the current selection."
  (interactive)
  (let ((selection (zk4s--get-selection))
        (location (zk4s--lsp-location-from-selection)))
    (unless selection
      (user-error "No text selected"))
    (message "zk4s: Loading notes for link insertion...")
    (zk4s-list
     (list :match selection)
     (lambda (notes)
       (if notes
           (progn
             (setq zk4s-helm--notes-cache notes)
             (helm :sources (helm-make-source "Link selection to" 'zk4s-helm-notes-source
                              :action `(("Insert link" .
                                         (lambda (note)
                                           (when-let ((path (zk4s-helm--get-field note "path")))
                                             (zk4s-link path (list :location ',location
                                                                   :title ,selection)))))))
                   :buffer "*helm zk link selection*"
                   :prompt "Link to: "))
         (message "zk4s: No notes found matching selection"))))))

(provide 'zk4s-helm)
;;; zk4s-helm.el ends here
