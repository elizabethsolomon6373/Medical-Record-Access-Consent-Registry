(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_EXISTS (err u202))
(define-constant ERR_DELEGATION_EXPIRED (err u203))
(define-constant ERR_INVALID_DURATION (err u204))
(define-constant ERR_SELF_DELEGATION (err u205))
(define-constant ERR_INACTIVE_DELEGATION (err u206))

(define-map delegations
  { patient: principal, delegate: principal }
  {
    granted-at: uint,
    expires-at: uint,
    relationship: (string-ascii 50),
    permissions: (string-ascii 100),
    active: bool,
    max-access-duration: uint
  }
)

(define-map delegation-actions
  { action-id: uint }
  {
    patient: principal,
    delegate: principal,
    affected-provider: principal,
    action-type: (string-ascii 30),
    performed-at: uint
  }
)

(define-data-var action-counter uint u0)

(define-public (create-delegation
  (delegate principal)
  (duration uint)
  (relationship (string-ascii 50))
  (permissions (string-ascii 100))
  (max-access-duration uint))
  (let ((patient tx-sender))
    (asserts! (not (is-eq patient delegate)) ERR_SELF_DELEGATION)
    (asserts! (and (> duration u0) (<= duration u17520)) ERR_INVALID_DURATION)
    (asserts! (is-none (map-get? delegations { patient: patient, delegate: delegate })) ERR_ALREADY_EXISTS)
    (ok (map-set delegations
      { patient: patient, delegate: delegate }
      {
        granted-at: stacks-block-height,
        expires-at: (+ stacks-block-height duration),
        relationship: relationship,
        permissions: permissions,
        active: true,
        max-access-duration: max-access-duration
      }
    ))
  )
)

(define-public (revoke-delegation (delegate principal))
  (let (
    (patient tx-sender)
    (delegation (unwrap! (map-get? delegations { patient: patient, delegate: delegate }) ERR_NOT_FOUND))
  )
    (ok (map-set delegations
      { patient: patient, delegate: delegate }
      (merge delegation { active: false })
    ))
  )
)

(define-private (log-delegation-action
  (patient principal)
  (delegate principal)
  (provider principal)
  (action-type (string-ascii 30)))
  (let ((action-id (var-get action-counter)))
    (map-set delegation-actions
      { action-id: action-id }
      {
        patient: patient,
        delegate: delegate,
        affected-provider: provider,
        action-type: action-type,
        performed-at: stacks-block-height
      }
    )
    (var-set action-counter (+ action-id u1))
    (ok action-id)
  )
)

(define-read-only (get-delegation (patient principal) (delegate principal))
  (map-get? delegations { patient: patient, delegate: delegate })
)

(define-read-only (validate-delegation (patient principal) (delegate principal))
  (match (map-get? delegations { patient: patient, delegate: delegate })
    delegation (and
      (get active delegation)
      (< stacks-block-height (get expires-at delegation))
    )
    false
  )
)

(define-read-only (get-delegation-action (action-id uint))
  (map-get? delegation-actions { action-id: action-id })
)

(define-read-only (get-total-delegation-actions)
  (var-get action-counter)
)
