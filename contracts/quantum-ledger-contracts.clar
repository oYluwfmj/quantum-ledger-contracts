;; magnetic-storage-realm


;; System response codes for protocol operations
(define-constant ERR_UNAUTHORIZED_ACCESS (err u500))
(define-constant ERR_RECORD_NOT_FOUND (err u501))
(define-constant ERR_DUPLICATE_RECORD_ID (err u502))
(define-constant ERR_INVALID_METADATA_FORMAT (err u503))
(define-constant ERR_PARAMETER_VALIDATION_FAILED (err u504))
(define-constant ERR_INSUFFICIENT_PRIVILEGES (err u505))
(define-constant ERR_NUMERICAL_CONSTRAINT_VIOLATION (err u506))
(define-constant ERR_OWNERSHIP_VERIFICATION_FAILED (err u507))
(define-constant ERR_ADMIN_PRIVILEGES_REQUIRED (err u508))

;; Protocol administrator with supreme control
(define-constant quantum-protocol-admin tx-sender)

;; Global counter for tracking record sequences
(define-data-var total-records-created uint u0)

;; Access control mapping for observer permissions
(define-map observer-permissions-matrix
  { record-id: uint, observer-address: principal }
  { has-read-access: bool }
)

;; Primary data storage structure for quantum records
(define-map quantum-data-repository
  { record-id: uint }
  {
    record-title: (string-ascii 64),
    owner-address: principal,
    data-size: uint,
    creation-timestamp: uint,
    description-text: (string-ascii 128),
    metadata-labels: (list 10 (string-ascii 32))
  }
)

;; Internal validation functions

;; Verifies if a record exists in the repository
(define-private (does-record-exist (record-id uint))
  (is-some (map-get? quantum-data-repository { record-id: record-id }))
)

;; Confirms ownership of a specific record
(define-private (confirm-record-ownership (record-id uint) (potential-owner principal))
  (match (map-get? quantum-data-repository { record-id: record-id })
    record-info (is-eq (get owner-address record-info) potential-owner)
    false
  )
)

;; Retrieves the data size of a specified record
(define-private (get-record-data-size (record-id uint))
  (default-to u0
    (get data-size
      (map-get? quantum-data-repository { record-id: record-id })
    )
  )
)

;; Validates individual metadata label format
(define-private (validate-single-label (metadata-label (string-ascii 32)))
  (and 
    (> (len metadata-label) u0)
    (< (len metadata-label) u33)
  )
)

;; Ensures metadata labels collection meets protocol requirements
(define-private (validate-metadata-labels-collection (labels-list (list 10 (string-ascii 32))))
  (and
    (> (len labels-list) u0)
    (<= (len labels-list) u10)
    (is-eq (len (filter validate-single-label labels-list)) (len labels-list))
  )
)

;; Public interface functions

;; Retrieves contextual description for a quantum record
(define-public (get-record-description (record-id uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get description-text record-info))
  )
)

;; Provides statistical data on total records in system
(define-public (get-total-records-count)
  (ok (var-get total-records-created))
)

;; Extracts metadata labels from specified quantum record
(define-public (get-record-metadata-labels (record-id uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get metadata-labels record-info))
  )
)

;; Returns the creation timestamp of a quantum record
(define-public (get-record-creation-time (record-id uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get creation-timestamp record-info))
  )
)

;; Retrieves data size measurement for specified record
(define-public (get-data-size-by-record-id (record-id uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get data-size record-info))
  )
)

;; Returns owner address of specified quantum record
(define-public (get-record-owner-address (record-id uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get owner-address record-info))
  )
)

;; Verifies observer access permissions for specific record
(define-public (verify-observer-access-rights (record-id uint) (observer-address principal))
  (let
    (
      (permission-info (unwrap! (map-get? observer-permissions-matrix { record-id: record-id, observer-address: observer-address }) ERR_INSUFFICIENT_PRIVILEGES))
    )
    (ok (get has-read-access permission-info))
  )
)

;; Grants read access privileges to specified observer
(define-public (authorize-observer-access (record-id uint) (new-observer-address principal))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (does-record-exist record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get owner-address record-info) tx-sender) ERR_UNAUTHORIZED_ACCESS)

    (ok true)
  )
)

;; Creates new quantum record with comprehensive validation
(define-public (create-quantum-record 
  (record-title (string-ascii 64))
  (data-size uint)
  (description-text (string-ascii 128))
  (metadata-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (new-record-id (+ (var-get total-records-created) u1))
    )
    ;; Input parameter validation sequence
    (asserts! (> (len record-title) u0) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (< (len record-title) u65) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (> data-size u0) ERR_NUMERICAL_CONSTRAINT_VIOLATION)
    (asserts! (< data-size u1000000000) ERR_NUMERICAL_CONSTRAINT_VIOLATION)
    (asserts! (> (len description-text) u0) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (< (len description-text) u129) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (validate-metadata-labels-collection metadata-labels) ERR_INVALID_METADATA_FORMAT)

    ;; Register quantum record in primary repository
    (map-insert quantum-data-repository
      { record-id: new-record-id }
      {
        record-title: record-title,
        owner-address: tx-sender,
        data-size: data-size,
        creation-timestamp: block-height,
        description-text: description-text,
        metadata-labels: metadata-labels
      }
    )

    ;; Initialize owner permissions for self-access
    (map-insert observer-permissions-matrix
      { record-id: new-record-id, observer-address: tx-sender }
      { has-read-access: true }
    )

    ;; Update global record counter
    (var-set total-records-created new-record-id)
    (ok new-record-id)
  )
)

;; Removes observer access privileges from specified record
(define-public (revoke-observer-privileges (record-id uint) (target-observer-address principal))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (does-record-exist record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get owner-address record-info) tx-sender) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (not (is-eq target-observer-address (get owner-address record-info))) ERR_INSUFFICIENT_PRIVILEGES)

    ;; Update access matrix to revoke permissions
    (map-set observer-permissions-matrix
      { record-id: record-id, observer-address: target-observer-address }
      { has-read-access: false }
    )
    (ok true)
  )
)

;; Transfers ownership of quantum record to new principal
(define-public (transfer-record-ownership (record-id uint) (new-owner-address principal))
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (does-record-exist record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get owner-address record-info) tx-sender) ERR_UNAUTHORIZED_ACCESS)

    ;; Update ownership information in repository
    (map-set quantum-data-repository
      { record-id: record-id }
      (merge record-info { owner-address: new-owner-address })
    )

    (ok true)
  )
)

;; Updates comprehensive record parameters with validation
(define-public (update-record-parameters 
  (record-id uint)
  (updated-record-title (string-ascii 64))
  (updated-data-size uint)
  (updated-description-text (string-ascii 128))
  (updated-metadata-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (record-info (unwrap! (map-get? quantum-data-repository { record-id: record-id }) ERR_RECORD_NOT_FOUND))
    )
    ;; Authorization and validation checks
    (asserts! (does-record-exist record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get owner-address record-info) tx-sender) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (> (len updated-record-title) u0) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (< (len updated-record-title) u65) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (> updated-data-size u0) ERR_NUMERICAL_CONSTRAINT_VIOLATION)
    (asserts! (< updated-data-size u1000000000) ERR_NUMERICAL_CONSTRAINT_VIOLATION)
    (asserts! (> (len updated-description-text) u0) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (< (len updated-description-text) u129) ERR_PARAMETER_VALIDATION_FAILED)
    (asserts! (validate-metadata-labels-collection updated-metadata-labels) ERR_INVALID_METADATA_FORMAT)

    ;; Apply comprehensive updates to record parameters
    (map-set quantum-data-repository
      { record-id: record-id }
      (merge record-info { 
        record-title: updated-record-title, 
        data-size: updated-data-size, 
        description-text: updated-description-text, 
        metadata-labels: updated-metadata-labels 
      })
    )
    (ok true)
  )
)

