;; Security Maintenance Monitor Contract
;; Monitors camera functionality, lighting, and coordinates security upgrades for user safety

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_ATM_ID (err u201))
(define-constant ERR_INVALID_INCIDENT_TYPE (err u202))
(define-constant ERR_INVALID_SEVERITY (err u203))
(define-constant ERR_INCIDENT_NOT_FOUND (err u204))
(define-constant ERR_INVALID_STATUS (err u205))
(define-constant ERR_INVALID_PRIORITY (err u206))

;; Security Status Enums
(define-constant SECURITY_STATUS_OPERATIONAL u1)
(define-constant SECURITY_STATUS_DEGRADED u2)
(define-constant SECURITY_STATUS_CRITICAL u3)
(define-constant SECURITY_STATUS_OFFLINE u4)

;; Incident Types
(define-constant INCIDENT_CAMERA_MALFUNCTION u1)
(define-constant INCIDENT_LIGHTING_FAILURE u2)
(define-constant INCIDENT_EMERGENCY_BUTTON_FAULT u3)
(define-constant INCIDENT_VANDALISM u4)
(define-constant INCIDENT_SUSPICIOUS_ACTIVITY u5)
(define-constant INCIDENT_THEFT_ATTEMPT u6)
(define-constant INCIDENT_TECHNICAL_FAILURE u7)

;; Severity Levels
(define-constant SEVERITY_LOW u1)
(define-constant SEVERITY_MEDIUM u2)
(define-constant SEVERITY_HIGH u3)
(define-constant SEVERITY_CRITICAL u4)

;; Maintenance Priority
(define-constant PRIORITY_ROUTINE u1)
(define-constant PRIORITY_URGENT u2)
(define-constant PRIORITY_EMERGENCY u3)

;; Response Status
(define-constant RESPONSE_PENDING u1)
(define-constant RESPONSE_IN_PROGRESS u2)
(define-constant RESPONSE_RESOLVED u3)
(define-constant RESPONSE_ESCALATED u4)

;; Data Variables
(define-data-var next-incident-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var total-incidents uint u0)
(define-data-var active-alerts uint u0)

;; Security System Status Map
(define-map security-systems
    { atm-id: uint }
    {
        camera-status: uint,
        camera-last-check: uint,
        lighting-status: uint,
        lighting-last-check: uint,
        emergency-button-status: uint,
        emergency-button-last-check: uint,
        overall-security-status: uint,
        last-security-audit: uint,
        security-officer: principal,
        maintenance-technician: principal,
        alert-level: uint
    }
)

;; Security Incidents Map
(define-map security-incidents
    { incident-id: uint }
    {
        atm-id: uint,
        incident-type: uint,
        severity: uint,
        description: (string-ascii 500),
        reported-by: principal,
        report-time: uint,
        response-status: uint,
        assigned-to: (optional principal),
        resolution-time: (optional uint),
        resolution-notes: (optional (string-ascii 300)),
        evidence-hash: (optional (buff 32))
    }
)

;; Maintenance Schedules Map
(define-map maintenance-schedules
    { maintenance-id: uint }
    {
        atm-id: uint,
        scheduled-date: uint,
        maintenance-type: (string-ascii 100),
        priority: uint,
        assigned-technician: principal,
        completion-status: uint,
        estimated-duration: uint,
        actual-duration: (optional uint),
        notes: (optional (string-ascii 300))
    }
)

;; ATM Security History
(define-map security-history
    { atm-id: uint }
    {
        total-incidents: uint,
        last-incident-date: uint,
        total-maintenance-events: uint,
        last-maintenance-date: uint,
        security-score: uint,
        risk-level: uint
    }
)

;; Alert Subscriptions
(define-map alert-subscriptions
    { subscriber: principal }
    {
        atm-ids: (list 50 uint),
        alert-types: (list 10 uint),
        notification-method: uint
    }
)

;; Public Functions

;; Initialize security system for ATM
(define-public (initialize-security-system
    (atm-id uint)
    (security-officer principal)
    (maintenance-technician principal)
)
    (begin
        ;; Only contract owner can initialize systems
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        ;; Initialize security system status
        (map-set security-systems
            { atm-id: atm-id }
            {
                camera-status: SECURITY_STATUS_OPERATIONAL,
                camera-last-check: stacks-block-height,
                lighting-status: SECURITY_STATUS_OPERATIONAL,
                lighting-last-check: stacks-block-height,
                emergency-button-status: SECURITY_STATUS_OPERATIONAL,
                emergency-button-last-check: stacks-block-height,
                overall-security-status: SECURITY_STATUS_OPERATIONAL,
                last-security-audit: stacks-block-height,
                security-officer: security-officer,
                maintenance-technician: maintenance-technician,
                alert-level: SEVERITY_LOW
            }
        )
        
        ;; Initialize security history
        (map-set security-history
            { atm-id: atm-id }
            {
                total-incidents: u0,
                last-incident-date: u0,
                total-maintenance-events: u0,
                last-maintenance-date: u0,
                security-score: u100,
                risk-level: SEVERITY_LOW
            }
        )
        
        (ok atm-id)
    )
)

;; Report security incident
(define-public (report-incident
    (atm-id uint)
    (incident-type uint)
    (severity uint)
    (description (string-ascii 500))
    (evidence-hash (optional (buff 32)))
)
    (let 
        (
            (incident-id (var-get next-incident-id))
            (system-data (map-get? security-systems { atm-id: atm-id }))
            (history-data (default-to 
                { total-incidents: u0, last-incident-date: u0, total-maintenance-events: u0, 
                  last-maintenance-date: u0, security-score: u100, risk-level: SEVERITY_LOW }
                (map-get? security-history { atm-id: atm-id })
            ))
        )
        ;; Validate incident type and severity
        (asserts! (and (>= incident-type INCIDENT_CAMERA_MALFUNCTION) (<= incident-type INCIDENT_TECHNICAL_FAILURE)) ERR_INVALID_INCIDENT_TYPE)
        (asserts! (and (>= severity SEVERITY_LOW) (<= severity SEVERITY_CRITICAL)) ERR_INVALID_SEVERITY)
        
        ;; Create incident record
        (map-set security-incidents
            { incident-id: incident-id }
            {
                atm-id: atm-id,
                incident-type: incident-type,
                severity: severity,
                description: description,
                reported-by: tx-sender,
                report-time: stacks-block-height,
                response-status: RESPONSE_PENDING,
                assigned-to: none,
                resolution-time: none,
                resolution-notes: none,
                evidence-hash: evidence-hash
            }
        )
        
        ;; Update security history
        (map-set security-history
            { atm-id: atm-id }
            (merge history-data {
                total-incidents: (+ (get total-incidents history-data) u1),
                last-incident-date: stacks-block-height
            })
        )
        
        ;; Update security system status if high severity
        (if (>= severity SEVERITY_HIGH)
            (match system-data
                existing-system 
                    (map-set security-systems
                        { atm-id: atm-id }
                        (merge existing-system {
                            overall-security-status: SECURITY_STATUS_CRITICAL,
                            alert-level: severity
                        })
                    )
                true
            )
            true
        )
        
        ;; Update counters
        (var-set next-incident-id (+ incident-id u1))
        (var-set total-incidents (+ (var-get total-incidents) u1))
        (if (>= severity SEVERITY_MEDIUM)
            (var-set active-alerts (+ (var-get active-alerts) u1))
            true
        )
        
        (ok incident-id)
    )
)

;; Update system component status
(define-public (update-component-status
    (atm-id uint)
    (component (string-ascii 20))
    (status uint)
)
    (let 
        (
            (system-data (unwrap! (map-get? security-systems { atm-id: atm-id }) ERR_INVALID_ATM_ID))
            (is-authorized (or 
                (is-eq tx-sender (get security-officer system-data))
                (is-eq tx-sender (get maintenance-technician system-data))
                (is-eq tx-sender CONTRACT_OWNER)
            ))
        )
        ;; Authorization check
        (asserts! is-authorized ERR_UNAUTHORIZED)
        ;; Validate status
        (asserts! (and (>= status SECURITY_STATUS_OPERATIONAL) (<= status SECURITY_STATUS_OFFLINE)) ERR_INVALID_STATUS)
        
        ;; Update appropriate component
        (if (is-eq component "camera")
            (map-set security-systems
                { atm-id: atm-id }
                (merge system-data {
                    camera-status: status,
                    camera-last-check: stacks-block-height
                })
            )
            (if (is-eq component "lighting")
                (map-set security-systems
                    { atm-id: atm-id }
                    (merge system-data {
                        lighting-status: status,
                        lighting-last-check: stacks-block-height
                    })
                )
                (if (is-eq component "emergency")
                    (map-set security-systems
                        { atm-id: atm-id }
                        (merge system-data {
                            emergency-button-status: status,
                            emergency-button-last-check: stacks-block-height
                        })
                    )
                    false
                )
            )
        )
        
        (ok status)
    )
)

;; Schedule maintenance
(define-public (schedule-maintenance
    (atm-id uint)
    (scheduled-date uint)
    (maintenance-type (string-ascii 100))
    (priority uint)
    (estimated-duration uint)
)
    (let 
        (
            (maintenance-id (var-get next-maintenance-id))
            (system-data (map-get? security-systems { atm-id: atm-id }))
        )
        ;; Validate priority
        (asserts! (and (>= priority PRIORITY_ROUTINE) (<= priority PRIORITY_EMERGENCY)) ERR_INVALID_PRIORITY)
        
        ;; Get assigned technician from system data
        (let 
            (
                (assigned-tech (match system-data
                    existing (get maintenance-technician existing)
                    tx-sender
                ))
            )
            
            ;; Create maintenance schedule
            (map-set maintenance-schedules
                { maintenance-id: maintenance-id }
                {
                    atm-id: atm-id,
                    scheduled-date: scheduled-date,
                    maintenance-type: maintenance-type,
                    priority: priority,
                    assigned-technician: assigned-tech,
                    completion-status: RESPONSE_PENDING,
                    estimated-duration: estimated-duration,
                    actual-duration: none,
                    notes: none
                }
            )
            
            ;; Update maintenance counter
            (var-set next-maintenance-id (+ maintenance-id u1))
            
            (ok maintenance-id)
        )
    )
)

;; Read-only Functions

;; Get security system status
(define-read-only (get-security-status (atm-id uint))
    (map-get? security-systems { atm-id: atm-id })
)

;; Get incident details
(define-read-only (get-incident-details (incident-id uint))
    (map-get? security-incidents { incident-id: incident-id })
)

;; Get security history for ATM
(define-read-only (get-security-history (atm-id uint))
    (map-get? security-history { atm-id: atm-id })
)

;; Get maintenance schedule
(define-read-only (get-maintenance-schedule (maintenance-id uint))
    (map-get? maintenance-schedules { maintenance-id: maintenance-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
    {
        total-incidents: (var-get total-incidents),
        active-alerts: (var-get active-alerts),
        next-incident-id: (var-get next-incident-id),
        next-maintenance-id: (var-get next-maintenance-id)
    }
)

;; Calculate security score for ATM
(define-read-only (calculate-security-score (atm-id uint))
    (match (map-get? security-history { atm-id: atm-id })
        history-data 
            (let 
                (
                    (base-score u100)
                    (incident-penalty (* (get total-incidents history-data) u5))
                    (final-score (if (> incident-penalty base-score) u0 (- base-score incident-penalty)))
                )
                final-score
            )
        u100
    )
)

;; Check if ATM needs immediate attention
(define-read-only (needs-immediate-attention (atm-id uint))
    (match (map-get? security-systems { atm-id: atm-id })
        system-data 
            (or 
                (is-eq (get overall-security-status system-data) SECURITY_STATUS_CRITICAL)
                (>= (get alert-level system-data) SEVERITY_HIGH)
                (is-eq (get camera-status system-data) SECURITY_STATUS_OFFLINE)
                (is-eq (get lighting-status system-data) SECURITY_STATUS_OFFLINE)
            )
        false
    )
)

;; Get high priority incidents count
(define-read-only (get-critical-incidents-count)
    ;; In a full implementation, this would iterate through all incidents
    ;; For this demo, we return active alerts count
    (var-get active-alerts)
)
