;; Port Delay Processor Contract
;; Automated compensation for port delays based on official port data feeds

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u300))
(define-constant ERR-NOT-FOUND (err u301))
(define-constant ERR-INVALID-PORT-DATA (err u302))
(define-constant ERR-DELAY-ALREADY-PROCESSED (err u303))
(define-constant ERR-ALREADY-EXISTS (err u304))
(define-constant ERR-INSUFFICIENT-FUNDS (err u305))
(define-constant ERR-UNAUTHORIZED-ORACLE (err u306))
(define-constant ERR-INVALID-VESSEL (err u307))
(define-constant ERR-COMPENSATION-LIMIT-EXCEEDED (err u308))
(define-constant ERR-INVALID-TIME-RANGE (err u309))

;; Delay compensation parameters
(define-constant MIN-DELAY-HOURS u6)           ;; Minimum delay for compensation (6 hours)
(define-constant MAX-COMPENSATION-DAYS u30)    ;; Maximum compensation period (30 days)
(define-constant BASE-COMPENSATION-RATE u100)  ;; Base rate per hour (in STX microtokens)
(define-constant SEVERITY-MULTIPLIER u2)       ;; Multiplier for severe delays
(define-constant PROCESSING-TIMEOUT u86400)    ;; 24 hours for processing
(define-constant MAX-DAILY-COMPENSATION u100000000) ;; 100 STX daily limit

;; Data Variables
(define-data-var contract-active bool true)
(define-data-var total-ports uint u0)
(define-data-var total-arrivals uint u0)
(define-data-var total-delays uint u0)
(define-data-var total-compensations uint u0)
(define-data-var compensation-pool uint u0)

;; Data Maps
(define-map ports
  { port-code: (string-ascii 8) }
  {
    port-name: (string-ascii 64),
    country: (string-ascii 32),
    timezone: (string-ascii 8),
    operational-hours-start: uint,
    operational-hours-end: uint,
    average-processing-time: uint,
    congestion-level: uint,
    weather-risk-factor: uint,
    active: bool,
    last-updated: uint
  }
)

(define-map port-authorities
  { authority-address: principal }
  {
    port-code: (string-ascii 8),
    authorized: bool,
    reputation-score: uint,
    data-feeds-count: uint,
    last-update: uint
  }
)

(define-map vessel-arrivals
  { arrival-id: uint }
  {
    vessel-id: (string-ascii 32),
    port-code: (string-ascii 8),
    scheduled-arrival: uint,
    actual-arrival: uint,
    scheduled-departure: uint,
    actual-departure: uint,
    cargo-containers: (list 10 (string-ascii 32)),
    delay-reason: (string-ascii 64),
    processing-status: (string-ascii 16),
    reported-by: principal,
    created-at: uint
  }
)

(define-map port-delays
  { delay-id: uint }
  {
    arrival-id: uint,
    vessel-id: (string-ascii 32),
    port-code: (string-ascii 8),
    delay-type: (string-ascii 32),
    delay-hours: uint,
    delay-reason: (string-ascii 128),
    severity-level: uint,
    weather-related: bool,
    port-congestion: bool,
    customs-delay: bool,
    mechanical-issue: bool,
    force-majeure: bool,
    compensation-eligible: bool,
    detected-at: uint
  }
)

(define-map delay-compensations
  { compensation-id: uint }
  {
    delay-id: uint,
    beneficiary: principal,
    vessel-id: (string-ascii 32),
    port-code: (string-ascii 8),
    delay-hours: uint,
    base-rate: uint,
    severity-multiplier: uint,
    total-amount: uint,
    processing-fee: uint,
    net-compensation: uint,
    claim-submitted: uint,
    processed-at: uint,
    status: (string-ascii 16),
    approval-required: bool
  }
)

;; Public Functions

;; Register a new port in the system
(define-public (register-port
    (port-code (string-ascii 8))
    (port-name (string-ascii 64))
    (country (string-ascii 32))
    (timezone (string-ascii 8))
    (operational-start uint)
    (operational-end uint)
    (avg-processing-time uint)
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (is-none (map-get? ports { port-code: port-code })) ERR-ALREADY-EXISTS)
    (asserts! (< operational-start operational-end) ERR-INVALID-PORT-DATA)
    
    (map-set ports
      { port-code: port-code }
      {
        port-name: port-name,
        country: country,
        timezone: timezone,
        operational-hours-start: operational-start,
        operational-hours-end: operational-end,
        average-processing-time: avg-processing-time,
        congestion-level: u3,
        weather-risk-factor: u2,
        active: true,
        last-updated: burn-block-height
      }
    )
    
    (var-set total-ports (+ (var-get total-ports) u1))
    (ok true)
  )
)

;; Authorize a port authority to submit data
(define-public (authorize-port-authority
    (authority principal)
    (port-code (string-ascii 8))
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (is-some (map-get? ports { port-code: port-code })) ERR-NOT-FOUND)
    
    (map-set port-authorities
      { authority-address: authority }
      {
        port-code: port-code,
        authorized: true,
        reputation-score: u100,
        data-feeds-count: u0,
        last-update: burn-block-height
      }
    )
    
    (ok true)
  )
)

;; Report vessel arrival at port
(define-public (report-vessel-arrival
    (vessel-id (string-ascii 32))
    (port-code (string-ascii 8))
    (scheduled-arrival uint)
    (actual-arrival uint)
    (scheduled-departure uint)
    (cargo-containers (list 10 (string-ascii 32)))
    (delay-reason (string-ascii 64))
  )
  (let
    (
      (arrival-id (+ (var-get total-arrivals) u1))
      (authority-data (map-get? port-authorities { authority-address: tx-sender }))
    )
    (begin
      (asserts! (is-some authority-data) ERR-UNAUTHORIZED-ORACLE)
      (asserts! (get authorized (unwrap-panic authority-data)) ERR-UNAUTHORIZED-ORACLE)
      (asserts! (is-some (map-get? ports { port-code: port-code })) ERR-NOT-FOUND)
      (asserts! (<= scheduled-arrival actual-arrival) ERR-INVALID-TIME-RANGE)
      
      (map-set vessel-arrivals
        { arrival-id: arrival-id }
        {
          vessel-id: vessel-id,
          port-code: port-code,
          scheduled-arrival: scheduled-arrival,
          actual-arrival: actual-arrival,
          scheduled-departure: scheduled-departure,
          actual-departure: u0,
          cargo-containers: cargo-containers,
          delay-reason: delay-reason,
          processing-status: "arrived",
          reported-by: tx-sender,
          created-at: burn-block-height
        }
      )
      
      (var-set total-arrivals arrival-id)
      
      ;; Check if delay compensation is needed
      (let
        (
          (delay-hours (calculate-delay-hours scheduled-arrival actual-arrival))
        )
        (if (>= delay-hours MIN-DELAY-HOURS)
          (try! (process-delay-detection arrival-id vessel-id port-code delay-hours delay-reason))
          (ok true)
        )
      )
      
      (ok arrival-id)
    )
  )
)

;; Process delay compensation automatically
(define-public (calculate-delay-compensation
    (delay-id uint)
    (beneficiary principal)
  )
  (let
    (
      (delay-data (unwrap! (map-get? port-delays { delay-id: delay-id }) ERR-NOT-FOUND))
      (compensation-id (+ (var-get total-compensations) u1))
      (base-amount (calculate-base-compensation (get delay-hours delay-data)))
      (severity-adjustment (calculate-severity-adjustment (get severity-level delay-data)))
      (total-amount (* base-amount severity-adjustment))
      (processing-fee (/ total-amount u50))
      (net-amount (- total-amount processing-fee))
    )
    (begin
      (asserts! (get compensation-eligible delay-data) ERR-DELAY-ALREADY-PROCESSED)
      (asserts! (<= net-amount MAX-DAILY-COMPENSATION) ERR-COMPENSATION-LIMIT-EXCEEDED)
      
      (map-set delay-compensations
        { compensation-id: compensation-id }
        {
          delay-id: delay-id,
          beneficiary: beneficiary,
          vessel-id: (get vessel-id delay-data),
          port-code: (get port-code delay-data),
          delay-hours: (get delay-hours delay-data),
          base-rate: BASE-COMPENSATION-RATE,
          severity-multiplier: severity-adjustment,
          total-amount: total-amount,
          processing-fee: processing-fee,
          net-compensation: net-amount,
          claim-submitted: burn-block-height,
          processed-at: u0,
          status: "pending",
          approval-required: (> total-amount u10000000)
        }
      )
      
      ;; Mark delay as processed
      (map-set port-delays
        { delay-id: delay-id }
        (merge delay-data { compensation-eligible: false })
      )
      
      (var-set total-compensations compensation-id)
      
      ;; Auto-approve if under threshold
      (if (<= total-amount u10000000)
        (try! (approve-compensation compensation-id))
        (ok true)
      )
      
      (ok compensation-id)
    )
  )
)

;; Read-only Functions
(define-read-only (get-port-info (port-code (string-ascii 8)))
  (map-get? ports { port-code: port-code })
)

(define-read-only (get-vessel-arrival (arrival-id uint))
  (map-get? vessel-arrivals { arrival-id: arrival-id })
)

(define-read-only (get-port-delay (delay-id uint))
  (map-get? port-delays { delay-id: delay-id })
)

(define-read-only (get-delay-compensation (compensation-id uint))
  (map-get? delay-compensations { compensation-id: compensation-id })
)

(define-read-only (get-contract-stats)
  {
    total-ports: (var-get total-ports),
    total-arrivals: (var-get total-arrivals),
    total-delays: (var-get total-delays),
    total-compensations: (var-get total-compensations),
    compensation-pool: (var-get compensation-pool),
    contract-active: (var-get contract-active)
  }
)

(define-read-only (is-authorized-authority (authority principal))
  (default-to false (get authorized (map-get? port-authorities { authority-address: authority })))
)

;; Private Functions
(define-private (calculate-delay-hours (scheduled uint) (actual uint))
  (if (> actual scheduled)
    (/ (- actual scheduled) u3600)
    u0
  )
)

(define-private (process-delay-detection (arrival-id uint) (vessel-id (string-ascii 32)) (port-code (string-ascii 8)) (delay-hours uint) (reason (string-ascii 64)))
  (let
    (
      (delay-id (+ (var-get total-delays) u1))
      (severity (calculate-delay-severity delay-hours reason))
    )
    (begin
      (map-set port-delays
        { delay-id: delay-id }
        {
          arrival-id: arrival-id,
          vessel-id: vessel-id,
          port-code: port-code,
          delay-type: "arrival-delay",
          delay-hours: delay-hours,
          delay-reason: reason,
          severity-level: severity,
          weather-related: (is-weather-related reason),
          port-congestion: (is-congestion-related reason),
          customs-delay: (is-customs-related reason),
          mechanical-issue: (is-mechanical-related reason),
          force-majeure: (is-force-majeure reason),
          compensation-eligible: true,
          detected-at: burn-block-height
        }
      )
      
      (var-set total-delays delay-id)
      (ok delay-id)
    )
  )
)

(define-private (calculate-base-compensation (delay-hours uint))
  (* delay-hours BASE-COMPENSATION-RATE)
)

(define-private (calculate-severity-adjustment (severity-level uint))
  (if (>= severity-level u8)
    u3
    (if (>= severity-level u6)
      u2
      (if (>= severity-level u4)
        u1
        u1
      )
    )
  )
)

(define-private (calculate-delay-severity (delay-hours uint) (reason (string-ascii 64)))
  (if (> delay-hours u72)
    u10
    (if (> delay-hours u48)
      u8
      (if (> delay-hours u24)
        u6
        (if (> delay-hours u12)
          u4
          (if (> delay-hours u6)
            u2
            u1
          )
        )
      )
    )
  )
)

(define-private (approve-compensation (compensation-id uint))
  (let
    (
      (compensation-data (unwrap! (map-get? delay-compensations { compensation-id: compensation-id }) ERR-NOT-FOUND))
    )
    (begin
      ;; Transfer compensation to beneficiary
      (try! (as-contract (stx-transfer? (get net-compensation compensation-data) tx-sender (get beneficiary compensation-data))))
      
      ;; Update compensation status
      (map-set delay-compensations
        { compensation-id: compensation-id }
        (merge compensation-data { status: "approved", processed-at: burn-block-height })
      )
      
      ;; Deduct from compensation pool
      (var-set compensation-pool (- (var-get compensation-pool) (get net-compensation compensation-data)))
      
      (ok true)
    )
  )
)

;; Helper functions for delay categorization
(define-private (is-weather-related (reason (string-ascii 64)))
  (or (is-eq reason "storm") (is-eq reason "rough-seas") (is-eq reason "weather"))
)

(define-private (is-congestion-related (reason (string-ascii 64)))
  (or (is-eq reason "port-congestion") (is-eq reason "berth-unavailable") (is-eq reason "traffic"))
)

(define-private (is-customs-related (reason (string-ascii 64)))
  (or (is-eq reason "customs-delay") (is-eq reason "documentation") (is-eq reason "inspection"))
)

(define-private (is-mechanical-related (reason (string-ascii 64)))
  (or (is-eq reason "engine-failure") (is-eq reason "mechanical") (is-eq reason "maintenance"))
)

(define-private (is-force-majeure (reason (string-ascii 64)))
  (or (is-eq reason "strike") (is-eq reason "pandemic") (is-eq reason "natural-disaster"))
)

;; Initialize contract
(begin
  (var-set contract-active true)
  (var-set compensation-pool u0)
)