;; Clean Air Monitoring Network Smart Contract
;; A decentralized system for citizens to submit and verify air quality data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-already-validated (err u105))
(define-constant err-not-oracle (err u106))
(define-constant err-self-validation (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-already-disputed (err u109))
(define-constant err-not-contributor (err u110))

;; Reward constants
(define-constant base-reward u100)
(define-constant oracle-fee u5)
(define-constant max-streak-bonus u50)
(define-constant streak-multiplier u10)

;; Data validation ranges
(define-constant max-pm25 u500)
(define-constant max-pm10 u1000)
(define-constant max-co2 u5000)
(define-constant max-no2 u500)
(define-constant max-o3 u300)
(define-constant max-temperature u60)
(define-constant max-humidity u100)
(define-constant min-latitude -900000000)
(define-constant max-latitude 900000000)
(define-constant min-longitude -1800000000)
(define-constant max-longitude 1800000000)

;; Data Variables
(define-data-var submission-counter uint u0)
(define-data-var oracle-counter uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Contributor information
(define-map contributors
  principal
  {
    sensor-model: (string-ascii 100),
    organization: (string-ascii 100),
    total-submissions: uint,
    verified-submissions: uint,
    total-rewards: uint,
    registration-height: uint,
    last-submission-height: uint,
    current-streak: uint,
    reputation-score: uint,
    is-active: bool
  }
)

;; Air quality submissions
(define-map submissions
  uint
  {
    contributor: principal,
    pm25: uint,
    pm10: uint,
    co2: uint,
    no2: uint,
    o3: uint,
    temperature: uint,
    humidity: uint,
    latitude: int,
    longitude: int,
    block-height: uint,
    is-validated: bool,
    validation-count: uint,
    is-disputed: bool,
    reward-amount: uint
  }
)

;; Oracle registry
(define-map oracles
  principal
  {
    name: (string-ascii 50),
    total-validations: uint,
    correct-validations: uint,
    total-fees-earned: uint,
    registration-height: uint,
    is-active: bool
  }
)

;; Validation records (submission-id -> oracle -> validation)
(define-map validations
  { submission-id: uint, oracle: principal }
  { is-valid: bool, validated-at: uint }
)

;; Dispute records
(define-map disputes
  uint
  {
    disputer: principal,
    reason: (string-ascii 200),
    dispute-height: uint,
    is-resolved: bool,
    resolution: (optional bool)
  }
)

;; Contributor location tracking (for geographic analysis)
(define-map contributor-locations
  { contributor: principal, submission-id: uint }
  { latitude: int, longitude: int }
)

;; Daily submission tracking for streaks
(define-map daily-submissions
  { contributor: principal, day: uint }
  { count: uint }
)

;; Public Functions

;; Register as a contributor
(define-public (register-contributor (sensor-model (string-ascii 100)) (organization (string-ascii 100)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? contributors caller)) err-already-exists)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (ok (map-set contributors caller {
      sensor-model: sensor-model,
      organization: organization,
      total-submissions: u0,
      verified-submissions: u0,
      total-rewards: u0,
      registration-height: stacks-block-height,
      last-submission-height: u0,
      current-streak: u0,
      reputation-score: u100,
      is-active: true
    }))
  )
)

;; Submit air quality reading
(define-public (submit-reading
  (pm25 uint)
  (pm10 uint)
  (co2 uint)
  (no2 uint)
  (o3 uint)
  (temperature uint)
  (humidity uint)
  (latitude int)
  (longitude int))
  (let
    (
      (caller tx-sender)
      (submission-id (+ (var-get submission-counter) u1))
      (contributor-data (unwrap! (map-get? contributors caller) err-not-contributor))
      (current-day (/ stacks-block-height u144))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (get is-active contributor-data) err-unauthorized)
    
    ;; Validate data ranges
    (asserts! (<= pm25 max-pm25) err-invalid-data)
    (asserts! (<= pm10 max-pm10) err-invalid-data)
    (asserts! (<= co2 max-co2) err-invalid-data)
    (asserts! (<= no2 max-no2) err-invalid-data)
    (asserts! (<= o3 max-o3) err-invalid-data)
    (asserts! (<= temperature max-temperature) err-invalid-data)
    (asserts! (<= humidity max-humidity) err-invalid-data)
    (asserts! (and (>= latitude min-latitude) (<= latitude max-latitude)) err-invalid-data)
    (asserts! (and (>= longitude min-longitude) (<= longitude max-longitude)) err-invalid-data)
    
    ;; Store submission
    (map-set submissions submission-id {
      contributor: caller,
      pm25: pm25,
      pm10: pm10,
      co2: co2,
      no2: no2,
      o3: o3,
      temperature: temperature,
      humidity: humidity,
      latitude: latitude,
      longitude: longitude,
      block-height: stacks-block-height,
      is-validated: false,
      validation-count: u0,
      is-disputed: false,
      reward-amount: u0
    })
    
    ;; Store location
    (map-set contributor-locations
      { contributor: caller, submission-id: submission-id }
      { latitude: latitude, longitude: longitude }
    )
    
    ;; Update daily tracking
    (map-set daily-submissions
      { contributor: caller, day: current-day }
      { count: (+ (default-to u0 (get count (map-get? daily-submissions { contributor: caller, day: current-day }))) u1) }
    )
    
    ;; Update contributor stats
    (map-set contributors caller
      (merge contributor-data {
        total-submissions: (+ (get total-submissions contributor-data) u1),
        last-submission-height: stacks-block-height
      })
    )
    
    (var-set submission-counter submission-id)
    (ok submission-id)
  )
)

;; Oracle validates a submission
(define-public (validate-submission (submission-id uint) (is-valid bool))
  (let
    (
      (caller tx-sender)
      (oracle-data (unwrap! (map-get? oracles caller) err-not-oracle))
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
      (contributor-data (unwrap! (map-get? contributors (get contributor submission)) err-not-found))
    )
    (asserts! (get is-active oracle-data) err-unauthorized)
    (asserts! (not (is-eq caller (get contributor submission))) err-self-validation)
    (asserts! (is-none (map-get? validations { submission-id: submission-id, oracle: caller })) err-already-validated)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    
    ;; Record validation
    (map-set validations
      { submission-id: submission-id, oracle: caller }
      { is-valid: is-valid, validated-at: stacks-block-height }
    )
    
    ;; Update oracle stats
    (map-set oracles caller
      (merge oracle-data {
        total-validations: (+ (get total-validations oracle-data) u1),
        total-fees-earned: (+ (get total-fees-earned oracle-data) oracle-fee)
      })
    )
    
    ;; Update submission validation count
    (let
      (
        (new-validation-count (+ (get validation-count submission) u1))
      )
      (map-set submissions submission-id
        (merge submission { validation-count: new-validation-count })
      )
      
      ;; If this is the first validation and it's positive, mark as validated and distribute rewards
      (if (and is-valid (is-eq new-validation-count u1))
        (begin
          (map-set submissions submission-id
            (merge submission {
              is-validated: true,
              validation-count: new-validation-count
            })
          )
          (try! (distribute-rewards submission-id))
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Register as an oracle
(define-public (register-oracle (name (string-ascii 50)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-none (map-get? oracles caller)) err-already-exists)
    (ok (map-set oracles caller {
      name: name,
      total-validations: u0,
      correct-validations: u0,
      total-fees-earned: u0,
      registration-height: stacks-block-height,
      is-active: true
    }))
  )
)

;; Dispute a submission
(define-public (dispute-submission (submission-id uint) (reason (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
    )
    (asserts! (is-some (map-get? contributors caller)) err-not-contributor)
    (asserts! (is-none (map-get? disputes submission-id)) err-already-disputed)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    
    (map-set disputes submission-id {
      disputer: caller,
      reason: reason,
      dispute-height: stacks-block-height,
      is-resolved: false,
      resolution: none
    })
    
    (map-set submissions submission-id
      (merge submission { is-disputed: true })
    )
    
    (ok true)
  )
)

;; Resolve dispute (owner only)
(define-public (resolve-dispute (submission-id uint) (is-valid bool))
  (let
    (
      (dispute (unwrap! (map-get? disputes submission-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get is-resolved dispute)) err-already-validated)
    
    (map-set disputes submission-id
      (merge dispute {
        is-resolved: true,
        resolution: (some is-valid)
      })
    )
    
    (ok true)
  )
)

;; Update contributor status
(define-public (update-contributor-status (contributor principal) (is-active bool))
  (let
    (
      (contributor-data (unwrap! (map-get? contributors contributor) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set contributors contributor
      (merge contributor-data { is-active: is-active })
    ))
  )
)

;; Update oracle status
(define-public (update-oracle-status (oracle principal) (is-active bool))
  (let
    (
      (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set oracles oracle
      (merge oracle-data { is-active: is-active })
    ))
  )
)

;; Toggle contract pause state
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-paused (not (var-get contract-paused))))
  )
)

;; Private Functions

;; Calculate and distribute rewards
(define-private (distribute-rewards (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
      (contributor (get contributor submission))
      (contributor-data (unwrap! (map-get? contributors contributor) err-not-found))
      (streak (calculate-streak contributor))
      (calculated-bonus (* streak streak-multiplier))
      (streak-bonus (if (> streak u0) (if (< calculated-bonus max-streak-bonus) calculated-bonus max-streak-bonus) u0))
      (total-reward (+ base-reward streak-bonus))
    )
    ;; Update submission with reward
    (map-set submissions submission-id
      (merge submission { reward-amount: total-reward })
    )
    
    ;; Update contributor rewards and stats
    (map-set contributors contributor
      (merge contributor-data {
        verified-submissions: (+ (get verified-submissions contributor-data) u1),
        total-rewards: (+ (get total-rewards contributor-data) total-reward),
        current-streak: streak,
        reputation-score: (+ (get reputation-score contributor-data) u10)
      })
    )
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) total-reward))
    (ok total-reward)
  )
)

;; Calculate submission streak
(define-private (calculate-streak (contributor principal))
  (let
    (
      (contributor-data (unwrap! (map-get? contributors contributor) u0))
      (current-day (/ stacks-block-height u144))
      (last-submission-day (/ (get last-submission-height contributor-data) u144))
    )
    (if (is-eq (- current-day last-submission-day) u1)
      (+ (get current-streak contributor-data) u1)
      (if (is-eq current-day last-submission-day)
        (get current-streak contributor-data)
        u1
      )
    )
  )
)

;; Read-only Functions

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (ok (map-get? submissions submission-id))
)

;; Get contributor information
(define-read-only (get-contributor (contributor principal))
  (ok (map-get? contributors contributor))
)

;; Get oracle information
(define-read-only (get-oracle (oracle principal))
  (ok (map-get? oracles oracle))
)

;; Get validation record
(define-read-only (get-validation (submission-id uint) (oracle principal))
  (ok (map-get? validations { submission-id: submission-id, oracle: oracle }))
)

;; Get dispute information
(define-read-only (get-dispute (submission-id uint))
  (ok (map-get? disputes submission-id))
)

;; Get contributor location for a submission
(define-read-only (get-submission-location (contributor principal) (submission-id uint))
  (ok (map-get? contributor-locations { contributor: contributor, submission-id: submission-id }))
)

;; Get total submissions count
(define-read-only (get-total-submissions)
  (ok (var-get submission-counter))
)

;; Get total rewards distributed
(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

;; Get contract pause status
(define-read-only (get-contract-status)
  (ok (var-get contract-paused))
)

;; Get contributor statistics
(define-read-only (get-contributor-stats (contributor principal))
  (let
    (
      (contributor-data (map-get? contributors contributor))
    )
    (ok contributor-data)
  )
)

;; Calculate air quality index from submission
(define-read-only (calculate-aqi (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
      (pm25-aqi (/ (* (get pm25 submission) u100) u35))
      (pm10-aqi (/ (* (get pm10 submission) u100) u50))
      (average-aqi (/ (+ pm25-aqi pm10-aqi) u2))
    )
    (ok average-aqi)
  )
)

;; Get daily submission count
(define-read-only (get-daily-submission-count (contributor principal) (day uint))
  (ok (map-get? daily-submissions { contributor: contributor, day: day }))
)

;; Check if address is registered contributor
(define-read-only (is-registered-contributor (address principal))
  (ok (is-some (map-get? contributors address)))
)

;; Check if address is registered oracle
(define-read-only (is-registered-oracle (address principal))
  (ok (is-some (map-get? oracles address)))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: air-quality-monitor
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

