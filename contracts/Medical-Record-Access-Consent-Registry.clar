(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_EXPIRED (err u103))
(define-constant ERR_INVALID_DURATION (err u104))
(define-constant ERR_SELF_ACCESS (err u105))
(define-constant ERR_NOT_EMERGENCY_RESPONDER (err u106))
(define-constant ERR_EMERGENCY_EXPIRED (err u107))
(define-constant ERR_EMERGENCY_ALREADY_ACTIVE (err u108))

(define-constant ERR_PREFERENCE_NOT_FOUND (err u109))
(define-constant ERR_INVALID_PREFERENCE (err u110))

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

(define-map emergency-responders
  { responder: principal }
  {
    organization: (string-ascii 100),
    badge-id: (string-ascii 50),
    registered-at: uint,
    verified: bool,
    active: bool
  }
)

(define-map emergency-access
  { patient: principal, responder: principal }
  {
    activated-at: uint,
    expires-at: uint,
    reason: (string-ascii 200),
    active: bool
  }
)

(define-public (register-emergency-responder (organization (string-ascii 100)) (badge-id (string-ascii 50)))
  (let ((responder tx-sender))
    (asserts! (is-none (map-get? emergency-responders { responder: responder })) ERR_ALREADY_EXISTS)
    (ok (map-set emergency-responders
      { responder: responder }
      {
        organization: organization,
        badge-id: badge-id,
        registered-at: stacks-block-height,
        verified: false,
        active: true
      }
    ))
  )
)

(define-public (verify-emergency-responder (responder principal))
  (let ((responder-data (unwrap! (map-get? emergency-responders { responder: responder }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok (map-set emergency-responders
      { responder: responder }
      (merge responder-data { verified: true })
    ))
  )
)

(define-public (activate-emergency-access (patient principal) (reason (string-ascii 200)))
  (let (
    (responder tx-sender)
    (responder-data (unwrap! (map-get? emergency-responders { responder: responder }) ERR_NOT_EMERGENCY_RESPONDER))
    (existing-access (map-get? emergency-access { patient: patient, responder: responder }))
  )
    (asserts! (get verified responder-data) ERR_UNAUTHORIZED)
    (asserts! (get active responder-data) ERR_UNAUTHORIZED)
    (asserts! (match existing-access access (not (get active access)) true) ERR_EMERGENCY_ALREADY_ACTIVE)
    
    (map-set emergency-access
      { patient: patient, responder: responder }
      {
        activated-at: stacks-block-height,
        expires-at: (+ stacks-block-height u72),
        reason: reason,
        active: true
      }
    )
    
    (log-access-event patient responder "EMERGENCY_ACTIVATED")
  )
)

(define-public (emergency-access-medical-record (patient principal))
  (let (
    (responder tx-sender)
    (emergency-permission (unwrap! (map-get? emergency-access { patient: patient, responder: responder }) ERR_NOT_FOUND))
  )
    (asserts! (get active emergency-permission) ERR_UNAUTHORIZED)
    (asserts! (< stacks-block-height (get expires-at emergency-permission)) ERR_EMERGENCY_EXPIRED)
    
    (unwrap! (log-access-event patient responder "EMERGENCY_ACCESSED") ERR_NOT_FOUND)
    (ok {
      activated-at: (get activated-at emergency-permission),
      expires-at: (get expires-at emergency-permission),
      reason: (get reason emergency-permission),
      access-type: "EMERGENCY"
    })
  )
)

(define-read-only (get-emergency-responder-info (responder principal))
  (map-get? emergency-responders { responder: responder })
)

(define-read-only (get-emergency-access-info (patient principal) (responder principal))
  (map-get? emergency-access { patient: patient, responder: responder })
)

(define-read-only (check-emergency-access-validity (patient principal) (responder principal))
  (match (map-get? emergency-access { patient: patient, responder: responder })
    permission (and 
      (get active permission)
      (< stacks-block-height (get expires-at permission))
    )
    false
  )
)


(define-map patient-privacy-preferences
  { patient: principal }
  {
    default-access-level: (string-ascii 20),
    min-access-duration: uint,
    max-access-duration: uint,
    auto-approve-emergencies: bool,
    require-reason: bool,
    data-sharing-consent: bool,
    notification-preference: (string-ascii 20),
    created-at: uint,
    updated-at: uint
  }
)

(define-map privacy-templates
  { template-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    default-access-level: (string-ascii 20),
    min-duration: uint,
    max-duration: uint,
    auto-emergencies: bool,
    require-reason: bool,
    created-by: principal
  }
)

(define-data-var template-counter uint u0)

(define-public (set-privacy-preferences 
  (default-access-level (string-ascii 20))
  (min-duration uint)
  (max-duration uint)
  (auto-approve-emergencies bool)
  (require-reason bool)
  (data-sharing-consent bool)
  (notification-preference (string-ascii 20)))
  (let ((patient tx-sender))
    (asserts! (is-some (map-get? patients { patient: patient })) ERR_NOT_FOUND)
    (asserts! (and (> min-duration u0) (<= max-duration u8760) (>= max-duration min-duration)) ERR_INVALID_PREFERENCE)
    (ok (map-set patient-privacy-preferences
      { patient: patient }
      {
        default-access-level: default-access-level,
        min-access-duration: min-duration,
        max-access-duration: max-duration,
        auto-approve-emergencies: auto-approve-emergencies,
        require-reason: require-reason,
        data-sharing-consent: data-sharing-consent,
        notification-preference: notification-preference,
        created-at: stacks-block-height,
        updated-at: stacks-block-height
      }
    ))
  )
)

(define-public (create-privacy-template
  (name (string-ascii 50))
  (description (string-ascii 200))
  (default-access-level (string-ascii 20))
  (min-duration uint)
  (max-duration uint)
  (auto-emergencies bool)
  (require-reason bool))
  (let ((template-id (var-get template-counter)))
    (asserts! (and (> min-duration u0) (<= max-duration u8760) (>= max-duration min-duration)) ERR_INVALID_PREFERENCE)
    (map-set privacy-templates
      { template-id: template-id }
      {
        name: name,
        description: description,
        default-access-level: default-access-level,
        min-duration: min-duration,
        max-duration: max-duration,
        auto-emergencies: auto-emergencies,
        require-reason: require-reason,
        created-by: tx-sender
      }
    )
    (var-set template-counter (+ template-id u1))
    (ok template-id)
  )
)

(define-read-only (get-patient-privacy-preferences (patient principal))
  (map-get? patient-privacy-preferences { patient: patient })
)

(define-read-only (get-privacy-template (template-id uint))
  (map-get? privacy-templates { template-id: template-id })
)

(define-read-only (check-access-compliance (patient principal) (requested-duration uint) (access-level (string-ascii 20)))
  (match (map-get? patient-privacy-preferences { patient: patient })
    preferences (and
      (>= requested-duration (get min-access-duration preferences))
      (<= requested-duration (get max-access-duration preferences))
    )
    true
  )
)