(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ESCROW_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_ESCROW_ALREADY_EXISTS (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_MILESTONE_NOT_FOUND (err u105))
(define-constant ERR_MILESTONE_ALREADY_APPROVED (err u106))
(define-constant ERR_ESCROW_COMPLETED (err u107))
(define-constant ERR_NOT_CLIENT (err u108))
(define-constant ERR_NOT_FREELANCER (err u109))
(define-constant ERR_INVALID_STATUS (err u110))

(define-data-var next-escrow-id uint u1)

(define-map escrows uint
  {
    client: principal,
    freelancer: principal,
    total-amount: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map milestones {escrow-id: uint, milestone-id: uint}
  {
    description: (string-ascii 100),
    amount: uint,
    approved: bool,
    completed: bool
  }
)

(define-map escrow-balances uint uint)

(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows escrow-id)
)

(define-read-only (get-milestone (escrow-id uint) (milestone-id uint))
  (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id})
)

(define-read-only (get-escrow-balance (escrow-id uint))
  (default-to u0 (map-get? escrow-balances escrow-id))
)

(define-read-only (get-next-escrow-id)
  (var-get next-escrow-id)
)

(define-public (create-escrow (freelancer principal) (milestone-descriptions (list 10 (string-ascii 100))) (milestone-amounts (list 10 uint)))
  (let
    (
      (escrow-id (var-get next-escrow-id))
      (total-amount (fold + milestone-amounts u0))
      (milestone-count (len milestone-descriptions))
    )
    (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-eq (len milestone-descriptions) (len milestone-amounts)) ERR_INVALID_AMOUNT)
    (asserts! (> milestone-count u0) ERR_INVALID_AMOUNT)
    
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set escrows escrow-id
      {
        client: tx-sender,
        freelancer: freelancer,
        total-amount: total-amount,
        milestone-count: milestone-count,
        completed-milestones: u0,
        status: "active",
        created-at: stacks-block-height
      }
    )
    
    (map-set escrow-balances escrow-id total-amount)
    
    (map create-milestone-entry
      (map tuple-to-milestone-data milestone-descriptions milestone-amounts)
      (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
    )
    
    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

(define-private (tuple-to-milestone-data (desc (string-ascii 100)) (amount uint))
  {description: desc, amount: amount}
)

(define-private (create-milestone-entry (milestone-data {description: (string-ascii 100), amount: uint}) (index uint))
  (let
    (
      (escrow-id (- (var-get next-escrow-id) u1))
    )
    (if (< index (get milestone-count (unwrap-panic (map-get? escrows escrow-id))))
      (map-set milestones {escrow-id: escrow-id, milestone-id: index}
        {
          description: (get description milestone-data),
          amount: (get amount milestone-data),
          approved: false,
          completed: false
        }
      )
      false
    )
  )
)

(define-public (approve-milestone (escrow-id uint) (milestone-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR_MILESTONE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get client escrow)) ERR_NOT_CLIENT)
    (asserts! (is-eq (get status escrow) "active") ERR_INVALID_STATUS)
    (asserts! (not (get approved milestone)) ERR_MILESTONE_ALREADY_APPROVED)
    
    (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id}
      (merge milestone {approved: true})
    )
    (ok true)
  )
)

(define-public (complete-milestone (escrow-id uint) (milestone-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR_MILESTONE_NOT_FOUND))
      (milestone-amount (get amount milestone))
    )
    (asserts! (is-eq tx-sender (get freelancer escrow)) ERR_NOT_FREELANCER)
    (asserts! (is-eq (get status escrow) "active") ERR_INVALID_STATUS)
    (asserts! (get approved milestone) ERR_NOT_AUTHORIZED)
    (asserts! (not (get completed milestone)) ERR_MILESTONE_ALREADY_APPROVED)
    (asserts! (>= (get-escrow-balance escrow-id) milestone-amount) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? milestone-amount tx-sender (get freelancer escrow))))
    
    (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id}
      (merge milestone {completed: true})
    )
    
    (map-set escrow-balances escrow-id (- (get-escrow-balance escrow-id) milestone-amount))
    
    (let
      (
        (new-completed-count (+ (get completed-milestones escrow) u1))
        (updated-escrow (merge escrow {completed-milestones: new-completed-count}))
      )
      (if (is-eq new-completed-count (get milestone-count escrow))
        (map-set escrows escrow-id (merge updated-escrow {status: "completed"}))
        (map-set escrows escrow-id updated-escrow)
      )
    )
    (ok true)
  )
)

(define-public (cancel-escrow (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (remaining-balance (get-escrow-balance escrow-id))
    )
    (asserts! (is-eq tx-sender (get client escrow)) ERR_NOT_CLIENT)
    (asserts! (is-eq (get status escrow) "active") ERR_INVALID_STATUS)
    
    (if (> remaining-balance u0)
      (try! (as-contract (stx-transfer? remaining-balance tx-sender (get client escrow))))
      true
    )
    
    (map-set escrows escrow-id (merge escrow {status: "cancelled"}))
    (map-set escrow-balances escrow-id u0)
    (ok true)
  )
)

(define-public (dispute-escrow (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (or (is-eq tx-sender (get client escrow)) (is-eq tx-sender (get freelancer escrow))) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status escrow) "active") ERR_INVALID_STATUS)
    
    (map-set escrows escrow-id (merge escrow {status: "disputed"}))
    (ok true)
  )
)

(define-public (resolve-dispute (escrow-id uint) (client-refund-amount uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (remaining-balance (get-escrow-balance escrow-id))
      (freelancer-amount (- remaining-balance client-refund-amount))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status escrow) "disputed") ERR_INVALID_STATUS)
    (asserts! (<= client-refund-amount remaining-balance) ERR_INVALID_AMOUNT)
    
    (if (> client-refund-amount u0)
      (try! (as-contract (stx-transfer? client-refund-amount tx-sender (get client escrow))))
      true
    )
    
    (if (> freelancer-amount u0)
      (try! (as-contract (stx-transfer? freelancer-amount tx-sender (get freelancer escrow))))
      true
    )
    
    (map-set escrows escrow-id (merge escrow {status: "resolved"}))
    (map-set escrow-balances escrow-id u0)
    (ok true)
  )
)
