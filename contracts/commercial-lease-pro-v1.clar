;; property-dao-v1
;; A DAO for decentralized property management. Members use governance tokens
;; to vote on proposals related to property maintenance, budgets, and vendors.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Errors
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-VOTING-NOT-ACTIVE (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u104))
(define-constant ERR-INSUFFICIENT-VOTES (err u105))
(define-constant ERR-NOTHING-IN-TREASURY (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-NO-TOKENS (err u108))

(define-constant CONTRACT-OWNER tx-sender)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data and State
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; SIP-010 Fungible Token for DAO Governance
(define-fungible-token syndicate-gov-token)
(define-data-var token-uri (string-utf8 256) u"")

;; DAO Treasury and Proposals
(define-data-var proposal-counter uint u0)
(define-data-var voting-period uint u576) ;; 576 blocks = ~4 days
(define-data-var execution-delay uint u144) ;; 1 day delay after vote passes
(define-data-var quorum-threshold uint u1000000) ;; Minimum total votes required

(define-map proposals uint {
  proposer: principal,
  title: (string-ascii 128),
  description-ipfs: (string-ascii 64),
  start-block: uint,
  end-block: uint,
  votes-for: uint,
  votes-against: uint,
  executed: bool,
  target-principal: principal,
  payout-amount: uint
})

(define-map voter-tracking {proposal-id: uint, voter: principal} bool)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Admin and Token Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Contract owner can mint initial supply of governance tokens
;; @param amount: The total number of tokens to mint
;; @param recipient: The principal to receive the initial supply
;; @returns (response bool uint)
(define-public (mint-initial-supply (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (ft-mint? syndicate-gov-token amount recipient)
  )
)

;; @desc Deposit STX into the DAO treasury
;; @param amount: The amount of STX to deposit
;; @returns (response bool uint)
(define-public (deposit-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; DAO Core Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Create a new proposal for the DAO to vote on
;; @param title: A short title for the proposal
;; @param description-ipfs: An IPFS hash with the full proposal text
;; @param target: The principal to receive funds if the proposal passes
;; @param amount: The amount of STX to send from the treasury
;; @returns (response uint uint)
(define-public (create-proposal (title (string-ascii 128)) (description-ipfs (string-ascii 64)) (target principal) (amount uint))
  (let (
    (proposal-id (+ u1 (var-get proposal-counter)))
    (start-block-val (+ block-height u2))
    (voter-balance (ft-get-balance syndicate-gov-token tx-sender))
  )
    (asserts! (> voter-balance u0) ERR-NO-TOKENS)
    (var-set proposal-counter proposal-id)
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: title,
      description-ipfs: description-ipfs,
      start-block: start-block-val,
      end-block: (+ start-block-val (var-get voting-period)),
      votes-for: u0,
      votes-against: u0,
      executed: false,
      target-principal: target,
      payout-amount: amount
    })
    (ok proposal-id)
  )
)

;; @desc Cast a vote on an active proposal
;; @param proposal-id: The ID of the proposal
;; @param in-favor: Whether the vote is for or against the proposal
;; @returns (response bool uint)
(define-public (vote (proposal-id uint) (in-favor bool))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (voter-power (ft-get-balance syndicate-gov-token tx-sender))
  )
    (asserts! (and (>= block-height (get start-block proposal)) (<= block-height (get end-block proposal))) ERR-VOTING-NOT-ACTIVE)
    (asserts! (is-none (map-get? voter-tracking {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)
    (asserts! (> voter-power u0) ERR-NO-TOKENS)

    (map-set voter-tracking {proposal-id: proposal-id, voter: tx-sender} true)
    (if in-favor
      (map-set proposals proposal-id (merge proposal { votes-for: (+ voter-power (get votes-for proposal))}))
      (map-set proposals proposal-id (merge proposal { votes-against: (+ voter-power (get votes-against proposal))}))
    )
    (ok true)
  )
)

;; @desc Execute a proposal that has passed the voting period and quorum
;; @param proposal-id: The ID of the proposal to execute
;; @returns (response bool uint)
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (payout (get payout-amount proposal))
    (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
  )
    (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)
    (asserts! (> block-height (+ (get end-block proposal) (var-get execution-delay))) ERR-VOTING-NOT-ACTIVE)
    (asserts! (>= total-votes (var-get quorum-threshold)) ERR-INSUFFICIENT-VOTES)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR-INSUFFICIENT-VOTES)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) payout) ERR-NOTHING-IN-TREASURY)

    (try! (as-contract (stx-transfer? payout tx-sender (get target-principal proposal))))
    (map-set proposals proposal-id (merge proposal { executed: true }))
    (ok true)
  )
)

;; @desc Update governance parameters (only contract owner)
;; @param new-voting-period: New voting period in blocks
;; @param new-execution-delay: New execution delay in blocks
;; @param new-quorum: New quorum threshold
;; @returns (response bool uint)
(define-public (update-governance-params (new-voting-period uint) (new-execution-delay uint) (new-quorum uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set voting-period new-voting-period)
    (var-set execution-delay new-execution-delay)
    (var-set quorum-threshold new-quorum)
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Get details of a proposal
;; @param proposal-id: The ID of the proposal
;; @returns (optional proposal-data)
(define-read-only (get-proposal-data (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; @desc Get the DAO treasury balance
;; @returns uint
(define-read-only (get-treasury-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; @desc Get the governance token balance for a user
;; @param who: The principal of the user
;; @returns uint
(define-read-only (get-token-balance (who principal))
  (ft-get-balance syndicate-gov-token who)
)

;; @desc Check if a user has voted on a proposal
;; @param proposal-id: The ID of the proposal
;; @param voter: The principal of the voter
;; @returns bool
(define-read-only (has-voted (proposal-id uint) (voter principal))
  (default-to false (map-get? voter-tracking {proposal-id: proposal-id, voter: voter}))
)

;; @desc Get current governance parameters
;; @returns tuple with voting-period, execution-delay, and quorum-threshold
(define-read-only (get-governance-params)
  {
    voting-period: (var-get voting-period),
    execution-delay: (var-get execution-delay),
    quorum-threshold: (var-get quorum-threshold)
  }
)

;; @desc Get proposal counter
;; @returns uint
(define-read-only (get-proposal-counter)
  (var-get proposal-counter)
)

;; @desc Check if proposal can be executed
;; @param proposal-id: The ID of the proposal
;; @returns bool
(define-read-only (can-execute-proposal (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal 
      (and
        (not (get executed proposal))
        (> block-height (+ (get end-block proposal) (var-get execution-delay)))
        (>= (+ (get votes-for proposal) (get votes-against proposal)) (var-get quorum-threshold))
        (> (get votes-for proposal) (get votes-against proposal))
        (>= (stx-get-balance (as-contract tx-sender)) (get payout-amount proposal))
      )
    false
  )
)