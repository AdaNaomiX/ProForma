;; commercial-lease-pro-v1
;; Manages complex commercial lease agreements. Features include base rent,
;; CAM fee management, and compliance tracking for tenant requirements like insurance.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Errors
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-LEASE-NOT-FOUND (err u101))
(define-constant ERR-NOT-LANDLORD (err u102))
(define-constant ERR-NOT-TENANT (err u103))
(define-constant ERR-LEASE-INACTIVE (err u104))
(define-constant ERR-PAYMENT-TYPE-INVALID (err u105))
(define-constant ERR-COMPLIANCE-MET (err u106))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u107))

(define-constant BLOCKS-PER_MONTH u4320)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Structures and Maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-map commercial-leases uint {
  landlord: principal,
  tenant: principal,
  base-rent: uint,
  cam-fee: uint, ;; Common Area Maintenance fee
  start-block: uint,
  end-block: uint,
  is-active: bool
})
(define-data-var lease-counter uint u0)

;; Tracks tenant compliance, e.g., proof of insurance
(define-map compliance-status uint {
  insurance-policy-ipfs-hash: (string-ascii 64),
  is-valid: bool,
  last-updated: uint
})

;; Tracks monthly payments made by tenants
(define-map payment-records (tuple uint uint) { ;; (lease-id, month-block)
  base-rent-paid: uint,
  cam-fee-paid: uint,
  payment-date: uint
})

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public: Landlord Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Landlord creates a new commercial lease
;; @param tenant: The principal of the tenant business
;; @param base-rent: The fixed monthly rent
;; @param cam-fee: The monthly CAM fee
;; @param duration-in-months: The lease term in months
;; @returns (response uint)
(define-public (create-commercial-lease (tenant principal) (base-rent uint) (cam-fee uint) (duration-in-months uint))
  (let ((lease-id (+ u1 (var-get lease-counter)))
        (start-block-val (+ block-height u10))
        (duration-blocks (* duration-in-months BLOCKS-PER_MONTH)))
    (asserts! (is-eq tx-sender (as-contract tx-sender)) ERR-NOT-LANDLORD)
    (map-set commercial-leases lease-id {
      landlord: tx-sender,
      tenant: tenant,
      base-rent: base-rent,
      cam-fee: cam-fee,
      start-block: start-block-val,
      end-block: (+ start-block-val duration-blocks),
      is-active: true
    })
    (var-set lease-counter lease-id)
    (ok lease-id)
  )
)

;; @desc Landlord updates the CAM fee for a lease (e.g., annual adjustment)
;; @param lease-id: The ID of the lease
;; @param new-cam-fee: The new CAM fee amount
;; @returns (response bool uint)
(define-public (update-cam-fee (lease-id uint) (new-cam-fee uint))
  (let ((lease (unwrap! (map-get? commercial-leases lease-id) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get landlord lease)) ERR-NOT-LANDLORD)
    (map-set commercial-leases lease-id (merge lease { cam-fee: new-cam-fee }))
    (ok true)
  )
)

;; @desc Landlord verifies and validates a tenant's compliance submission
;; @param lease-id: The ID of the tenant's lease
;; @param is-valid: Whether the submitted document is valid
;; @returns (response bool uint)
(define-public (validate-compliance (lease-id uint) (is-valid bool))
  (let ((lease (unwrap! (map-get? commercial-leases lease-id) ERR-LEASE-NOT-FOUND))
        (compliance (unwrap! (map-get? compliance-status lease-id) (err u201))))
    (asserts! (is-eq tx-sender (get landlord lease)) ERR-NOT-LANDLORD)
    (map-set compliance-status lease-id (merge compliance { is-valid: is-valid }))
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public: Tenant Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Tenant pays their monthly rent and CAM fee
;; @param lease-id: The ID of the lease
;; @returns (response bool uint)
(define-public (pay-monthly-dues (lease-id uint))
  (let ((lease (unwrap! (map-get? commercial-leases lease-id) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get tenant lease)) ERR-NOT-TENANT)
    (asserts! (get is-active lease) ERR-LEASE-INACTIVE)

    (let ((total-due (+ (get base-rent lease) (get cam-fee lease)))
          (landlord (get landlord lease))
          (payment-key (tuple lease-id (get start-block lease)))))

      (try! (stx-transfer? total-due tx-sender landlord))
      (map-set payment-records payment-key {
        base-rent-paid: (get base-rent lease),
        cam-fee-paid: (get cam-fee lease),
        payment-date: block-height
      })
      (ok true)
    )
  )
)

;; @desc Tenant submits compliance documents (e.g., insurance certificate hash)
;; @param lease-id: The ID of the lease
;; @param ipfs-hash: An IPFS hash pointing to the compliance document
;; @returns (response bool uint)
(define-public (submit-compliance-document (lease-id uint) (ipfs-hash (string-ascii 64)))
  (let ((lease (unwrap! (map-get? commercial-leases lease-id) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get tenant lease)) ERR-NOT-TENANT)
    (map-set compliance-status lease-id {
      insurance-policy-ipfs-hash: ipfs-hash,
      is-valid: false, ;; Awaits landlord validation
      last-updated: block-height
    })
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Gets the details of a commercial lease
;; @param lease-id: The ID of the lease
;; @returns (response object | none)
(define-read-only (get-lease-info (lease-id uint))
  (map-get? commercial-leases lease-id)
)

;; @desc Gets the current compliance status for a tenant
;; @param lease-id: The ID of the lease
;; @returns (response object | none)
(define-read-only (get-compliance-status (lease-id uint))
  (map-get? compliance-status lease-id)
)

;; @desc Gets the payment record for a specific month
;; @param lease-id: The ID of the lease
;; @param month-start-block: The block height when the month started
;; @returns (response object | none)
(define-read-only (get-payment-record (lease-id uint) (month-start-block uint))
  (map-get? payment-records (tuple lease-id month-start-block))
)```

---

### Project 6: Property Management DAO

A Decentralized Autonomous Organization (DAO) for managing a portfolio of properties. Token holders can create and vote on proposals related to maintenance, vendor selection, and budget allocation.

*   **Project Name:** `Syndicate Properties DAO`
*   **Contract Name:** `property-dao-v1`
*   **Short Branch Name:** `feat/dao-voting`

```clarity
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

(define-map voter-tracking (tuple uint principal) bool)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Admin and Token Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Contract owner can mint initial supply of governance tokens
;; @param amount: The total number of tokens to mint
;; @param recipient: The principal to receive the initial supply
;; @returns (response bool uint)
(define-public (mint-initial-supply (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender (as-contract tx-sender)) ERR-UNAUTHORIZED)
    (ft-mint? syndicate-gov-token amount recipient)
  )
)

;; @desc Deposit STX into the DAO treasury
;; @returns (response bool uint)
(define-public (deposit-to-treasury)
  (let ((amount (stx-get-balance tx-sender)))
    (asserts! (> amount u0) (err u201))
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
;; @returns (response uint)
(define-public (create-proposal (title (string-ascii 128)) (description-ipfs (string-ascii 64)) (target principal) (amount uint))
  (let ((proposal-id (+ u1 (var-get proposal-counter)))
        (start-block-val (+ block-height u2)))
    (asserts! (> (ft-get-balance syndicate-gov-token tx-sender) u0) ERR-UNAUTHORIZED)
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
  (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-power (ft-get-balance syndicate-gov-token tx-sender)))
    (asserts! (and (>= block-height (get start-block proposal)) (<= block-height (get end-block proposal))) ERR-VOTING-NOT-ACTIVE)
    (asserts! (is-none (map-get? voter-tracking (tuple proposal-id tx-sender))) ERR-ALREADY-VOTED)
    (asserts! (> voter-power u0) ERR-UNAUTHORIZED)

    (map-set voter-tracking (tuple proposal-id tx-sender) true)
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
  (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND)))
    (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)
    (asserts! (> block-height (+ (get end-block proposal) (var-get execution-delay))) ERR-VOTING-NOT-ACTIVE)
    (asserts! (>= (+ (get votes-for proposal) (get votes-against proposal)) (var-get quorum-threshold)) ERR-INSUFFICIENT-VOTES)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR-INSUFFICIENT-VOTES)

    (let ((payout (get payout-amount proposal)))
      (asserts! (>= (stx-get-balance (as-contract tx-sender)) payout) ERR-NOTHING-IN-TREASURY)
      (try! (as-contract (stx-transfer? payout (as-contract tx-sender) (get target-principal proposal))))
      (map-set proposals proposal-id (merge proposal { executed: true }))
      (ok true)
    )
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Get details of a proposal
;; @returns (response object | none)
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