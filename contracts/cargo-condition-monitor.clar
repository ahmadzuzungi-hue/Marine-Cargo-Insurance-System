;; Cargo Condition Monitor Contract
;; Temperature, humidity, and shock sensor integration for cargo condition tracking

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-SENSOR-DATA (err u202))
(define-constant ERR-THRESHOLD-BREACH (err u203))
(define-constant ERR-ALREADY-EXISTS (err u204))
(define-constant ERR-INSUFFICIENT-FUNDS (err u205))
(define-constant ERR-UNAUTHORIZED-SENSOR (err u206))
(define-constant ERR-INVALID-CONTAINER (err u207))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u208))

;; Sensor data limits and thresholds
(define-constant MIN-TEMPERATURE -40000) ;; -40C in millidegrees
(define-constant MAX-TEMPERATURE 80000)  ;; 80C in millidegrees
(define-constant MIN-HUMIDITY u0)        ;; 0% humidity
(define-constant MAX-HUMIDITY u100000)   ;; 100% humidity (in thousandths)
(define-constant MAX-SHOCK-LEVEL u10000) ;; Maximum G-force in thousandths
(define-constant SENSOR-TIMEOUT u14400)  ;; 4 hours in seconds
(define-constant CLAIM-PROCESSING-TIME u86400) ;; 24 hours

;; Data Variables
(define-data-var contract-active bool true)
(define-data-var total-containers uint u0)
(define-data-var total-sensors uint u0)
(define-data-var total-readings uint u0)
(define-data-var total-breaches uint u0)
(define-data-var auto-claim-enabled bool true)

;; Data Maps
(define-map containers
  { container-id: (string-ascii 32) }
  {
    owner: principal,
    cargo-type: (string-ascii 64),
    cargo-value: uint,
    origin: (string-ascii 32),
    destination: (string-ascii 32),
    vessel-id: (string-ascii 32),
    seal-number: (string-ascii 16),
    loading-date: uint,
    expected-delivery: uint,
    status: (string-ascii 16),
    created-at: uint
  }
)

(define-map container-thresholds
  { container-id: (string-ascii 32) }
  {
    min-temperature: int,
    max-temperature: int,
    min-humidity: uint,
    max-humidity: uint,
    max-shock: uint,
    monitoring-active: bool,
    alert-frequency: uint
  }
)

(define-map sensor-devices
  { sensor-id: (string-ascii 32) }
  {
    device-type: (string-ascii 16),
    manufacturer: (string-ascii 32),
    model: (string-ascii 32),
    firmware-version: (string-ascii 16),
    calibration-date: uint,
    battery-level: uint,
    status: (string-ascii 16),
    container-id: (string-ascii 32),
    authorized: bool,
    last-heartbeat: uint
  }
)

(define-map sensor-readings
  { reading-id: uint }
  {
    container-id: (string-ascii 32),
    sensor-id: (string-ascii 32),
    timestamp: uint,
    temperature: int,
    humidity: uint,
    shock-level: uint,
    vibration-level: uint,
    light-exposure: uint,
    door-status: bool,
    gps-lat: int,
    gps-lon: int,
    battery-voltage: uint
  }
)

(define-map condition-breaches
  { breach-id: uint }
  {
    container-id: (string-ascii 32),
    sensor-id: (string-ascii 32),
    breach-type: (string-ascii 16),
    severity-level: uint,
    breach-timestamp: uint,
    detection-timestamp: uint,
    measured-value: int,
    threshold-value: int,
    duration: uint,
    acknowledged: bool,
    claim-processed: bool
  }
)

;; Public Functions

;; Register a new container for monitoring
(define-public (register-container
    (container-id (string-ascii 32))
    (cargo-type (string-ascii 64))
    (cargo-value uint)
    (origin (string-ascii 32))
    (destination (string-ascii 32))
    (vessel-id (string-ascii 32))
    (seal-number (string-ascii 16))
    (expected-delivery uint)
  )
  (begin
    (asserts! (is-none (map-get? containers { container-id: container-id })) ERR-ALREADY-EXISTS)
    (asserts! (> expected-delivery burn-block-height) ERR-INVALID-SENSOR-DATA)
    
    (map-set containers
      { container-id: container-id }
      {
        owner: tx-sender,
        cargo-type: cargo-type,
        cargo-value: cargo-value,
        origin: origin,
        destination: destination,
        vessel-id: vessel-id,
        seal-number: seal-number,
        loading-date: burn-block-height,
        expected-delivery: expected-delivery,
        status: "active",
        created-at: burn-block-height
      }
    )
    
    (var-set total-containers (+ (var-get total-containers) u1))
    (ok true)
  )
)

;; Set monitoring thresholds for a container
(define-public (set-container-thresholds
    (container-id (string-ascii 32))
    (min-temp int)
    (max-temp int)
    (min-hum uint)
    (max-hum uint)
    (max-shock-level uint)
  )
  (let
    (
      (container-data (unwrap! (map-get? containers { container-id: container-id }) ERR-NOT-FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender (get owner container-data)) ERR-OWNER-ONLY)
      (asserts! (< min-temp max-temp) ERR-INVALID-SENSOR-DATA)
      (asserts! (< min-hum max-hum) ERR-INVALID-SENSOR-DATA)
      
      (map-set container-thresholds
        { container-id: container-id }
        {
          min-temperature: min-temp,
          max-temperature: max-temp,
          min-humidity: min-hum,
          max-humidity: max-hum,
          max-shock: max-shock-level,
          monitoring-active: true,
          alert-frequency: u300
        }
      )
      
      (ok true)
    )
  )
)

;; Register a sensor device
(define-public (register-sensor
    (sensor-id (string-ascii 32))
    (device-type (string-ascii 16))
    (manufacturer (string-ascii 32))
    (model (string-ascii 32))
    (firmware-version (string-ascii 16))
    (container-id (string-ascii 32))
  )
  (begin
    (asserts! (is-some (map-get? containers { container-id: container-id })) ERR-INVALID-CONTAINER)
    (asserts! (is-none (map-get? sensor-devices { sensor-id: sensor-id })) ERR-ALREADY-EXISTS)
    
    (map-set sensor-devices
      { sensor-id: sensor-id }
      {
        device-type: device-type,
        manufacturer: manufacturer,
        model: model,
        firmware-version: firmware-version,
        calibration-date: burn-block-height,
        battery-level: u100000,
        status: "active",
        container-id: container-id,
        authorized: true,
        last-heartbeat: burn-block-height
      }
    )
    
    (var-set total-sensors (+ (var-get total-sensors) u1))
    (ok true)
  )
)

;; Record sensor reading
(define-public (record-sensor-reading
    (container-id (string-ascii 32))
    (sensor-id (string-ascii 32))
    (temperature int)
    (humidity uint)
    (shock-level uint)
    (vibration-level uint)
    (light-exposure uint)
    (door-status bool)
    (gps-lat int)
    (gps-lon int)
    (battery-voltage uint)
  )
  (let
    (
      (reading-id (+ (var-get total-readings) u1))
      (sensor-data (unwrap! (map-get? sensor-devices { sensor-id: sensor-id }) ERR-NOT-FOUND))
    )
    (begin
      (asserts! (get authorized sensor-data) ERR-UNAUTHORIZED-SENSOR)
      (asserts! (is-eq (get container-id sensor-data) container-id) ERR-INVALID-CONTAINER)
      (asserts! (validate-sensor-data temperature humidity shock-level) (ok false))
      
      ;; Record the reading
      (map-set sensor-readings
        { reading-id: reading-id }
        {
          container-id: container-id,
          sensor-id: sensor-id,
          timestamp: burn-block-height,
          temperature: temperature,
          humidity: humidity,
          shock-level: shock-level,
          vibration-level: vibration-level,
          light-exposure: light-exposure,
          door-status: door-status,
          gps-lat: gps-lat,
          gps-lon: gps-lon,
          battery-voltage: battery-voltage
        }
      )
      
      ;; Update sensor heartbeat
      (map-set sensor-devices
        { sensor-id: sensor-id }
        (merge sensor-data { last-heartbeat: burn-block-height, battery-level: battery-voltage })
      )
      
      (var-set total-readings reading-id)
      
      ;; Check for threshold breaches
      (try! (check-condition-breaches container-id sensor-id temperature humidity shock-level))
      
      (ok reading-id)
    )
  )
)

;; Read-only Functions
(define-read-only (get-container-info (container-id (string-ascii 32)))
  (map-get? containers { container-id: container-id })
)

(define-read-only (get-container-thresholds (container-id (string-ascii 32)))
  (map-get? container-thresholds { container-id: container-id })
)

(define-read-only (get-sensor-info (sensor-id (string-ascii 32)))
  (map-get? sensor-devices { sensor-id: sensor-id })
)

(define-read-only (get-sensor-reading (reading-id uint))
  (map-get? sensor-readings { reading-id: reading-id })
)

(define-read-only (get-condition-breach (breach-id uint))
  (map-get? condition-breaches { breach-id: breach-id })
)

(define-read-only (get-contract-stats)
  {
    total-containers: (var-get total-containers),
    total-sensors: (var-get total-sensors),
    total-readings: (var-get total-readings),
    total-breaches: (var-get total-breaches),
    contract-active: (var-get contract-active),
    auto-claim-enabled: (var-get auto-claim-enabled)
  }
)

;; Private Functions
(define-private (validate-sensor-data (temperature int) (humidity uint) (shock-level uint))
  (and
    (and (>= temperature MIN-TEMPERATURE) (<= temperature MAX-TEMPERATURE))
    (and (>= humidity MIN-HUMIDITY) (<= humidity MAX-HUMIDITY))
    (<= shock-level MAX-SHOCK-LEVEL)
  )
)

(define-private (check-condition-breaches (container-id (string-ascii 32)) (sensor-id (string-ascii 32)) (temp int) (hum uint) (shock uint))
  (let
    (
      (thresholds (map-get? container-thresholds { container-id: container-id }))
    )
    (match thresholds
      threshold-data
      (begin
        ;; Simple breach checks
        (if (or (< temp (get min-temperature threshold-data)) (> temp (get max-temperature threshold-data)))
          (try! (create-breach container-id sensor-id "temperature" temp (if (< temp (get min-temperature threshold-data)) (get min-temperature threshold-data) (get max-temperature threshold-data))))
          (ok true)
        )
        (if (> shock (get max-shock threshold-data))
          (try! (create-breach container-id sensor-id "shock" (to-int shock) (to-int (get max-shock threshold-data))))
          (ok true)
        )
        (ok true)
      )
      (ok true)
    )
  )
)

(define-private (create-breach (container-id (string-ascii 32)) (sensor-id (string-ascii 32)) (breach-type (string-ascii 16)) (measured-value int) (threshold-value int))
  (let
    (
      (breach-id (+ (var-get total-breaches) u1))
      (severity (calculate-severity-level breach-type measured-value threshold-value))
    )
    (begin
      (map-set condition-breaches
        { breach-id: breach-id }
        {
          container-id: container-id,
          sensor-id: sensor-id,
          breach-type: breach-type,
          severity-level: severity,
          breach-timestamp: burn-block-height,
          detection-timestamp: burn-block-height,
          measured-value: measured-value,
          threshold-value: threshold-value,
          duration: u0,
          acknowledged: false,
          claim-processed: false
        }
      )
      
      (var-set total-breaches breach-id)
      (ok breach-id)
    )
  )
)

(define-private (calculate-severity-level (breach-type (string-ascii 16)) (measured-value int) (threshold-value int))
  ;; Simple severity calculation based on deviation from threshold
  (let
    (
      (deviation (if (> measured-value threshold-value) 
                   (- measured-value threshold-value) 
                   (- threshold-value measured-value)))
    )
    (if (> deviation (* threshold-value 2))
      u10  ;; Critical
      (if (> deviation threshold-value)
        u8   ;; High
        (if (> deviation (/ threshold-value 2))
          u5 ;; Medium
          u3 ;; Low
        )
      )
    )
  )
)

;; Initialize contract
(begin
  (var-set contract-active true)
  (var-set auto-claim-enabled true)
)