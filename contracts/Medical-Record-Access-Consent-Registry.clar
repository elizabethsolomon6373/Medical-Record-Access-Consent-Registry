(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_EXPIRED (err u103))
(define-constant ERR_INVALID_DURATION (err u104))
(define-constant ERR_SELF_ACCESS (err u105))

(define-map patients
  { patient: principal }
  {
    name: (string-ascii 100),
    registered-at: uint,
    active: bool
  }
)

(define-map healthcare-providers
  { provider: principal }
  {
    name: (string-ascii 100),
    license-id: (string-ascii 50),
    registered-at: uint,
    verified: bool
  }
)

(define-map access-permissions
  { patient: principal, provider: principal }
  {
    granted-at: uint,
    expires-at: uint,
    access-level: (string-ascii 20),
    record-hash: (string-ascii 64),
    active: bool
  }
)

(define-map access-logs
  { log-id: uint }
  {
    patient: principal,
    provider: principal,
    accessed-at: uint,
    action: (string-ascii 50)
  }
)

(define-data-var log-counter uint u0)

(define-public (register-patient (name (string-ascii 100)))
  (let ((patient tx-sender))
    (asserts! (is-none (map-get? patients { patient: patient })) ERR_ALREADY_EXISTS)
    (ok (map-set patients
      { patient: patient }
      {
        name: name,
        registered-at: stacks-block-height,
        active: true
      }
    ))
  )
)

(define-public (register-healthcare-provider (name (string-ascii 100)) (license-id (string-ascii 50)))
  (let ((provider tx-sender))
    (asserts! (is-none (map-get? healthcare-providers { provider: provider })) ERR_ALREADY_EXISTS)
    (ok (map-set healthcare-providers
      { provider: provider }
      {
        name: name,
        license-id: license-id,
        registered-at: stacks-block-height,
        verified: false
      }
    ))
  )
)

(define-public (verify-healthcare-provider (provider principal))
  (let ((provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok (map-set healthcare-providers
      { provider: provider }
      (merge provider-data { verified: true })
    ))
  )
)

(define-public (grant-access (provider principal) (duration uint) (access-level (string-ascii 20)) (record-hash (string-ascii 64)))
  (let (
    (patient tx-sender)
    (provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) ERR_NOT_FOUND))
    (patient-data (unwrap! (map-get? patients { patient: patient }) ERR_NOT_FOUND))
  )
    (asserts! (not (is-eq patient provider)) ERR_SELF_ACCESS)
    (asserts! (get verified provider-data) ERR_UNAUTHORIZED)
    (asserts! (get active patient-data) ERR_UNAUTHORIZED)
    (asserts! (> duration u0) ERR_INVALID_DURATION)
    (asserts! (<= duration u8760) ERR_INVALID_DURATION)
    
    (map-set access-permissions
      { patient: patient, provider: provider }
      {
        granted-at: stacks-block-height,
        expires-at: (+ stacks-block-height duration),
        access-level: access-level,
        record-hash: record-hash,
        active: true
      }
    )
    
    (log-access-event patient provider "GRANTED")
  )
)

(define-public (revoke-access (provider principal))
  (let (
    (patient tx-sender)
    (permission (unwrap! (map-get? access-permissions { patient: patient, provider: provider }) ERR_NOT_FOUND))
  )
    (map-set access-permissions
      { patient: patient, provider: provider }
      (merge permission { active: false })
    )
    
    (log-access-event patient provider "REVOKED")
  )
)

(define-public (access-medical-record (patient principal))
  (let (
    (provider tx-sender)
    (permission (unwrap! (map-get? access-permissions { patient: patient, provider: provider }) ERR_NOT_FOUND))
  )
    (asserts! (get active permission) ERR_UNAUTHORIZED)
    (asserts! (< stacks-block-height (get expires-at permission)) ERR_EXPIRED)
    
    (unwrap! (log-access-event patient provider "ACCESSED") ERR_NOT_FOUND)
    (ok {
      access-level: (get access-level permission),
      record-hash: (get record-hash permission),
      granted-at: (get granted-at permission),
      expires-at: (get expires-at permission)
    })
  )
)

(define-public (extend-access (provider principal) (additional-duration uint))
  (let (
    (patient tx-sender)
    (permission (unwrap! (map-get? access-permissions { patient: patient, provider: provider }) ERR_NOT_FOUND))
  )
    (asserts! (get active permission) ERR_UNAUTHORIZED)
    (asserts! (> additional-duration u0) ERR_INVALID_DURATION)
    (asserts! (<= additional-duration u4380) ERR_INVALID_DURATION)
    
    (map-set access-permissions
      { patient: patient, provider: provider }
      (merge permission { expires-at: (+ (get expires-at permission) additional-duration) })
    )
    
    (log-access-event patient provider "EXTENDED")
  )
)

(define-private (log-access-event (patient principal) (provider principal) (action (string-ascii 50)))
  (let ((log-id (var-get log-counter)))
    (map-set access-logs
      { log-id: log-id }
      {
        patient: patient,
        provider: provider,
        accessed-at: stacks-block-height,
        action: action
      }
    )
    (var-set log-counter (+ log-id u1))
    (ok log-id)
  )
)

(define-read-only (get-patient-info (patient principal))
  (map-get? patients { patient: patient })
)

(define-read-only (get-provider-info (provider principal))
  (map-get? healthcare-providers { provider: provider })
)

(define-read-only (get-access-permission (patient principal) (provider principal))
  (map-get? access-permissions { patient: patient, provider: provider })
)

(define-read-only (check-access-validity (patient principal) (provider principal))
  (match (map-get? access-permissions { patient: patient, provider: provider })
    permission (and 
      (get active permission)
      (< stacks-block-height (get expires-at permission))
    )
    false
  )
)

(define-read-only (get-access-log (log-id uint))
  (map-get? access-logs { log-id: log-id })
)

(define-read-only (get-total-logs)
  (var-get log-counter)
)

(define-read-only (get-contract-owner)
  CONTRACT_OWNER
)
