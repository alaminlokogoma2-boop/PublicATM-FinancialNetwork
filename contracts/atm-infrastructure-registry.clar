;; ATM Infrastructure Registry Contract
;; Manages comprehensive ATM mapping with security features, accessibility compliance, and service availability

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ATM_NOT_FOUND (err u101))
(define-constant ERR_INVALID_STATUS (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_COORDINATES (err u104))
(define-constant ERR_INVALID_COMPLIANCE_LEVEL (err u105))

;; ATM Status Enums
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_INACTIVE u2)
(define-constant STATUS_MAINTENANCE u3)
(define-constant STATUS_OUT_OF_SERVICE u4)

;; Security Feature Levels
(define-constant SECURITY_BASIC u1)
(define-constant SECURITY_ENHANCED u2)
(define-constant SECURITY_PREMIUM u3)

;; Accessibility Compliance Levels
(define-constant ADA_NON_COMPLIANT u0)
(define-constant ADA_BASIC_COMPLIANT u1)
(define-constant ADA_FULLY_COMPLIANT u2)

;; Data Variables
(define-data-var next-atm-id uint u1)
(define-data-var total-atms uint u0)
(define-data-var active-atms uint u0)

;; Data Maps
(define-map atm-registry
    { atm-id: uint }
    {
        location-name: (string-ascii 100),
        latitude: int,
        longitude: int,
        address: (string-ascii 200),
        bank-name: (string-ascii 50),
        installation-date: uint,
        status: uint,
        last-updated: uint,
        operator: principal,
        security-level: uint,
        accessibility-compliance: uint,
        service-hours: (string-ascii 50),
        cash-availability: bool,
        deposit-capability: bool,
        wheelchair-accessible: bool,
        audio-assistance: bool,
        braille-support: bool,
        lighting-functional: bool,
        camera-operational: bool,
        emergency-button: bool,
        maintenance-count: uint,
        uptime-percentage: uint
    }
)

(define-map atm-owners
    { atm-id: uint }
    { owner: principal }
)

(define-map location-index
    { latitude: int, longitude: int }
    { atm-id: uint }
)

(define-map atm-metrics
    { atm-id: uint }
    {
        total-transactions: uint,
        last-transaction: uint,
        average-daily-usage: uint,
        downtime-hours: uint,
        security-incidents: uint,
        accessibility-violations: uint
    }
)

(define-map operator-atms
    { operator: principal }
    { atm-count: uint }
)

;; Public Functions

;; Register new ATM with comprehensive details
(define-public (register-atm
    (location-name (string-ascii 100))
    (latitude int)
    (longitude int)
    (address (string-ascii 200))
    (bank-name (string-ascii 50))
    (security-level uint)
    (accessibility-compliance uint)
    (service-hours (string-ascii 50))
    (features-config { 
        cash-availability: bool,
        deposit-capability: bool,
        wheelchair-accessible: bool,
        audio-assistance: bool,
        braille-support: bool,
        lighting-functional: bool,
        camera-operational: bool,
        emergency-button: bool
    })
)
    (let 
        (
            (atm-id (var-get next-atm-id))
            (current-block-height stacks-block-height)
        )
        ;; Validate coordinates
        (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) ERR_INVALID_COORDINATES)
        (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) ERR_INVALID_COORDINATES)
        ;; Validate security level
        (asserts! (and (>= security-level SECURITY_BASIC) (<= security-level SECURITY_PREMIUM)) ERR_INVALID_STATUS)
        ;; Validate accessibility compliance
        (asserts! (and (>= accessibility-compliance ADA_NON_COMPLIANT) (<= accessibility-compliance ADA_FULLY_COMPLIANT)) ERR_INVALID_COMPLIANCE_LEVEL)
        ;; Check if location already exists
        (asserts! (is-none (map-get? location-index { latitude: latitude, longitude: longitude })) ERR_ALREADY_EXISTS)
        
        ;; Register ATM
        (map-set atm-registry
            { atm-id: atm-id }
            {
                location-name: location-name,
                latitude: latitude,
                longitude: longitude,
                address: address,
                bank-name: bank-name,
                installation-date: current-block-height,
                status: STATUS_ACTIVE,
                last-updated: current-block-height,
                operator: tx-sender,
                security-level: security-level,
                accessibility-compliance: accessibility-compliance,
                service-hours: service-hours,
                cash-availability: (get cash-availability features-config),
                deposit-capability: (get deposit-capability features-config),
                wheelchair-accessible: (get wheelchair-accessible features-config),
                audio-assistance: (get audio-assistance features-config),
                braille-support: (get braille-support features-config),
                lighting-functional: (get lighting-functional features-config),
                camera-operational: (get camera-operational features-config),
                emergency-button: (get emergency-button features-config),
                maintenance-count: u0,
                uptime-percentage: u100
            }
        )
        
        ;; Set owner mapping
        (map-set atm-owners { atm-id: atm-id } { owner: tx-sender })
        
        ;; Set location index
        (map-set location-index { latitude: latitude, longitude: longitude } { atm-id: atm-id })
        
        ;; Initialize metrics
        (map-set atm-metrics
            { atm-id: atm-id }
            {
                total-transactions: u0,
                last-transaction: u0,
                average-daily-usage: u0,
                downtime-hours: u0,
                security-incidents: u0,
                accessibility-violations: u0
            }
        )
        
        ;; Update operator count
        (match (map-get? operator-atms { operator: tx-sender })
            existing-data (map-set operator-atms { operator: tx-sender } { atm-count: (+ (get atm-count existing-data) u1) })
            (map-set operator-atms { operator: tx-sender } { atm-count: u1 })
        )
        
        ;; Update global counters
        (var-set next-atm-id (+ atm-id u1))
        (var-set total-atms (+ (var-get total-atms) u1))
        (var-set active-atms (+ (var-get active-atms) u1))
        
        (ok atm-id)
    )
)

;; Update ATM status
(define-public (update-atm-status (atm-id uint) (new-status uint))
    (let 
        (
            (atm-data (unwrap! (map-get? atm-registry { atm-id: atm-id }) ERR_ATM_NOT_FOUND))
            (owner-data (unwrap! (map-get? atm-owners { atm-id: atm-id }) ERR_ATM_NOT_FOUND))
            (current-status (get status atm-data))
        )
        ;; Authorization check
        (asserts! (or (is-eq tx-sender (get owner owner-data)) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        ;; Validate status
        (asserts! (and (>= new-status STATUS_ACTIVE) (<= new-status STATUS_OUT_OF_SERVICE)) ERR_INVALID_STATUS)
        
        ;; Update status
        (map-set atm-registry
            { atm-id: atm-id }
            (merge atm-data {
                status: new-status,
                last-updated: stacks-block-height
            })
        )
        
        ;; Update active count if status changed
        (if (and (is-eq current-status STATUS_ACTIVE) (not (is-eq new-status STATUS_ACTIVE)))
            (var-set active-atms (- (var-get active-atms) u1))
            (if (and (not (is-eq current-status STATUS_ACTIVE)) (is-eq new-status STATUS_ACTIVE))
                (var-set active-atms (+ (var-get active-atms) u1))
                true
            )
        )
        
        (ok new-status)
    )
)

;; Update maintenance count and uptime
(define-public (record-maintenance (atm-id uint) (downtime-hours uint))
    (let 
        (
            (atm-data (unwrap! (map-get? atm-registry { atm-id: atm-id }) ERR_ATM_NOT_FOUND))
            (owner-data (unwrap! (map-get? atm-owners { atm-id: atm-id }) ERR_ATM_NOT_FOUND))
            (metrics-data (unwrap! (map-get? atm-metrics { atm-id: atm-id }) ERR_ATM_NOT_FOUND))
            (new-maintenance-count (+ (get maintenance-count atm-data) u1))
            (total-downtime (+ (get downtime-hours metrics-data) downtime-hours))
            (total-hours-since-install (- stacks-block-height (get installation-date atm-data)))
            (new-uptime-percentage (if (> total-hours-since-install u0)
                (/ (* (- total-hours-since-install total-downtime) u100) total-hours-since-install)
                u100
            ))
        )
        ;; Authorization check
        (asserts! (or (is-eq tx-sender (get owner owner-data)) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        
        ;; Update ATM registry
        (map-set atm-registry
            { atm-id: atm-id }
            (merge atm-data {
                maintenance-count: new-maintenance-count,
                uptime-percentage: new-uptime-percentage,
                last-updated: stacks-block-height
            })
        )
        
        ;; Update metrics
        (map-set atm-metrics
            { atm-id: atm-id }
            (merge metrics-data {
                downtime-hours: total-downtime
            })
        )
        
        (ok new-maintenance-count)
    )
)

;; Read-only Functions

;; Get ATM details by ID
(define-read-only (get-atm-details (atm-id uint))
    (map-get? atm-registry { atm-id: atm-id })
)

;; Get ATM by location
(define-read-only (get-atm-by-location (latitude int) (longitude int))
    (match (map-get? location-index { latitude: latitude, longitude: longitude })
        location-data (map-get? atm-registry { atm-id: (get atm-id location-data) })
        none
    )
)

;; Get ATM metrics
(define-read-only (get-atm-metrics (atm-id uint))
    (map-get? atm-metrics { atm-id: atm-id })
)

;; Get operator ATM count
(define-read-only (get-operator-count (operator principal))
    (default-to { atm-count: u0 } (map-get? operator-atms { operator: operator }))
)

;; Get global statistics
(define-read-only (get-network-stats)
    {
        total-atms: (var-get total-atms),
        active-atms: (var-get active-atms),
        inactive-atms: (- (var-get total-atms) (var-get active-atms)),
        next-atm-id: (var-get next-atm-id)
    }
)

;; Check ATM accessibility compliance
(define-read-only (is-ada-compliant (atm-id uint))
    (match (map-get? atm-registry { atm-id: atm-id })
        atm-data (>= (get accessibility-compliance atm-data) ADA_BASIC_COMPLIANT)
        false
    )
)

;; Get ATMs within radius (simplified version for demonstration)
(define-read-only (count-nearby-atms (center-lat int) (center-lon int) (radius-deg int))
    (let 
        (
            (min-lat (- center-lat radius-deg))
            (max-lat (+ center-lat radius-deg))
            (min-lon (- center-lon radius-deg))
            (max-lon (+ center-lon radius-deg))
        )
        ;; This is a simplified implementation - in a full system, you'd iterate through ATMs
        ;; For demo purposes, we return network stats
        (get active-atms (get-network-stats))
    )
)
