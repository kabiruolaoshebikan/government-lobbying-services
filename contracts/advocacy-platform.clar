;; Government Lobbying Advocacy Platform

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))

(define-map legislative-bills
    uint
    {
        bill-number: (string-ascii 50),
        title: (string-ascii 200),
        status: (string-ascii 20),
        lobbying-firm: principal,
        coalition-size: uint,
        outcome-score: uint,
        created-at: uint
    }
)

(define-map coalition-members
    {bill-id: uint, member: principal}
    {joined-at: uint, active: bool}
)

(define-map campaign-metrics
    uint
    {
        meetings-held: uint,
        testimonies-given: uint,
        amendments-proposed: uint,
        success-rating: uint
    }
)

(define-map registered-firms principal bool)
(define-data-var bill-counter uint u0)

(define-read-only (get-bill (bill-id uint))
    (ok (map-get? legislative-bills bill-id))
)

(define-read-only (get-campaign-metrics (bill-id uint))
    (ok (map-get? campaign-metrics bill-id))
)

(define-read-only (is-coalition-member (bill-id uint) (member principal))
    (match (map-get? coalition-members {bill-id: bill-id, member: member})
        membership (get active membership)
        false
    )
)

(define-public (register-lobbying-firm (firm principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set registered-firms firm true))
    )
)

(define-public (track-legislation
    (bill-number (string-ascii 50))
    (title (string-ascii 200))
    (status (string-ascii 20)))
    (let
        (
            (bill-id (+ (var-get bill-counter) u1))
        )
        (asserts! (default-to false (map-get? registered-firms tx-sender)) err-unauthorized)
        (map-set legislative-bills bill-id {
            bill-number: bill-number,
            title: title,
            status: status,
            lobbying-firm: tx-sender,
            coalition-size: u0,
            outcome-score: u0,
            created-at: stacks-block-height
        })
        (map-set campaign-metrics bill-id {
            meetings-held: u0,
            testimonies-given: u0,
            amendments-proposed: u0,
            success-rating: u0
        })
        (var-set bill-counter bill-id)
        (ok bill-id)
    )
)

(define-public (join-coalition (bill-id uint))
    (let
        (
            (bill (unwrap! (map-get? legislative-bills bill-id) err-not-found))
        )
        (asserts! (default-to false (map-get? registered-firms tx-sender)) err-unauthorized)
        (map-set coalition-members {bill-id: bill-id, member: tx-sender} {joined-at: stacks-block-height, active: true})
        (ok (map-set legislative-bills bill-id (merge bill {coalition-size: (+ (get coalition-size bill) u1)})))
    )
)

(define-public (update-campaign-activity
    (bill-id uint)
    (meetings uint)
    (testimonies uint)
    (amendments uint))
    (let
        (
            (bill (unwrap! (map-get? legislative-bills bill-id) err-not-found))
            (metrics (unwrap! (map-get? campaign-metrics bill-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get lobbying-firm bill)) err-unauthorized)
        (ok (map-set campaign-metrics bill-id {
            meetings-held: (+ (get meetings-held metrics) meetings),
            testimonies-given: (+ (get testimonies-given metrics) testimonies),
            amendments-proposed: (+ (get amendments-proposed metrics) amendments),
            success-rating: (get success-rating metrics)
        }))
    )
)

(define-public (record-outcome (bill-id uint) (score uint))
    (let
        (
            (bill (unwrap! (map-get? legislative-bills bill-id) err-not-found))
            (metrics (unwrap! (map-get? campaign-metrics bill-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get lobbying-firm bill)) err-unauthorized)
        (asserts! (<= score u100) (err u104))
        (map-set legislative-bills bill-id (merge bill {outcome-score: score}))
        (ok (map-set campaign-metrics bill-id (merge metrics {success-rating: score})))
    )
)

