;; Peer Review Contract
;; Simple contract for transparent peer review system

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-SUBMISSION-NOT-FOUND (err u301))
(define-constant ERR-REVIEWER-NOT-FOUND (err u302))
(define-constant ERR-INVALID-RATING (err u306))
(define-constant ERR-ALREADY-REVIEWED (err u305))

;; Status constants
(define-constant STATUS-SUBMITTED u0)
(define-constant STATUS-UNDER-REVIEW u1)
(define-constant STATUS-REVIEWED u2)
(define-constant STATUS-ACCEPTED u3)
(define-constant STATUS-REJECTED u4)

;; Data maps
(define-map submissions
  { id: uint }
  {
    title: (string-ascii 200),
    author: principal,
    field: (string-ascii 100),
    submitted: uint,
    status: uint,
    total-reviews: uint,
    average-score: uint
  }
)

(define-map reviewers
  { user: principal }
  {
    name: (string-ascii 100),
    institution: (string-ascii 200),
    reputation: uint,
    total-reviews: uint,
    registered: uint
  }
)

(define-map reviews
  { submission-id: uint, reviewer: principal }
  {
    score: uint,
    recommendation: uint,
    submitted: uint,
    confidence: uint
  }
)

(define-map assignments
  { submission-id: uint, reviewer: principal }
  {
    assigned: uint,
    accepted: bool
  }
)

;; Variables
(define-data-var next-id uint u1)
(define-data-var total-submissions uint u0)
(define-data-var total-reviewers uint u0)

;; Public functions
(define-public (register-reviewer (name (string-ascii 100)) (institution (string-ascii 200)))
  (begin
    (asserts! (is-none (map-get? reviewers { user: tx-sender })) ERR-NOT-AUTHORIZED)
    (map-set reviewers { user: tx-sender } {
      name: name,
      institution: institution,
      reputation: u100,
      total-reviews: u0,
      registered: u1
    })
    (var-set total-reviewers (+ (var-get total-reviewers) u1))
    (ok true)
  )
)

(define-public (submit-paper (title (string-ascii 200)) (field (string-ascii 100)))
  (let ((id (var-get next-id)))
    (map-set submissions { id: id } {
      title: title,
      author: tx-sender,
      field: field,
      submitted: u1,
      status: STATUS-SUBMITTED,
      total-reviews: u0,
      average-score: u0
    })
    (var-set next-id (+ id u1))
    (var-set total-submissions (+ (var-get total-submissions) u1))
    (ok id)
  )
)

(define-public (assign-reviewer (submission-id uint) (reviewer principal))
  (let ((submission (unwrap! (map-get? submissions { id: submission-id }) ERR-SUBMISSION-NOT-FOUND)))
    (asserts! (is-eq (get author submission) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? reviewers { user: reviewer })) ERR-REVIEWER-NOT-FOUND)
    (asserts! (not (is-eq reviewer (get author submission))) ERR-NOT-AUTHORIZED)
    (map-set assignments { submission-id: submission-id, reviewer: reviewer } {
      assigned: u1,
      accepted: false
    })
    (ok true)
  )
)

(define-public (accept-assignment (submission-id uint))
  (let ((assignment (unwrap! (map-get? assignments { submission-id: submission-id, reviewer: tx-sender })
                            ERR-SUBMISSION-NOT-FOUND)))
    (map-set assignments { submission-id: submission-id, reviewer: tx-sender }
      (merge assignment { accepted: true }))
    (ok true)
  )
)

(define-public (submit-review (submission-id uint) (score uint) (recommendation uint) (confidence uint))
  (let 
    (
      (submission (unwrap! (map-get? submissions { id: submission-id }) ERR-SUBMISSION-NOT-FOUND))
      (assignment (unwrap! (map-get? assignments { submission-id: submission-id, reviewer: tx-sender })
                          ERR-NOT-AUTHORIZED))
    )
    (asserts! (and (>= score u1) (<= score u10)) ERR-INVALID-RATING)
    (asserts! (and (>= recommendation u3) (<= recommendation u4)) ERR-INVALID-RATING)
    (asserts! (get accepted assignment) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? reviews { submission-id: submission-id, reviewer: tx-sender }))
             ERR-ALREADY-REVIEWED)
    
    (map-set reviews { submission-id: submission-id, reviewer: tx-sender } {
      score: score,
      recommendation: recommendation,
      submitted: u1,
      confidence: confidence
    })
    
    ;; Update submission stats
    (let 
      (
        (new-total (+ (get total-reviews submission) u1))
        (new-avg (/ (+ (* (get average-score submission) (get total-reviews submission)) score)
                   new-total))
      )
      (map-set submissions { id: submission-id }
        (merge submission {
          total-reviews: new-total,
          average-score: new-avg,
          status: STATUS-REVIEWED
        }))
    )
    
    ;; Update reviewer stats
    (let ((reviewer-profile (unwrap! (map-get? reviewers { user: tx-sender }) ERR-REVIEWER-NOT-FOUND)))
      (map-set reviewers { user: tx-sender }
        (merge reviewer-profile {
          total-reviews: (+ (get total-reviews reviewer-profile) u1),
          reputation: (+ (get reputation reviewer-profile) u10)
        }))
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-submission (id uint))
  (map-get? submissions { id: id })
)

(define-read-only (get-reviewer (user principal))
  (map-get? reviewers { user: user })
)

(define-read-only (get-review (submission-id uint) (reviewer principal))
  (map-get? reviews { submission-id: submission-id, reviewer: reviewer })
)

(define-read-only (get-assignment (submission-id uint) (reviewer principal))
  (map-get? assignments { submission-id: submission-id, reviewer: reviewer })
)

(define-read-only (get-total-submissions)
  (var-get total-submissions)
)

(define-read-only (get-total-reviewers)
  (var-get total-reviewers)
)

