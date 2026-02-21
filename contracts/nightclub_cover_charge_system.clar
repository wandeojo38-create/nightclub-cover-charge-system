;; title: nightclub_cover_charge_system
;; version: 1.0.0
;; summary: Smart contract for Nightclub Cover Charge System

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-AMOUNT u400)
(define-constant ERR-ALREADY-PAID u409)
(define-constant ERR-INACTIVE-EVENT u410)

(define-constant OWNER tx-sender)
(define-constant MIN-COVER-CHARGE u1000000)

(define-map events
  { event-id: uint }
  {
    event-name: (string-ascii 50),
    cover-charge: uint,
    active: bool,
    created-at: uint,
    total-revenue: uint
  }
)

(define-map guest-payments
  { event-id: uint, guest: principal }
  {
    amount-paid: uint,
    paid-at: uint,
    valid: bool
  }
)

(define-data-var event-counter uint u0)
(define-data-var contract-balance uint u0)

(define-public (create-event (event-name (string-ascii 50)) (cover-charge uint))
  (begin
    (asserts! (> cover-charge MIN-COVER-CHARGE) (err ERR-INVALID-AMOUNT))
    (let ((event-id (var-get event-counter)))
      (map-set events
        { event-id: event-id }
        {
          event-name: event-name,
          cover-charge: cover-charge,
          active: true,
          created-at: burn-block-height,
          total-revenue: u0
        }
      )
      (var-set event-counter (+ event-id u1))
      (ok event-id)
    )
  )
)

(define-public (pay-cover-charge (event-id uint) (amount uint))
  (let ((event (map-get? events { event-id: event-id })))
    (match event
      event-data
      (begin
        (asserts! (get active event-data) (err ERR-INACTIVE-EVENT))
        (asserts! (>= amount (get cover-charge event-data)) (err ERR-INVALID-AMOUNT))
        (let ((existing (map-get? guest-payments { event-id: event-id, guest: tx-sender })))
          (match existing
            existing-data (err ERR-ALREADY-PAID)
            (begin
              (map-set guest-payments
                { event-id: event-id, guest: tx-sender }
                {
                  amount-paid: amount,
                  paid-at: burn-block-height,
                  valid: true
                }
              )
              (map-set events
                { event-id: event-id }
                (merge event-data { total-revenue: (+ (get total-revenue event-data) amount) })
              )
              (var-set contract-balance (+ (var-get contract-balance) amount))
              (ok true)
            )
          )
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (deactivate-event (event-id uint))
  (let ((event (map-get? events { event-id: event-id })))
    (match event
      event-data
      (begin
        (map-set events
          { event-id: event-id }
          (merge event-data { active: false })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (withdraw-revenue (event-id uint))
  (let ((event (map-get? events { event-id: event-id })))
    (match event
      event-data
      (begin
        (let ((revenue (get total-revenue event-data)))
          (var-set contract-balance (- (var-get contract-balance) revenue))
          (map-set events
            { event-id: event-id }
            (merge event-data { total-revenue: u0 })
          )
          (ok revenue)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-event (event-id uint))
  (map-get? events { event-id: event-id })
)

(define-read-only (get-guest-payment (event-id uint) (guest principal))
  (map-get? guest-payments { event-id: event-id, guest: guest })
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)
