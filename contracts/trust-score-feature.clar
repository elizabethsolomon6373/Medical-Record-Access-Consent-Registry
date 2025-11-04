(define-constant ERR_INVALID_RATING (err u111))
(define-constant ERR_DUPLICATE_FEEDBACK (err u112))
(define-constant ERR_TRUST_THRESHOLD_NOT_MET (err u113))

(define-map provider-trust-scores
  { provider: principal }
  {
    total-score: uint,
    feedback-count: uint,
    last-updated: uint,
    average-score: uint
  }
)

(define-map patient-feedback
  { patient: principal, provider: principal, access-id: uint }
  {
    rating: uint,
    submitted-at: uint,
    access-duration: uint,
    was-emergency: bool
  }
)

(define-data-var feedback-counter uint u0)
(define-constant MIN_TRUST_SCORE u30)
(define-constant MAX_RATING u50)

(define-public (submit-provider-feedback 
  (provider principal) 
  (rating uint) 
  (access-duration uint) 
  (was-emergency bool))
  (let (
    (patient tx-sender)
    (feedback-id (var-get feedback-counter))
    (existing-feedback (map-get? patient-feedback { patient: patient, provider: provider, access-id: feedback-id }))
    (current-trust (default-to 
      { total-score: u0, feedback-count: u0, last-updated: u0, average-score: u0 }
      (map-get? provider-trust-scores { provider: provider })))
  )
    (asserts! (and (>= rating u10) (<= rating MAX_RATING)) ERR_INVALID_RATING)
    (asserts! (is-none existing-feedback) ERR_DUPLICATE_FEEDBACK)
    
    (map-set patient-feedback
      { patient: patient, provider: provider, access-id: feedback-id }
      {
        rating: rating,
        submitted-at: stacks-block-height,
        access-duration: access-duration,
        was-emergency: was-emergency
      }
    )
    
    (let (
      (new-total (+ (get total-score current-trust) rating))
      (new-count (+ (get feedback-count current-trust) u1))
      (new-average (/ new-total new-count))
    )
      (map-set provider-trust-scores
        { provider: provider }
        {
          total-score: new-total,
          feedback-count: new-count,
          last-updated: stacks-block-height,
          average-score: new-average
        }
      )
    )
    
    (var-set feedback-counter (+ feedback-id u1))
    (ok feedback-id)
  )
)

(define-public (validate-provider-trust (provider principal))
  (let (
    (trust-score (get-provider-trust-score provider))
  )
    (asserts! (>= trust-score MIN_TRUST_SCORE) ERR_TRUST_THRESHOLD_NOT_MET)
    (ok trust-score)
  )
)

(define-read-only (get-provider-trust-score (provider principal))
  (match (map-get? provider-trust-scores { provider: provider })
    trust-data (get average-score trust-data)
    u25
  )
)

(define-read-only (get-provider-feedback-summary (provider principal))
  (map-get? provider-trust-scores { provider: provider })
)

(define-read-only (get-patient-feedback-record (patient principal) (provider principal) (access-id uint))
  (map-get? patient-feedback { patient: patient, provider: provider, access-id: access-id })
)

(define-read-only (check-trust-eligibility (provider principal))
  (>= (get-provider-trust-score provider) MIN_TRUST_SCORE)
)
