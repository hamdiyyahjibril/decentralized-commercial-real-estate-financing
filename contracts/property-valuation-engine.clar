;; Property Valuation Engine Contract
;; Manages property valuations and market analysis for CRE financing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-PROPERTY-NOT-FOUND (err u201))
(define-constant ERR-VALUATION-EXISTS (err u202))
(define-constant ERR-INVALID-DATA (err u203))
(define-constant ERR-APPRAISER-NOT-FOUND (err u204))

;; Valuation status
(define-constant STATUS-REQUESTED u1)
(define-constant STATUS-IN-PROGRESS u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-APPROVED u4)

;; Property conditions
(define-constant CONDITION-EXCELLENT u1)
(define-constant CONDITION-GOOD u2)
(define-constant CONDITION-AVERAGE u3)
(define-constant CONDITION-POOR u4)

;; Data Maps
(define-map property-records
    { property-id: (string-ascii 50) }
    {
        address: (string-ascii 200),
        property-type: uint,
        square-footage: uint,
        year-built: uint,
        condition: uint,
        owner: principal,
        market-value: uint,
        last-valuation: uint,
        registration-date: uint
    }
)

(define-map valuation-requests
    { valuation-id: (string-ascii 50) }
    {
        property-id: (string-ascii 50),
        requestor: principal,
        appraiser: (optional principal),
        purpose: (string-ascii 100),
        status: uint,
        request-date: uint,
        completion-date: uint,
        estimated-value: uint,
        confidence-score: uint
    }
)

(define-map market-comparables
    { comp-id: (string-ascii 50) }
    {
        property-id: (string-ascii 50),
        address: (string-ascii 200),
        square-footage: uint,
        sale-price: uint,
        sale-date: uint,
        price-per-sqft: uint,
        distance-miles: uint,
        adjustment-factor: uint
    }
)

(define-map appraisers
    { appraiser: principal }
    {
        name: (string-ascii 100),
        license-number: (string-ascii 50),
        specialization: (string-ascii 100),
        experience-years: uint,
        completed-appraisals: uint,
        average-rating: uint,
        active: bool,
        registration-date: uint
    }
)

(define-map market-analysis
    { analysis-id: (string-ascii 50) }
    {
        property-type: uint,
        market-area: (string-ascii 100),
        median-price-psf: uint,
        market-trend: uint,
        absorption-rate: uint,
        cap-rate: uint,
        analysis-date: uint,
        analyst: principal
    }
)

;; Data Variables
(define-data-var total-properties uint u0)
(define-data-var total-valuations uint u0)
(define-data-var next-valuation-id uint u1)

;; Read-only functions
(define-read-only (get-property (property-id (string-ascii 50)))
    (map-get? property-records { property-id: property-id })
)

(define-read-only (get-valuation (valuation-id (string-ascii 50)))
    (map-get? valuation-requests { valuation-id: valuation-id })
)

(define-read-only (get-comparable (comp-id (string-ascii 50)))
    (map-get? market-comparables { comp-id: comp-id })
)

(define-read-only (get-appraiser (appraiser principal))
    (map-get? appraisers { appraiser: appraiser })
)

(define-read-only (get-market-analysis (analysis-id (string-ascii 50)))
    (map-get? market-analysis { analysis-id: analysis-id })
)

(define-read-only (get-valuation-stats)
    {
        total-properties: (var-get total-properties),
        total-valuations: (var-get total-valuations),
        completion-rate: (if (> (var-get total-valuations) u0) 
                          (/ (* u100 (var-get total-valuations)) (var-get total-valuations))
                          u0)
    }
)

;; Public functions
(define-public (register-property
    (property-id (string-ascii 50))
    (address (string-ascii 200))
    (property-type uint)
    (square-footage uint)
    (year-built uint)
    (condition uint)
)
    (let
        (
            (existing-property (map-get? property-records { property-id: property-id }))
        )
        (asserts! (is-none existing-property) ERR-VALUATION-EXISTS)
        (asserts! (> square-footage u0) ERR-INVALID-DATA)
        (asserts! (> year-built u1900) ERR-INVALID-DATA)
        
        (map-set property-records
            { property-id: property-id }
            {
                address: address,
                property-type: property-type,
                square-footage: square-footage,
                year-built: year-built,
                condition: condition,
                owner: tx-sender,
                market-value: u0,
                last-valuation: u0,
                registration-date: block-height
            }
        )
        
        (var-set total-properties (+ (var-get total-properties) u1))
        (ok property-id)
    )
)

(define-public (register-appraiser
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (specialization (string-ascii 100))
    (experience-years uint)
)
    (begin
        (map-set appraisers
            { appraiser: tx-sender }
            {
                name: name,
                license-number: license-number,
                specialization: specialization,
                experience-years: experience-years,
                completed-appraisals: u0,
                average-rating: u0,
                active: true,
                registration-date: block-height
            }
        )
        (ok tx-sender)
    )
)

(define-public (request-valuation
    (valuation-id (string-ascii 50))
    (property-id (string-ascii 50))
    (purpose (string-ascii 100))
)
    (let
        (
            (property-data (unwrap! (map-get? property-records { property-id: property-id }) ERR-PROPERTY-NOT-FOUND))
            (existing-valuation (map-get? valuation-requests { valuation-id: valuation-id }))
        )
        (asserts! (is-none existing-valuation) ERR-VALUATION-EXISTS)
        
        (map-set valuation-requests
            { valuation-id: valuation-id }
            {
                property-id: property-id,
                requestor: tx-sender,
                appraiser: none,
                purpose: purpose,
                status: STATUS-REQUESTED,
                request-date: block-height,
                completion-date: u0,
                estimated-value: u0,
                confidence-score: u0
            }
        )
        
        (var-set total-valuations (+ (var-get total-valuations) u1))
        (var-set next-valuation-id (+ (var-get next-valuation-id) u1))
        (ok valuation-id)
    )
)

(define-public (assign-appraiser
    (valuation-id (string-ascii 50))
    (appraiser principal)
)
    (let
        (
            (valuation-data (unwrap! (map-get? valuation-requests { valuation-id: valuation-id }) ERR-PROPERTY-NOT-FOUND))
            (appraiser-data (unwrap! (map-get? appraisers { appraiser: appraiser }) ERR-APPRAISER-NOT-FOUND))
        )
        (asserts! (is-eq (get status valuation-data) STATUS-REQUESTED) ERR-INVALID-DATA)
        (asserts! (get active appraiser-data) ERR-INVALID-DATA)
        
        (map-set valuation-requests
            { valuation-id: valuation-id }
            (merge valuation-data {
                appraiser: (some appraiser),
                status: STATUS-IN-PROGRESS
            })
        )
        
        (ok appraiser)
    )
)

(define-public (complete-valuation
    (valuation-id (string-ascii 50))
    (estimated-value uint)
    (confidence-score uint)
)
    (let
        (
            (valuation-data (unwrap! (map-get? valuation-requests { valuation-id: valuation-id }) ERR-PROPERTY-NOT-FOUND))
            (property-data (unwrap! (map-get? property-records { property-id: (get property-id valuation-data) }) ERR-PROPERTY-NOT-FOUND))
        )
        (asserts! (is-eq (get status valuation-data) STATUS-IN-PROGRESS) ERR-INVALID-DATA)
        (asserts! (is-some (get appraiser valuation-data)) ERR-APPRAISER-NOT-FOUND)
        (asserts! (> estimated-value u0) ERR-INVALID-DATA)
        (asserts! (<= confidence-score u100) ERR-INVALID-DATA)
        
        ;; Update valuation
        (map-set valuation-requests
            { valuation-id: valuation-id }
            (merge valuation-data {
                status: STATUS-COMPLETED,
                completion-date: block-height,
                estimated-value: estimated-value,
                confidence-score: confidence-score
            })
        )
        
        ;; Update property record
        (map-set property-records
            { property-id: (get property-id valuation-data) }
            (merge property-data {
                market-value: estimated-value,
                last-valuation: block-height
            })
        )
        
        (ok estimated-value)
    )
)

(define-public (add-comparable
    (comp-id (string-ascii 50))
    (property-id (string-ascii 50))
    (address (string-ascii 200))
    (square-footage uint)
    (sale-price uint)
    (sale-date uint)
    (distance-miles uint)
)
    (let
        (
            (price-per-sqft (/ sale-price square-footage))
            (adjustment-factor (calculate-adjustment-factor distance-miles))
        )
        (map-set market-comparables
            { comp-id: comp-id }
            {
                property-id: property-id,
                address: address,
                square-footage: square-footage,
                sale-price: sale-price,
                sale-date: sale-date,
                price-per-sqft: price-per-sqft,
                distance-miles: distance-miles,
                adjustment-factor: adjustment-factor
            }
        )
        
        (ok comp-id)
    )
)

(define-public (create-market-analysis
    (analysis-id (string-ascii 50))
    (property-type uint)
    (market-area (string-ascii 100))
    (median-price-psf uint)
    (market-trend uint)
    (absorption-rate uint)
    (cap-rate uint)
)
    (begin
        (map-set market-analysis
            { analysis-id: analysis-id }
            {
                property-type: property-type,
                market-area: market-area,
                median-price-psf: median-price-psf,
                market-trend: market-trend,
                absorption-rate: absorption-rate,
                cap-rate: cap-rate,
                analysis-date: block-height,
                analyst: tx-sender
            }
        )
        (ok analysis-id)
    )
)

;; Private functions
(define-private (calculate-adjustment-factor (distance uint))
    (if (<= distance u1)
        u100  ;; No adjustment for properties within 1 mile
        (if (<= distance u3)
            u95   ;; 5% adjustment for 1-3 miles
            u90   ;; 10% adjustment for >3 miles
        )
    )
)


;; title: property-valuation-engine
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

