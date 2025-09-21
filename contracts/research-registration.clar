;; Research Registration Contract
;; Simple contract for research project registration and collaboration

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-INPUT (err u106))

;; Status constants  
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)

;; Data maps
(define-map projects
  { id: uint }
  {
    title: (string-ascii 200),
    owner: principal,
    status: uint,
    created: uint
  }
)

(define-map collaborators
  { project-id: uint, user: principal }
  { role: (string-ascii 50), joined: uint }
)

(define-map researchers
  { user: principal }
  { name: (string-ascii 100), score: uint }
)

;; Variables
(define-data-var next-id uint u1)
(define-data-var total uint u0)

;; Public functions
(define-public (create-project (title (string-ascii 200)))
  (let ((id (var-get next-id)))
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (map-set projects { id: id } {
      title: title,
      owner: tx-sender, 
      status: STATUS-ACTIVE,
      created: u1
    })
    (var-set next-id (+ id u1))
    (var-set total (+ (var-get total) u1))
    (ok id)
  )
)

(define-public (add-collaborator (project-id uint) (user principal) (role (string-ascii 50)))
  (let ((project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND)))
    (asserts! (is-eq (get owner project) tx-sender) ERR-NOT-AUTHORIZED)
    (map-set collaborators { project-id: project-id, user: user } {
      role: role,
      joined: u1
    })
    (ok true)
  )
)

(define-public (update-researcher (name (string-ascii 100)))
  (begin
    (map-set researchers { user: tx-sender } { name: name, score: u100 })
    (ok true)
  )
)

(define-public (complete-project (project-id uint))
  (let ((project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND)))
    (asserts! (is-eq (get owner project) tx-sender) ERR-NOT-AUTHORIZED)
    (map-set projects { id: project-id } (merge project { status: STATUS-COMPLETED }))
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-project (id uint))
  (map-get? projects { id: id })
)

(define-read-only (get-collaborator (project-id uint) (user principal))
  (map-get? collaborators { project-id: project-id, user: user })
)

(define-read-only (get-researcher (user principal))
  (map-get? researchers { user: user })
)

(define-read-only (get-total-projects)
  (var-get total)
)

