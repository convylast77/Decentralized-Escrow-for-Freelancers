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

(define-constant ERR_EXTENSION_NOT_FOUND (err u201))
(define-constant ERR_INVALID_EXTENSION (err u202))
(define-constant ERR_ALREADY_PROCESSED (err u203))

(define-constant ERR_NOT_INSURED (err u301))
(define-constant ERR_CLAIM_EXISTS (err u302))
(define-constant ERR_INSUFFICIENT_POOL (err u303))
(define-constant ERR_INVALID_CLAIM (err u304))

(define-data-var insurance-pool-balance uint u0)
(define-data-var total-claims-paid uint u0)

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


(define-map freelancer-reputation principal
  {
    total-escrows: uint,
    completed-escrows: uint,
    total-earnings: uint,
    average-rating: uint,
    total-ratings: uint,
    on-time-completions: uint
  }
)

(define-map escrow-ratings uint
  {
    rating: uint,
    rated: bool,
    completion-time: uint
  }
)

(define-read-only (get-reputation (freelancer principal))
  (default-to 
    {total-escrows: u0, completed-escrows: u0, total-earnings: u0, 
     average-rating: u0, total-ratings: u0, on-time-completions: u0}
    (map-get? freelancer-reputation freelancer)
  )
)

(define-read-only (get-reputation-score (freelancer principal))
  (let
    (
      (rep (get-reputation freelancer))
      (completion-rate (if (> (get total-escrows rep) u0) 
                       (/ (* (get completed-escrows rep) u100) (get total-escrows rep)) u0))
      (rating-score (get average-rating rep))
      (on-time-rate (if (> (get completed-escrows rep) u0)
                    (/ (* (get on-time-completions rep) u100) (get completed-escrows rep)) u0))
    )
    (/ (+ completion-rate rating-score on-time-rate) u3)
  )
)

(define-public (update-freelancer-reputation (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (freelancer (get freelancer escrow))
      (current-rep (get-reputation freelancer))
    )
    (asserts! (is-eq (get status escrow) "completed") ERR_INVALID_STATUS)
    
    (map-set freelancer-reputation freelancer
      {
        total-escrows: (+ (get total-escrows current-rep) u1),
        completed-escrows: (+ (get completed-escrows current-rep) u1),
        total-earnings: (+ (get total-earnings current-rep) (get total-amount escrow)),
        average-rating: (get average-rating current-rep),
        total-ratings: (get total-ratings current-rep),
        on-time-completions: (get on-time-completions current-rep)
      }
    )
    (ok true)
  )
)

(define-public (rate-freelancer (escrow-id uint) (rating uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (freelancer (get freelancer escrow))
      (current-rep (get-reputation freelancer))
      (current-rating (default-to {rating: u0, rated: false, completion-time: u0} 
                      (map-get? escrow-ratings escrow-id)))
    )
    (asserts! (is-eq tx-sender (get client escrow)) ERR_NOT_CLIENT)
    (asserts! (is-eq (get status escrow) "completed") ERR_INVALID_STATUS)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_AMOUNT)
    (asserts! (not (get rated current-rating)) ERR_MILESTONE_ALREADY_APPROVED)
    
    (let
      (
        (new-total-ratings (+ (get total-ratings current-rep) u1))
        (new-rating-sum (+ (* (get average-rating current-rep) (get total-ratings current-rep)) rating))
        (new-average (if (> new-total-ratings u0) (/ new-rating-sum new-total-ratings) u0))
      )
      (map-set freelancer-reputation freelancer
        (merge current-rep 
          {
            average-rating: new-average,
            total-ratings: new-total-ratings
          }
        )
      )
      
      (map-set escrow-ratings escrow-id
        {
          rating: rating,
          rated: true,
          completion-time: stacks-block-height
        }
      )
      (ok true)
    )
  )
)

(define-map extension-requests 
  {escrow-id: uint, milestone-id: uint, request-id: uint}
  {
    requester: principal,
    extension-blocks: uint,
    penalty-amount: uint,
    reason: (string-ascii 200),
    status: (string-ascii 20),
    created-at: uint,
    processed-at: uint
  }
)

(define-map extension-counters 
  {escrow-id: uint, milestone-id: uint} 
  uint
)

(define-map milestone-extensions
  {escrow-id: uint, milestone-id: uint}
  {
    total-extensions: uint,
    total-extension-blocks: uint,
    total-penalties-paid: uint,
    original-deadline: uint,
    current-deadline: uint
  }
)

(define-read-only (get-extension-request (escrow-id uint) (milestone-id uint) (request-id uint))
  (map-get? extension-requests {escrow-id: escrow-id, milestone-id: milestone-id, request-id: request-id})
)

(define-read-only (get-milestone-extension-data (escrow-id uint) (milestone-id uint))
  (map-get? milestone-extensions {escrow-id: escrow-id, milestone-id: milestone-id})
)

(define-read-only (get-next-request-id (escrow-id uint) (milestone-id uint))
  (default-to u0 (map-get? extension-counters {escrow-id: escrow-id, milestone-id: milestone-id}))
)

(define-public (request-extension (escrow-id uint) (milestone-id uint) (extension-blocks uint) (penalty-amount uint) (reason (string-ascii 200)))
  (let
    (
      (request-id (get-next-request-id escrow-id milestone-id))
    )
    (asserts! (> extension-blocks u0) ERR_INVALID_EXTENSION)
    
    (map-set extension-requests 
      {escrow-id: escrow-id, milestone-id: milestone-id, request-id: request-id}
      {
        requester: tx-sender,
        extension-blocks: extension-blocks,
        penalty-amount: penalty-amount,
        reason: reason,
        status: "pending",
        created-at: stacks-block-height,
        processed-at: u0
      }
    )
    
    (map-set extension-counters 
      {escrow-id: escrow-id, milestone-id: milestone-id} 
      (+ request-id u1)
    )
    
    (ok request-id)
  )
)

(define-public (approve-extension (escrow-id uint) (milestone-id uint) (request-id uint))
  (let
    (
      (request (unwrap! (get-extension-request escrow-id milestone-id request-id) ERR_EXTENSION_NOT_FOUND))
      (current-extension (default-to 
        {total-extensions: u0, total-extension-blocks: u0, total-penalties-paid: u0, 
         original-deadline: stacks-block-height, current-deadline: stacks-block-height}
        (get-milestone-extension-data escrow-id milestone-id)))
    )
    (asserts! (is-eq (get status request) "pending") ERR_ALREADY_PROCESSED)
    
    (if (> (get penalty-amount request) u0)
      (try! (stx-transfer? (get penalty-amount request) (get requester request) tx-sender))
      true
    )
    
    (map-set extension-requests 
      {escrow-id: escrow-id, milestone-id: milestone-id, request-id: request-id}
      (merge request {status: "approved", processed-at: stacks-block-height})
    )
    
    (map-set milestone-extensions
      {escrow-id: escrow-id, milestone-id: milestone-id}
      {
        total-extensions: (+ (get total-extensions current-extension) u1),
        total-extension-blocks: (+ (get total-extension-blocks current-extension) (get extension-blocks request)),
        total-penalties-paid: (+ (get total-penalties-paid current-extension) (get penalty-amount request)),
        original-deadline: (get original-deadline current-extension),
        current-deadline: (+ (get current-deadline current-extension) (get extension-blocks request))
      }
    )
    
    (ok true)
  )
)

(define-public (reject-extension (escrow-id uint) (milestone-id uint) (request-id uint))
  (let
    (
      (request (unwrap! (get-extension-request escrow-id milestone-id request-id) ERR_EXTENSION_NOT_FOUND))
    )
    (asserts! (is-eq (get status request) "pending") ERR_ALREADY_PROCESSED)
    
    (map-set extension-requests 
      {escrow-id: escrow-id, milestone-id: milestone-id, request-id: request-id}
      (merge request {status: "rejected", processed-at: stacks-block-height})
    )
    
    (ok true)
  )
)

(define-map insurance-members principal
  {
    enrolled: bool,
    total-contributed: uint,
    claims-filed: uint,
    last-contribution: uint
  }
)

(define-map insurance-claims uint
  {
    freelancer: principal,
    escrow-id: uint,
    claim-amount: uint,
    status: (string-ascii 20),
    filed-at: uint,
    resolved-at: uint
  }
)

(define-data-var next-claim-id uint u1)

(define-read-only (get-pool-balance)
  (var-get insurance-pool-balance)
)

(define-read-only (get-insurance-status (freelancer principal))
  (default-to {enrolled: false, total-contributed: u0, claims-filed: u0, last-contribution: u0}
    (map-get? insurance-members freelancer))
)

(define-public (enroll-insurance)
  (begin
    (map-set insurance-members tx-sender
      {enrolled: true, total-contributed: u0, claims-filed: u0, last-contribution: u0})
    (ok true)
  )
)

(define-public (contribute-to-pool (amount uint))
  (let ((member-status (get-insurance-status tx-sender)))
    (asserts! (get enrolled member-status) ERR_NOT_INSURED)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set insurance-pool-balance (+ (var-get insurance-pool-balance) amount))
    (map-set insurance-members tx-sender
      (merge member-status {total-contributed: (+ (get total-contributed member-status) amount), last-contribution: stacks-block-height}))
    (ok true)
  )
)

(define-public (file-insurance-claim (escrow-id uint) (claim-amount uint))
  (let ((claim-id (var-get next-claim-id)) (member-status (get-insurance-status tx-sender)))
    (asserts! (get enrolled member-status) ERR_NOT_INSURED)
    (map-set insurance-claims claim-id
      {freelancer: tx-sender, escrow-id: escrow-id, claim-amount: claim-amount, status: "pending", filed-at: stacks-block-height, resolved-at: u0})
    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)
  )
)

(define-public (approve-insurance-claim (claim-id uint))
  (let ((claim (unwrap! (map-get? insurance-claims claim-id) ERR_INVALID_CLAIM)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= (get claim-amount claim) (var-get insurance-pool-balance)) ERR_INSUFFICIENT_POOL)
    (try! (as-contract (stx-transfer? (get claim-amount claim) tx-sender (get freelancer claim))))
    (var-set insurance-pool-balance (- (var-get insurance-pool-balance) (get claim-amount claim)))
    (var-set total-claims-paid (+ (var-get total-claims-paid) (get claim-amount claim)))
    (map-set insurance-claims claim-id (merge claim {status: "approved", resolved-at: stacks-block-height}))
    (ok true)
  )
)