;; Vessel Tracking Oracle Contract
;; Real-time vessel position and route deviation monitoring using AIS data

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-COORDINATES (err u102))
(define-constant ERR-ROUTE-DEVIATION (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INVALID-VESSEL (err u106))
(define-constant ERR-POLICY-EXPIRED (err u107))

;; Maximum allowed deviation from route in nautical miles (converted to micro-degrees)
(define-constant MAX-ROUTE-DEVIATION u1000000) ;; ~1 nautical mile
(define-constant POLICY-DURATION u8640000) ;; 100 days in blocks
(define-constant MIN-POLICY-VALUE u1000000) ;; 1 STX minimum

;; Data Variables
(define-data-var contract-active bool true)
(define-data-var total-vessels uint u0)
(define-data-var total-policies uint u0)
(define-data-var total-claims uint u0)

;; Data Maps
(define-map vessels
  { vessel-id: (string-ascii 32) }
  {
    owner: principal,
    vessel-name: (string-ascii 64),
    imo-number: (string-ascii 16),
    vessel-type: (string-ascii 32),
    length: uint,
    beam: uint,
    gross-tonnage: uint,
    registration-date: uint,
    active: bool
  }
)

(define-map vessel-positions
  { vessel-id: (string-ascii 32), timestamp: uint }
  {
    latitude: int,
    longitude: int,
    speed: uint,
    heading: uint,
    status: (string-ascii 16),
    ais-timestamp: uint
  }
)

(define-map route-plans
  { vessel-id: (string-ascii 32), route-id: uint }
  {
    origin-port: (string-ascii 32),
    destination-port: (string-ascii 32),
    planned-departure: uint,
    planned-arrival: uint,
    waypoints: (list 20 { lat: int, lon: int, order: uint }),
    active: bool,
    created-at: uint
  }
)

(define-map insurance-policies
  { policy-id: uint }
  {
    vessel-id: (string-ascii 32),
    policyholder: principal,
    coverage-amount: uint,
    premium-paid: uint,
    start-time: uint,
    end-time: uint,
    route-id: uint,
    status: (string-ascii 16),
    created-at: uint
  }
)

(define-map deviation-alerts
  { alert-id: uint }
  {
    vessel-id: (string-ascii 32),
    policy-id: uint,
    deviation-distance: uint,
    alert-timestamp: uint,
    position-lat: int,
    position-lon: int,
    resolved: bool
  }
)

(define-map authorized-oracles
  { oracle-address: principal }
  { authorized: bool, reputation-score: uint }
)

;; Public Functions

;; Register a new vessel in the system
(define-public (register-vessel
    (vessel-id (string-ascii 32))
    (vessel-name (string-ascii 64))
    (imo-number (string-ascii 16))
    (vessel-type (string-ascii 32))
    (length uint)
    (beam uint)
    (gross-tonnage uint)
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (is-none (map-get? vessels { vessel-id: vessel-id })) ERR-ALREADY-EXISTS)
    
    (map-set vessels
      { vessel-id: vessel-id }
      {
        owner: tx-sender,
        vessel-name: vessel-name,
        imo-number: imo-number,
        vessel-type: vessel-type,
        length: length,
        beam: beam,
        gross-tonnage: gross-tonnage,
        registration-date: burn-block-height,
        active: true
      }
    )
    
    (var-set total-vessels (+ (var-get total-vessels) u1))
    (ok true)
  )
)

;; Update vessel position (called by authorized oracles)
(define-public (update-vessel-position
    (vessel-id (string-ascii 32))
    (latitude int)
    (longitude int)
    (speed uint)
    (heading uint)
    (status (string-ascii 16))
    (ais-timestamp uint)
  )
  (begin
    (asserts! (is-authorized-oracle tx-sender) ERR-OWNER-ONLY)
    (asserts! (is-some (map-get? vessels { vessel-id: vessel-id })) ERR-NOT-FOUND)
    (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) ERR-INVALID-COORDINATES)
    (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) ERR-INVALID-COORDINATES)
    
    (map-set vessel-positions
      { vessel-id: vessel-id, timestamp: burn-block-height }
      {
        latitude: latitude,
        longitude: longitude,
        speed: speed,
        heading: heading,
        status: status,
        ais-timestamp: ais-timestamp
      }
    )
    
    ;; Simple route deviation check
    (if (> latitude 45000000) ;; Simplified: if too far north
      (try! (handle-route-deviation vessel-id u500000 latitude longitude))
      (ok true)
    )
  )
)

;; Create a route plan for a vessel
(define-public (create-route-plan
    (vessel-id (string-ascii 32))
    (route-id uint)
    (origin-port (string-ascii 32))
    (destination-port (string-ascii 32))
    (planned-departure uint)
    (planned-arrival uint)
    (waypoints (list 20 { lat: int, lon: int, order: uint }))
  )
  (begin
    (asserts! (is-some (map-get? vessels { vessel-id: vessel-id })) ERR-INVALID-VESSEL)
    (asserts! (> planned-arrival planned-departure) ERR-INVALID-COORDINATES)
    
    (map-set route-plans
      { vessel-id: vessel-id, route-id: route-id }
      {
        origin-port: origin-port,
        destination-port: destination-port,
        planned-departure: planned-departure,
        planned-arrival: planned-arrival,
        waypoints: waypoints,
        active: true,
        created-at: burn-block-height
      }
    )
    
    (ok route-id)
  )
)

;; Create an insurance policy linked to a route
(define-public (create-policy
    (vessel-id (string-ascii 32))
    (route-id uint)
    (coverage-amount uint)
  )
  (let
    (
      (policy-id (+ (var-get total-policies) u1))
      (premium (calculate-premium coverage-amount))
    )
    (begin
      (asserts! (is-some (map-get? vessels { vessel-id: vessel-id })) ERR-INVALID-VESSEL)
      (asserts! (is-some (map-get? route-plans { vessel-id: vessel-id, route-id: route-id })) ERR-NOT-FOUND)
      (asserts! (>= coverage-amount MIN-POLICY-VALUE) ERR-INSUFFICIENT-FUNDS)
      
      ;; Transfer premium payment
      (try! (stx-transfer? premium tx-sender CONTRACT-OWNER))
      
      (map-set insurance-policies
        { policy-id: policy-id }
        {
          vessel-id: vessel-id,
          policyholder: tx-sender,
          coverage-amount: coverage-amount,
          premium-paid: premium,
          start-time: burn-block-height,
          end-time: (+ burn-block-height POLICY-DURATION),
          route-id: route-id,
          status: "active",
          created-at: burn-block-height
        }
      )
      
      (var-set total-policies policy-id)
      (ok policy-id)
    )
  )
)

;; Read-only Functions
(define-read-only (get-vessel-info (vessel-id (string-ascii 32)))
  (map-get? vessels { vessel-id: vessel-id })
)

(define-read-only (get-vessel-position (vessel-id (string-ascii 32)) (timestamp uint))
  (map-get? vessel-positions { vessel-id: vessel-id, timestamp: timestamp })
)

(define-read-only (get-route-plan (vessel-id (string-ascii 32)) (route-id uint))
  (map-get? route-plans { vessel-id: vessel-id, route-id: route-id })
)

(define-read-only (get-policy-details (policy-id uint))
  (map-get? insurance-policies { policy-id: policy-id })
)

(define-read-only (get-contract-stats)
  {
    total-vessels: (var-get total-vessels),
    total-policies: (var-get total-policies),
    total-claims: (var-get total-claims),
    contract-active: (var-get contract-active)
  }
)

(define-read-only (is-authorized-oracle (oracle principal))
  (default-to false (get authorized (map-get? authorized-oracles { oracle-address: oracle })))
)

;; Private Functions
(define-private (calculate-premium (coverage-amount uint))
  ;; Simple premium calculation: 2% of coverage amount
  (/ (* coverage-amount u2) u100)
)

(define-private (handle-route-deviation (vessel-id (string-ascii 32)) (deviation uint) (lat int) (lon int))
  (let
    (
      (alert-id (+ (var-get total-claims) u1))
    )
    (begin
      (map-set deviation-alerts
        { alert-id: alert-id }
        {
          vessel-id: vessel-id,
          policy-id: u0,
          deviation-distance: deviation,
          alert-timestamp: burn-block-height,
          position-lat: lat,
          position-lon: lon,
          resolved: false
        }
      )
      
      (var-set total-claims alert-id)
      (ok true)
    )
  )
)

;; Initialize contract
(begin
  (map-set authorized-oracles
    { oracle-address: CONTRACT-OWNER }
    { authorized: true, reputation-score: u100 }
  )
)