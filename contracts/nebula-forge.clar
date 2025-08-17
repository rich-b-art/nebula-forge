;; Title: NebulaForge Yield Orchestrator
;;
;; Summary:
;; A programmatic vault that routes deposits across curated
;; strategies, picking the highest-APR venues while enforcing
;; risk and allocation guardrails.
;;
;; Description:
;; NebulaForge is a non-custodial yield router built for
;; composability. Users deposit a SIP-010 fungible token and
;; receive proportional vault shares. The protocol tracks TVL,
;; strategy metadata (risk, APY, TVL), and allocation bands.
;; Deposits auto-allocate to the current best eligible strategy;
;; withdrawals redeem underlying tokens pro-rata. Operators can
;; add strategies, update APYs, and toggle an emergency halt.
;;
;; Notes:
;; - Token transfers follow SIP-010 semantics. On deposit, the
;;   call to `token.transfer` debits the caller (tx-sender) to
;;   this contract. On withdrawal, the contract sends tokens
;;   back to the user using `as-contract`.
;; - This reference keeps share-accounting simple for clarity.
;;   Review math, fees, and slippage controls before production.

;; Import the SIP-010 fungible token trait
(use-trait sip-010-trait 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE.sip-010-trait-ft-standard.sip-010-trait)

;; Constants & Error Codes
(define-constant contract-name "yield-aggregator")
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-STRATEGY-EXISTS (err u103))
(define-constant ERR-STRATEGY-NOT-FOUND (err u104))
(define-constant ERR-STRATEGY-DISABLED (err u105))
(define-constant ERR-MAX-STRATEGIES-REACHED (err u106))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u107))
(define-constant ERR-EMERGENCY-SHUTDOWN (err u108))
(define-constant ERR-TOKEN-NOT-SET (err u109))

;; Data Variables
(define-data-var contract-owner principal tx-sender)
(define-data-var emergency-shutdown bool false)
(define-data-var total-value-locked uint u0)
(define-data-var performance-fee uint u200) ;; 2% in basis points
(define-data-var management-fee uint u100) ;; 1% in basis points
(define-data-var max-strategies uint u10)
;; Store the token contract principal instead of trait
(define-data-var token-contract (optional principal) none)

;; Data Maps
(define-map Strategies
  { strategy-id: uint }
  {
    name: (string-utf8 64),
    protocol: (string-utf8 64),
    enabled: bool,
    tvl: uint,
    apy: uint,
    risk-score: uint,
    last-harvest: uint,
  }
)

(define-map UserDeposits
  { user: principal }
  {
    total-deposit: uint,
    share-tokens: uint,
    last-deposit-block: uint,
  }
)

(define-map StrategyAllocations
  { strategy-id: uint }
  {
    allocation-percentage: uint,
    min-deposit: uint,
    max-deposit: uint,
  }
)

;; Read-only Functions
(define-read-only (get-strategy-list)
  (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
)

(define-read-only (get-strategy-info (strategy-id uint))
  (map-get? Strategies { strategy-id: strategy-id })
)

(define-read-only (get-user-info (user principal))
  (map-get? UserDeposits { user: user })
)

(define-read-only (get-total-tvl)
  (var-get total-value-locked)
)

(define-read-only (get-token-contract)
  (var-get token-contract)
)

(define-read-only (get-active-strategies)
  (let (
      (ids (get-strategy-list))
      (tuples (map unwrap-strategy ids))
    )
    (filter is-strategy-active tuples)
  )
)

(define-read-only (calculate-best-strategy (amount uint))
  (let (
      (active (get-active-strategies))
      (seed {
        best-apy: u0,
        best-strategy: u0,
      })
    )
    (fold calculate-highest-apy active seed)
  )
)

;; Private Helpers (Predicates)
(define-private (is-strategy-active (strategy {
  strategy-id: uint,
  name: (string-utf8 64),
  protocol: (string-utf8 64),
  enabled: bool,
  tvl: uint,
  apy: uint,
  risk-score: uint,
  last-harvest: uint,
}))
  (and (get enabled strategy) (> (get apy strategy) u0))
)

(define-private (calculate-highest-apy
    (strategy {
      strategy-id: uint,
      name: (string-utf8 64),
      protocol: (string-utf8 64),
      enabled: bool,
      tvl: uint,
      apy: uint,
      risk-score: uint,
      last-harvest: uint,
    })
    (acc {
      best-apy: uint,
      best-strategy: uint,
    })
  )
  (if (and
      (get enabled strategy)
      (> (get apy strategy) (get best-apy acc))
    )
        {
      best-apy: (get apy strategy),
      best-strategy: (get strategy-id strategy),
    }
    acc
  )
)

;; Public: Deposit / Withdraw
(define-public (deposit
    (token <sip-010-trait>)
    (amount uint)
  )
  (let (
      (user tx-sender)
      (current (default-to {
        total-deposit: u0,
        share-tokens: u0,
        last-deposit-block: u0,
      }
        (map-get? UserDeposits { user: user })
      ))
    )
    (asserts! (not (var-get emergency-shutdown)) ERR-EMERGENCY-SHUTDOWN)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    ;; Verify token contract matches stored one if set
    (asserts!
      (match (var-get token-contract)
        stored-token (is-eq (contract-of token) stored-token)
        true
      )
      ERR-TOKEN-NOT-SET
    )

    ;; Pull tokens from user into this contract.
    (try! (contract-call? token transfer amount tx-sender (as-contract tx-sender) none))

    (let (
        (new-shares (calculate-shares amount))
        (new-total (+ (get total-deposit current) amount))
      )
      (map-set UserDeposits { user: user } {
        total-deposit: new-total,
        share-tokens: (+ (get share-tokens current) new-shares),
        last-deposit-block: stacks-block-height,
      })

      (var-set total-value-locked (+ (var-get total-value-locked) amount))

      (try! (allocate-to-best-strategy amount))

      (ok true)
    )
  )
)

(define-public (withdraw
    (token <sip-010-trait>)
    (share-amount uint)
  )
  (let (
      (user tx-sender)
      (udep (unwrap! (map-get? UserDeposits { user: user }) ERR-INSUFFICIENT-BALANCE))
    )
    (asserts! (<= share-amount (get share-tokens udep)) ERR-INSUFFICIENT-BALANCE)
    ;; Verify token contract matches stored one if set
    (asserts!
      (match (var-get token-contract)
        stored-token (is-eq (contract-of token) stored-token)
        true
      )
      ERR-TOKEN-NOT-SET
    )

    (let (
        (withdraw-amt (calculate-withdrawal-amount share-amount))
        (new-shares (- (get share-tokens udep) share-amount))
      )
      (map-set UserDeposits { user: user } {
        total-deposit: (- (get total-deposit udep) withdraw-amt),
        share-tokens: new-shares,
        last-deposit-block: (get last-deposit-block udep),
      })

      (var-set total-value-locked (- (var-get total-value-locked) withdraw-amt))

      ;; Send tokens from contract to user.
      (try! (as-contract (contract-call? token transfer withdraw-amt tx-sender user none)))

      (ok withdraw-amt)
    )
  )
)

;; Admin Functions
(define-public (add-strategy
    (name (string-utf8 64))
    (protocol (string-utf8 64))
    (min-deposit uint)
    (max-deposit uint)
  )
  (let ((count (len (get-strategy-list))))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (< count (var-get max-strategies)) ERR-MAX-STRATEGIES-REACHED)
    ;; Validate inputs
    (asserts! (> (len name) u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len protocol) u0) ERR-INVALID-AMOUNT)
    (asserts! (> min-deposit u0) ERR-INVALID-AMOUNT)
    (asserts! (> max-deposit min-deposit) ERR-INVALID-AMOUNT)

    (map-set Strategies { strategy-id: (+ count u1) } {
      name: name,
      protocol: protocol,
      enabled: true,
      tvl: u0,
      apy: u0,
      risk-score: u0,
      last-harvest: stacks-block-height,
    })

    (map-set StrategyAllocations { strategy-id: (+ count u1) } {
      allocation-percentage: u0,
      min-deposit: min-deposit,
      max-deposit: max-deposit,
    })

    (ok true)
  )
)

(define-public (update-strategy-apy
    (strategy-id uint)
    (new-apy uint)
  )
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Validate strategy-id is within valid range
    (asserts! (and (> strategy-id u0) (<= strategy-id (var-get max-strategies)))
      ERR-STRATEGY-NOT-FOUND
    )
    (asserts! (is-some (map-get? Strategies { strategy-id: strategy-id }))
      ERR-STRATEGY-NOT-FOUND
    )
    ;; Validate APY is reasonable (max 10000% = 1,000,000 basis points)
    (asserts! (<= new-apy u1000000) ERR-INVALID-AMOUNT)

    (map-set Strategies { strategy-id: strategy-id }
      (merge
        (unwrap! (map-get? Strategies { strategy-id: strategy-id })
          ERR-STRATEGY-NOT-FOUND
        ) { apy: new-apy }
      ))

    (ok true)
  )
)

(define-public (toggle-emergency-shutdown)
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set emergency-shutdown (not (var-get emergency-shutdown)))
    (ok true)
  )
)

(define-public (set-token-contract (new-token <sip-010-trait>))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Ensure we're not setting the same token contract twice
    (let ((new-token-principal (contract-of new-token)))
      (asserts! (not (is-eq (var-get token-contract) (some new-token-principal)))
        ERR-STRATEGY-EXISTS
      )
      (var-set token-contract (some new-token-principal))
      (ok true)
    )
  )
)

;; Internal Math & Allocation
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Simple share logic:
;; - First depositor: 1:1 shares
;; - Thereafter: shares = amount * 1_000_000 / TVL
(define-private (calculate-shares (amount uint))
  (let ((tvl (var-get total-value-locked)))
    (if (is-eq tvl u0)
      amount
      (/ (* amount u1000000) tvl)
    )
  )
)

;; Redeem math (mirrors share logic with 1_000_000 denominator).
(define-private (calculate-withdrawal-amount (share-amount uint))
  (let ((tvl (var-get total-value-locked)))
    (/ (* share-amount tvl) u1000000)
  )
)

(define-private (allocate-to-best-strategy (amount uint))
  (let ((best (calculate-best-strategy amount)))
    (if (is-eq (get best-strategy best) u0)
      (ok true)
      (reallocate-funds (get best-strategy best) amount)
    )
  )
)

(define-private (reallocate-funds
    (strategy-id uint)
    (amount uint)
  )
  (let (
      (strategy (unwrap! (map-get? Strategies { strategy-id: strategy-id })
        ERR-STRATEGY-NOT-FOUND
      ))
      (alloc (unwrap! (map-get? StrategyAllocations { strategy-id: strategy-id })
        ERR-STRATEGY-NOT-FOUND
      ))
    )
    (asserts! (get enabled strategy) ERR-STRATEGY-DISABLED)
    (asserts! (>= amount (get min-deposit alloc)) ERR-INVALID-AMOUNT)
    (asserts! (<= amount (get max-deposit alloc)) ERR-INVALID-AMOUNT)

    ;; Update strategy TVL book-keeping
    (map-set Strategies { strategy-id: strategy-id }
      (merge strategy { tvl: (+ (get tvl strategy) amount) })
    )

    (ok true)
  )
)

;; Utilities
(define-private (unwrap-strategy (strategy-id uint))
  (let ((maybe (map-get? Strategies { strategy-id: strategy-id })))
    (if (is-some maybe)
      (let ((s (unwrap-panic maybe)))
        {
          strategy-id: strategy-id,
          name: (get name s),
          protocol: (get protocol s),
          enabled: (get enabled s),
          tvl: (get tvl s),
          apy: (get apy s),
          risk-score: (get risk-score s),
          last-harvest: (get last-harvest s),
        }
      )
      {
        strategy-id: strategy-id,
        name: u"uninitialized",
        protocol: u"uninitialized",
        enabled: false,
        tvl: u0,
        apy: u0,
        risk-score: u0,
        last-harvest: u0,
      }
    )
  )
)
