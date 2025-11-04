(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_NOT_FOUND (err u301))
(define-constant ERR_ALREADY_EXISTS (err u302))
(define-constant ERR_INVALID_WINDOW (err u303))
(define-constant ERR_OUTSIDE_WINDOW (err u304))
(define-constant ERR_INVALID_RECURRENCE (err u305))

(define-map access-windows
  { patient: principal, provider: principal, window-id: uint }
  {
    start-block: uint,
    end-block: uint,
    daily-start-hour: uint,
    daily-end-hour: uint,
    allowed-days: (list 7 bool),
    is-recurring: bool,
    active: bool,
    created-at: uint
  }
)

(define-map window-usage
  { patient: principal, provider: principal, window-id: uint }
  {
    total-accesses: uint,
    last-access: uint,
    first-access: uint
  }
)

(define-data-var window-counter uint u0)
(define-constant BLOCKS_PER_HOUR u6)

(define-public (create-access-window
  (provider principal)
  (start-block uint)
  (end-block uint)
  (daily-start-hour uint)
  (daily-end-hour uint)
  (allowed-days (list 7 bool))
  (is-recurring bool))
  (let (
    (patient tx-sender)
    (window-id (var-get window-counter))
  )
    (asserts! (< start-block end-block) ERR_INVALID_WINDOW)
    (asserts! (and (< daily-start-hour u24) (< daily-end-hour u24)) ERR_INVALID_WINDOW)
    (asserts! (< daily-start-hour daily-end-hour) ERR_INVALID_WINDOW)
    (asserts! (is-eq (len allowed-days) u7) ERR_INVALID_WINDOW)
    
    (map-set access-windows
      { patient: patient, provider: provider, window-id: window-id }
      {
        start-block: start-block,
        end-block: end-block,
        daily-start-hour: daily-start-hour,
        daily-end-hour: daily-end-hour,
        allowed-days: allowed-days,
        is-recurring: is-recurring,
        active: true,
        created-at: stacks-block-height
      }
    )
    (var-set window-counter (+ window-id u1))
    (ok window-id)
  )
)

(define-public (deactivate-window (provider principal) (window-id uint))
  (let (
    (patient tx-sender)
    (window (unwrap! (map-get? access-windows 
      { patient: patient, provider: provider, window-id: window-id }) ERR_NOT_FOUND))
  )
    (ok (map-set access-windows
      { patient: patient, provider: provider, window-id: window-id }
      (merge window { active: false })
    ))
  )
)

(define-public (validate-and-record-access 
  (patient principal) 
  (window-id uint))
  (let (
    (provider tx-sender)
    (window (unwrap! (map-get? access-windows 
      { patient: patient, provider: provider, window-id: window-id }) ERR_NOT_FOUND))
    (current-block stacks-block-height)
    (usage (default-to 
      { total-accesses: u0, last-access: u0, first-access: u0 }
      (map-get? window-usage { patient: patient, provider: provider, window-id: window-id })))
  )
    (asserts! (get active window) ERR_UNAUTHORIZED)
    (asserts! (and (>= current-block (get start-block window)) 
                   (<= current-block (get end-block window))) ERR_OUTSIDE_WINDOW)
    (asserts! (is-within-time-window window current-block) ERR_OUTSIDE_WINDOW)
    
    (map-set window-usage
      { patient: patient, provider: provider, window-id: window-id }
      {
        total-accesses: (+ (get total-accesses usage) u1),
        last-access: current-block,
        first-access: (if (is-eq (get total-accesses usage) u0) 
                          current-block 
                          (get first-access usage))
      }
    )
    (ok true)
  )
)

(define-read-only (is-within-time-window (window (tuple 
  (start-block uint) (end-block uint) (daily-start-hour uint) 
  (daily-end-hour uint) (allowed-days (list 7 bool)) 
  (is-recurring bool) (active bool) (created-at uint))) 
  (current-block uint))
  (let (
    (blocks-since-start (- current-block (get start-block window)))
    (blocks-per-day (* BLOCKS_PER_HOUR u24))
    (day-index (mod (/ blocks-since-start blocks-per-day) u7))
    (blocks-today (mod blocks-since-start blocks-per-day))
    (current-hour (/ blocks-today BLOCKS_PER_HOUR))
    (is-allowed-day (default-to false (element-at (get allowed-days window) day-index)))
    (is-allowed-hour (and (>= current-hour (get daily-start-hour window)) 
                          (< current-hour (get daily-end-hour window))))
  )
    (if (get is-recurring window)
      (and is-allowed-day is-allowed-hour)
      is-allowed-hour
    )
  )
)

(define-read-only (get-access-window 
  (patient principal) 
  (provider principal) 
  (window-id uint))
  (map-get? access-windows { patient: patient, provider: provider, window-id: window-id })
)

(define-read-only (get-window-usage 
  (patient principal) 
  (provider principal) 
  (window-id uint))
  (map-get? window-usage { patient: patient, provider: provider, window-id: window-id })
)

(define-read-only (check-current-access-allowed 
  (patient principal) 
  (provider principal) 
  (window-id uint))
  (match (map-get? access-windows { patient: patient, provider: provider, window-id: window-id })
    window (and
      (get active window)
      (>= stacks-block-height (get start-block window))
      (<= stacks-block-height (get end-block window))
      (is-within-time-window window stacks-block-height)
    )
    false
  )
)
