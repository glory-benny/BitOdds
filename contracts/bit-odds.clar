;; BitOdds Protocol: Decentralized Bitcoin Price Discovery Engine
;;
;; A sophisticated decentralized prediction market built on Stacks that 
;; transforms Bitcoin price speculation into a transparent, community-driven
;; consensus mechanism. Participants stake STX tokens to predict BTC price
;; movements, creating liquid prediction pools that reward accurate forecasters
;; while penalizing incorrect predictions.
;;
;; Core Features:
;; - Time-bounded prediction markets with oracle price settlements
;; - Proportional reward distribution based on position sizes
;; - Transparent on-chain governance with configurable parameters
;; - Economic incentives aligned with prediction accuracy
;; - Permissionless market creation and participation

;; CONSTANTS & ERROR HANDLING

;; Administrative Configuration
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))

;; Protocol Error Codes
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-POSITION (err u102))
(define-constant ERR-MARKET-INACTIVE (err u103))
(define-constant ERR-REWARDS-CLAIMED (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INVALID-INPUT (err u106))
(define-constant ERR-MARKET-PENDING (err u107))
(define-constant ERR-MARKET-EXPIRED (err u108))
(define-constant ERR-ALREADY-SETTLED (err u109))

;; PROTOCOL CONFIGURATION

;; Oracle Configuration
(define-data-var oracle-address principal 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Economic Parameters
(define-data-var minimum-position uint u1000000) ;; 1 STX minimum stake
(define-data-var protocol-fee-rate uint u2) ;; 2% platform fee

;; Market Tracking
(define-data-var next-market-id uint u0)

;; DATA STRUCTURES

;; Market Registry - Complete market specifications
(define-map prediction-markets
  uint ;; market-id
  {
    opening-price: uint, ;; BTC/USD at market start (satoshis)
    closing-price: uint, ;; BTC/USD at market end (satoshis)
    bull-pool: uint, ;; Total "up" predictions
    bear-pool: uint, ;; Total "down" predictions
    start-height: uint, ;; Market activation block
    end-height: uint, ;; Market expiration block
    is-settled: bool, ;; Settlement status
  }
)

;; Position Registry - User participation tracking
(define-map participant-positions
  {
    market-id: uint,
    participant: principal,
  }
  {
    direction: (string-ascii 4), ;; "bull" or "bear"
    amount: uint, ;; STX staked
    rewards-claimed: bool, ;; Withdrawal status
  }
)

;; MARKET ADMINISTRATION

;; Initialize New Prediction Market
;; Creates a time-bounded BTC price prediction market with specified parameters
(define-public (initialize-market
    (opening-price uint)
    (start-height uint)
    (end-height uint)
  )
  (let ((market-id (var-get next-market-id)))
    ;; Authorization check
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)

    ;; Parameter validation
    (asserts! (> end-height start-height) ERR-INVALID-INPUT)
    (asserts! (> opening-price u0) ERR-INVALID-INPUT)

    ;; Create market record
    (map-set prediction-markets market-id {
      opening-price: opening-price,
      closing-price: u0,
      bull-pool: u0,
      bear-pool: u0,
      start-height: start-height,
      end-height: end-height,
      is-settled: false,
    })

    ;; Increment counter
    (var-set next-market-id (+ market-id u1))
    (ok market-id)
  )
)

;; Settle Market with Oracle Price
;; Finalizes market outcomes using verified price data
(define-public (settle-market
    (market-id uint)
    (closing-price uint)
  )
  (let ((market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND)))
    ;; Oracle authorization
    (asserts! (is-eq tx-sender (var-get oracle-address)) ERR-UNAUTHORIZED)

    ;; Settlement timing validation
    (asserts! (>= stacks-block-height (get end-height market)) ERR-MARKET-PENDING)
    (asserts! (not (get is-settled market)) ERR-ALREADY-SETTLED)
    (asserts! (> closing-price u0) ERR-INVALID-INPUT)

    ;; Update market with final price
    (map-set prediction-markets market-id
      (merge market {
        closing-price: closing-price,
        is-settled: true,
      })
    )
    (ok true)
  )
)

;; PARTICIPANT OPERATIONS

;; Submit Price Prediction
;; Allows users to stake STX on Bitcoin price direction
(define-public (submit-prediction
    (market-id uint)
    (direction (string-ascii 4))
    (stake-amount uint)
  )
  (let (
      (market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND))
      (current-height stacks-block-height)
    )
    ;; Market timing validation
    (asserts!
      (and
        (>= current-height (get start-height market))
        (< current-height (get end-height market))
      )
      ERR-MARKET-EXPIRED
    )

    ;; Input validation
    (asserts! (or (is-eq direction "bull") (is-eq direction "bear"))
      ERR-INVALID-POSITION
    )
    (asserts! (>= stake-amount (var-get minimum-position)) ERR-INVALID-INPUT)
    (asserts! (<= stake-amount (stx-get-balance tx-sender))
      ERR-INSUFFICIENT-FUNDS
    )

    ;; Execute stake transfer
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

    ;; Record participant position
    (map-set participant-positions {
      market-id: market-id,
      participant: tx-sender,
    } {
      direction: direction,
      amount: stake-amount,
      rewards-claimed: false,
    })

    ;; Update market liquidity pools
    (map-set prediction-markets market-id
      (merge market {
        bull-pool: (if (is-eq direction "bull")
          (+ (get bull-pool market) stake-amount)
          (get bull-pool market)
        ),
        bear-pool: (if (is-eq direction "bear")
          (+ (get bear-pool market) stake-amount)
          (get bear-pool market)
        ),
      })
    )
    (ok true)
  )
)

;; Claim Prediction Rewards
;; Distributes proportional rewards to winning participants
(define-public (claim-rewards (market-id uint))
  (let (
      (market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND))
      (position (unwrap!
        (map-get? participant-positions {
          market-id: market-id,
          participant: tx-sender,
        })
        ERR-NOT-FOUND
      ))
    )
    ;; Claim eligibility validation
    (asserts! (get is-settled market) ERR-MARKET-INACTIVE)
    (asserts! (not (get rewards-claimed position)) ERR-REWARDS-CLAIMED)

    (let (
        ;; Determine winning direction
        (winning-direction (if (> (get closing-price market) (get opening-price market))
          "bull"
          "bear"
        ))
        ;; Calculate pool metrics
        (total-liquidity (+ (get bull-pool market) (get bear-pool market)))
        (winning-pool (if (is-eq winning-direction "bull")
          (get bull-pool market)
          (get bear-pool market)
        ))
      )
      ;; Verify winning position
      (asserts! (is-eq (get direction position) winning-direction)
        ERR-INVALID-POSITION
      )

      ;; Calculate reward distribution
      (let (
          (gross-winnings (/ (* (get amount position) total-liquidity) winning-pool))
          (platform-fee (/ (* gross-winnings (var-get protocol-fee-rate)) u100))
          (net-payout (- gross-winnings platform-fee))
        )
        ;; Execute reward transfers
        (try! (as-contract (stx-transfer? net-payout (as-contract tx-sender) tx-sender)))
        (try! (as-contract (stx-transfer? platform-fee (as-contract tx-sender) CONTRACT-OWNER)))

        ;; Update claim status
        (map-set participant-positions {
          market-id: market-id,
          participant: tx-sender,
        }
          (merge position { rewards-claimed: true })
        )
        (ok net-payout)
      )
    )
  )
)

;; PROTOCOL GOVERNANCE

;; Update Oracle Address
(define-public (configure-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq new-oracle (var-get oracle-address))) ERR-INVALID-INPUT)
    (ok (var-set oracle-address new-oracle))
  )
)

;; Configure Minimum Position Size
(define-public (configure-minimum-position (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> new-minimum u0) ERR-INVALID-INPUT)
    (ok (var-set minimum-position new-minimum))
  )
)

;; Adjust Protocol Fee Rate
(define-public (configure-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-rate u100) ERR-INVALID-INPUT)
    (ok (var-set protocol-fee-rate new-rate))
  )
)

;; Withdraw Protocol Revenue
(define-public (withdraw-treasury (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= amount (stx-get-balance (as-contract tx-sender)))
      ERR-INSUFFICIENT-FUNDS
    )
    (try! (as-contract (stx-transfer? amount (as-contract tx-sender) CONTRACT-OWNER)))
    (ok amount)
  )
)

;; READ-ONLY QUERIES

;; Retrieve Market Information
(define-read-only (get-market-info (market-id uint))
  (map-get? prediction-markets market-id)
)

;; Retrieve Participant Position
(define-read-only (get-participant-position
    (market-id uint)
    (participant principal)
  )
  (map-get? participant-positions {
    market-id: market-id,
    participant: participant,
  })
)

;; Check Protocol Treasury Balance
(define-read-only (get-treasury-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Get Current Configuration
(define-read-only (get-protocol-config)
  {
    oracle: (var-get oracle-address),
    minimum-position: (var-get minimum-position),
    fee-rate: (var-get protocol-fee-rate),
    next-market-id: (var-get next-market-id),
  }
)

;; Settle Market with Oracle Price
;; Finalizes market outcomes using verified price data
(define-public (settle-market
    (market-id uint)
    (closing-price uint)
  )
  (let ((market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND)))
    ;; Oracle authorization
    (asserts! (is-eq tx-sender (var-get oracle-address)) ERR-UNAUTHORIZED)

    ;; Settlement timing validation
    (asserts! (>= stacks-block-height (get end-height market)) ERR-MARKET-PENDING)
    (asserts! (not (get is-settled market)) ERR-ALREADY-SETTLED)
    (asserts! (> closing-price u0) ERR-INVALID-INPUT)

    ;; Update market with final price
    (map-set prediction-markets market-id
      (merge market {
        closing-price: closing-price,
        is-settled: true,
      })
    )
    (ok true)
  )
)

;; PARTICIPANT OPERATIONS

;; Submit Price Prediction
;; Allows users to stake STX on Bitcoin price direction
(define-public (submit-prediction
    (market-id uint)
    (direction (string-ascii 4))
    (stake-amount uint)
  )
  (let (
      (market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND))
      (current-height stacks-block-height)
    )
    ;; Market timing validation
    (asserts!
      (and
        (>= current-height (get start-height market))
        (< current-height (get end-height market))
      )
      ERR-MARKET-EXPIRED
    )

    ;; Input validation
    (asserts! (or (is-eq direction "bull") (is-eq direction "bear"))
      ERR-INVALID-POSITION
    )
    (asserts! (>= stake-amount (var-get minimum-position)) ERR-INVALID-INPUT)
    (asserts! (<= stake-amount (stx-get-balance tx-sender))
      ERR-INSUFFICIENT-FUNDS
    )

    ;; Execute stake transfer
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

    ;; Record participant position
    (map-set participant-positions {
      market-id: market-id,
      participant: tx-sender,
    } {
      direction: direction,
      amount: stake-amount,
      rewards-claimed: false,
    })

    ;; Update market liquidity pools
    (map-set prediction-markets market-id
      (merge market {
        bull-pool: (if (is-eq direction "bull")
          (+ (get bull-pool market) stake-amount)
          (get bull-pool market)
        ),
        bear-pool: (if (is-eq direction "bear")
          (+ (get bear-pool market) stake-amount)
          (get bear-pool market)
        ),
      })
    )
    (ok true)
  )
)

;; Claim Prediction Rewards
;; Distributes proportional rewards to winning participants
(define-public (claim-rewards (market-id uint))
  (let (
      (market (unwrap! (map-get? prediction-markets market-id) ERR-NOT-FOUND))
      (position (unwrap!
        (map-get? participant-positions {
          market-id: market-id,
          participant: tx-sender,
        })
        ERR-NOT-FOUND
      ))
    )
    ;; Claim eligibility validation
    (asserts! (get is-settled market) ERR-MARKET-INACTIVE)
    (asserts! (not (get rewards-claimed position)) ERR-REWARDS-CLAIMED)