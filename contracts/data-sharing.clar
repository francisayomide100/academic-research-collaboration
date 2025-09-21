;; Data Sharing Contract
;; Simple contract for secure data sharing with access control

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-DATASET-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u204))
(define-constant ERR-ACCESS-DENIED (err u203))

;; Access constants
(define-constant ACCESS-READ u1)
(define-constant ACCESS-DOWNLOAD u2)
(define-constant ACCESS-FULL u4)

;; License constants
(define-constant LICENSE-PUBLIC u0)
(define-constant LICENSE-PRIVATE u1)

;; Data maps
(define-map datasets
  { id: uint }
  {
    title: (string-ascii 200),
    owner: principal,
    data-hash: (buff 32),
    license: uint,
    created: uint,
    downloads: uint
  }
)

(define-map access-permissions
  { dataset-id: uint, user: principal }
  {
    level: uint,
    granted: uint,
    expires: uint
  }
)

(define-map citations
  { dataset-id: uint, work: (string-ascii 200) }
  {
    researcher: principal,
    details: (string-ascii 500),
    created: uint
  }
)

;; Variables
(define-data-var next-id uint u1)
(define-data-var total uint u0)

;; Public functions
(define-public (create-dataset (title (string-ascii 200)) (data-hash (buff 32)) (license uint))
  (let ((id (var-get next-id)))
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (map-set datasets { id: id } {
      title: title,
      owner: tx-sender,
      data-hash: data-hash,
      license: license,
      created: u1,
      downloads: u0
    })
    (var-set next-id (+ id u1))
    (var-set total (+ (var-get total) u1))
    (ok id)
  )
)

(define-public (grant-access (dataset-id uint) (user principal) (level uint) (duration uint))
  (let ((dataset (unwrap! (map-get? datasets { id: dataset-id }) ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner dataset) tx-sender) ERR-NOT-AUTHORIZED)
    (map-set access-permissions { dataset-id: dataset-id, user: user } {
      level: level,
      granted: u1,
      expires: (+ u1 duration)
    })
    (ok true)
  )
)

(define-public (access-data (dataset-id uint))
  (let 
    (
      (dataset (unwrap! (map-get? datasets { id: dataset-id }) ERR-DATASET-NOT-FOUND))
      (permission (map-get? access-permissions { dataset-id: dataset-id, user: tx-sender }))
    )
    (if (is-eq (get license dataset) LICENSE-PUBLIC)
      (begin
        (map-set datasets { id: dataset-id } 
          (merge dataset { downloads: (+ (get downloads dataset) u1) }))
        (ok (get data-hash dataset))
      )
      (let ((access (unwrap! permission ERR-ACCESS-DENIED)))
        (asserts! (> (get expires access) u0) ERR-ACCESS-DENIED)
        (asserts! (>= (get level access) ACCESS-READ) ERR-ACCESS-DENIED)
        (map-set datasets { id: dataset-id } 
          (merge dataset { downloads: (+ (get downloads dataset) u1) }))
        (ok (get data-hash dataset))
      )
    )
  )
)

(define-public (add-citation (dataset-id uint) (work (string-ascii 200)) (details (string-ascii 500)))
  (let ((dataset (unwrap! (map-get? datasets { id: dataset-id }) ERR-DATASET-NOT-FOUND)))
    (map-set citations { dataset-id: dataset-id, work: work } {
      researcher: tx-sender,
      details: details,
      created: u1
    })
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-dataset (id uint))
  (map-get? datasets { id: id })
)

(define-read-only (get-access (dataset-id uint) (user principal))
  (map-get? access-permissions { dataset-id: dataset-id, user: user })
)

(define-read-only (get-citation (dataset-id uint) (work (string-ascii 200)))
  (map-get? citations { dataset-id: dataset-id, work: work })
)

(define-read-only (get-total-datasets)
  (var-get total)
)

