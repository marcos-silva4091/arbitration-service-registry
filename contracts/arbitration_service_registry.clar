;; title: arbitration_service_registry
;; version: 1.0.0
;; summary: Smart contract for Arbitration Service Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)

(define-data-var total-arbitrators uint u0)
(define-data-var contract-owner principal tx-sender)

(define-map arbitrators
  { arbitrator-id: uint }
  {
    address: principal,
    name: (string-ascii 100),
    specialization: (string-ascii 50),
    rating: uint,
    cases-resolved: uint,
    active: bool,
    registered-at: uint
  }
)

(define-map dispute-cases
  { case-id: uint }
  {
    plaintiff: principal,
    defendant: principal,
    arbitrator-id: uint,
    description: (string-ascii 255),
    status: (string-ascii 50),
    created-at: uint,
    resolved-at: uint
  }
)

(define-map arbitrator-lookup
  { address: principal }
  { arbitrator-id: uint }
)

(define-map case-counter
  { user: principal }
  { count: uint }
)

(define-read-only (get-arbitrator (arbitrator-id uint))
  (map-get? arbitrators { arbitrator-id: arbitrator-id })
)

(define-read-only (get-arbitrator-id-by-address (address principal))
  (map-get? arbitrator-lookup { address: address })
)

(define-read-only (get-dispute-case (case-id uint))
  (map-get? dispute-cases { case-id: case-id })
)

(define-public (register-arbitrator (name (string-ascii 100)) (specialization (string-ascii 50)))
  (let
    (
      (arbitrator-id (+ (var-get total-arbitrators) u1))
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? arbitrator-lookup { address: caller })) (err ERR-ALREADY-EXISTS))
    (map-set arbitrators
      { arbitrator-id: arbitrator-id }
      {
        address: caller,
        name: name,
        specialization: specialization,
        rating: u0,
        cases-resolved: u0,
        active: true,
        registered-at: burn-block-height
      }
    )
    (map-set arbitrator-lookup
      { address: caller }
      { arbitrator-id: arbitrator-id }
    )
    (var-set total-arbitrators arbitrator-id)
    (ok arbitrator-id)
  )
)

(define-public (file-dispute (defendant principal) (arbitrator-id uint) (description (string-ascii 255)))
  (let
    (
      (caller tx-sender)
      (case-id (+ arbitrator-id u1000))
      (arbitrator (map-get? arbitrators { arbitrator-id: arbitrator-id }))
    )
    (asserts! (is-some arbitrator) (err ERR-NOT-FOUND))
    (let
      (
        (arbitrator-data (unwrap! arbitrator (err ERR-NOT-FOUND)))
      )
      (asserts! (get active arbitrator-data) (err ERR-UNAUTHORIZED))
      (map-set dispute-cases
        { case-id: case-id }
        {
          plaintiff: caller,
          defendant: defendant,
          arbitrator-id: arbitrator-id,
          description: description,
          status: "pending",
          created-at: burn-block-height,
          resolved-at: u0
        }
      )
      (ok case-id)
    )
  )
)

(define-public (resolve-dispute (case-id uint) (resolution (string-ascii 50)))
  (let
    (
      (case (map-get? dispute-cases { case-id: case-id }))
    )
    (asserts! (is-some case) (err ERR-NOT-FOUND))
    (let
      (
        (case-data (unwrap! case (err ERR-NOT-FOUND)))
        (arbitrator (map-get? arbitrators { arbitrator-id: (get arbitrator-id case-data) }))
      )
      (asserts! (is-some arbitrator) (err ERR-NOT-FOUND))
      (let
        (
          (arbitrator-data (unwrap! arbitrator (err ERR-NOT-FOUND)))
        )
        (asserts! (is-eq tx-sender (get address arbitrator-data)) (err ERR-UNAUTHORIZED))
        (map-set dispute-cases
          { case-id: case-id }
          (merge case-data { status: resolution, resolved-at: burn-block-height })
        )
        (ok true)
      )
    )
  )
)

(define-public (update-arbitrator-rating (arbitrator-id uint) (new-rating uint))
  (let
    (
      (arbitrator (map-get? arbitrators { arbitrator-id: arbitrator-id }))
    )
    (asserts! (is-some arbitrator) (err ERR-NOT-FOUND))
    (asserts! (<= new-rating u5) (err ERR-INVALID-INPUT))
    (map-set arbitrators
      { arbitrator-id: arbitrator-id }
      (merge (unwrap! arbitrator (err ERR-NOT-FOUND)) { rating: new-rating })
    )
    (ok true)
  )
)

(define-public (deactivate-arbitrator (arbitrator-id uint))
  (let
    (
      (arbitrator (map-get? arbitrators { arbitrator-id: arbitrator-id }))
    )
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-some arbitrator) (err ERR-NOT-FOUND))
    (map-set arbitrators
      { arbitrator-id: arbitrator-id }
      (merge (unwrap! arbitrator (err ERR-NOT-FOUND)) { active: false })
    )
    (ok true)
  )
)
