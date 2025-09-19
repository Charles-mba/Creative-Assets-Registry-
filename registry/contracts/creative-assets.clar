;; Creative Assets Registry Contract
;; Description: A smart contract for registering and managing creative digital assets

;; Constants and Asset Configuration
(define-constant admin-address tx-sender)
(define-constant error-admin-only (err u100))
(define-constant error-not-asset-holder (err u101))
(define-constant error-asset-not-found (err u102))
(define-constant error-access-denied (err u103))
(define-constant error-duplicate-registration (err u104))
(define-constant error-permit-expired (err u105))
(define-constant error-invalid-commission (err u106))
(define-constant error-zero-amount (err u107))
(define-constant error-permit-not-found (err u108))
(define-constant error-no-earnings (err u109))
(define-constant error-transfer-failed (err u110))
(define-constant error-commission-failed (err u111))
(define-constant error-invalid-input (err u112))
(define-constant error-invalid-duration (err u113))

;; Data storage
(define-map creative-assets
  { asset-id: uint }
  {
    originator: principal,
    asset-name: (string-ascii 256),
    asset-details: (string-utf8 1024),
    registration-date: uint,
    external-link: (optional (string-ascii 256)),
    commission-rate: uint,
    resource-uri: (string-ascii 256)
  }
)

;; Ownership mapping
(define-map asset-holders
  { asset-id: uint }
  { holder: principal }
)

;; Asset counter
(define-data-var asset-counter uint u0)

;; Permit details mapping
(define-map usage-permits
  { asset-id: uint, permitted-user: principal }
  {
    start-block: uint,
    end-block: uint,
    permit-category: (string-ascii 64),
    usage-conditions: (string-utf8 1024),
    is-active: bool
  }
)

;; Revenue tracking for commissions
(define-map originator-earnings
  { originator: principal }
  { total: uint }
)

;; Commission transactions history
(define-map commission-records
  { asset-id: uint, record-id: uint }
  {
    payer: principal,
    recipient: principal,
    value: uint,
    block-time: uint
  }
)

(define-data-var commission-record-counter uint u0)

;; Input validation functions
(define-private (validate-string-ascii (input (string-ascii 256)))
  (> (len input) u0)
)

(define-private (validate-string-utf8 (input (string-utf8 1024)))
  (> (len input) u0)
)

(define-private (validate-string-ascii-64 (input (string-ascii 64)))
  (> (len input) u0)
)

(define-private (validate-asset-id (asset-id uint))
  (< asset-id (var-get asset-counter))
)

(define-private (validate-duration (duration uint))
  (and (> duration u0) (<= duration u52560000)) ;; Maximum ~100 years in blocks
)

(define-private (validate-principal (user principal))
  (not (is-eq user 'ST000000000000000000002AMW42H))
)

;; Read-only functions

(define-read-only (get-asset-counter)
  (var-get asset-counter)
)

(define-read-only (get-asset-details (asset-id uint))
  (map-get? creative-assets { asset-id: asset-id })
)

(define-read-only (get-asset-holder (asset-id uint))
  (match (map-get? asset-holders { asset-id: asset-id })
    ownership (ok (get holder ownership))
    (err error-asset-not-found)
  )
)

(define-read-only (get-permit-details (asset-id uint) (permitted-user principal))
  (match (map-get? usage-permits { asset-id: asset-id, permitted-user: permitted-user })
    permit-data (ok permit-data)
    (err error-permit-not-found)
  )
)

(define-read-only (get-originator-earnings (originator principal))
  (default-to { total: u0 } (map-get? originator-earnings { originator: originator }))
)

(define-read-only (get-current-block-number)
  burn-block-height
)

(define-read-only (is-permit-active (asset-id uint) (permitted-user principal))
  (match (map-get? usage-permits { asset-id: asset-id, permitted-user: permitted-user })
    permit-data 
      (and 
        (get is-active permit-data)
        (> (get end-block permit-data) burn-block-height))
    false
  )
)

;; Public functions

;; Register new creative asset
(define-public (register-asset 
                (asset-name (string-ascii 256))
                (asset-details (string-utf8 1024))
                (external-link (optional (string-ascii 256)))
                (commission-rate uint)
                (resource-uri (string-ascii 256)))
  (let 
    (
      (asset-id (var-get asset-counter))
      (registration-date burn-block-height)
      (validated-asset-name asset-name)
      (validated-asset-details asset-details)
      (validated-external-link external-link)
      (validated-resource-uri resource-uri)
    )
    
    ;; Validate inputs
    (asserts! (validate-string-ascii validated-asset-name) (err error-invalid-input))
    (asserts! (validate-string-utf8 validated-asset-details) (err error-invalid-input))
    (asserts! (validate-string-ascii validated-resource-uri) (err error-invalid-input))
    
    ;; Validate commission rate (0-100%)
    (asserts! (<= commission-rate u100) (err error-invalid-commission))
    
    ;; Store asset info
    (map-set creative-assets
      { asset-id: asset-id }
      {
        originator: tx-sender,
        asset-name: validated-asset-name,
        asset-details: validated-asset-details,
        registration-date: registration-date,
        external-link: validated-external-link,
        commission-rate: commission-rate,
        resource-uri: validated-resource-uri
      }
    )
    
    ;; Set ownership
    (map-set asset-holders
      { asset-id: asset-id }
      { holder: tx-sender }
    )
    
    ;; Increment asset counter
    (var-set asset-counter (+ asset-id u1))
    
    ;; Return asset ID
    (ok asset-id)
  )
)

;; Transfer ownership of creative asset
(define-public (transfer-asset (asset-id uint) (new-holder principal))
  (let
    (
      (current-holder (unwrap! (get-asset-holder asset-id) (err error-asset-not-found)))
      (validated-new-holder new-holder)
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id asset-id) (err error-asset-not-found))
    (asserts! (validate-principal validated-new-holder) (err error-invalid-input))
    
    ;; Check if sender is the asset holder
    (asserts! (is-eq tx-sender current-holder) (err error-not-asset-holder))
    
    ;; Update ownership
    (map-set asset-holders
      { asset-id: asset-id }
      { holder: validated-new-holder }
    )
    
    (ok true)
  )
)

;; Update asset metadata
(define-public (update-asset-info 
                (asset-name (string-ascii 256))
                (asset-details (string-utf8 1024))
                (external-link (optional (string-ascii 256)))
                (resource-uri (string-ascii 256))
                (asset-id uint))
  (let
    (
      (asset-info (unwrap! (map-get? creative-assets { asset-id: asset-id }) (err error-asset-not-found)))
      (current-holder (unwrap! (get-asset-holder asset-id) (err error-asset-not-found)))
      (validated-asset-name asset-name)
      (validated-asset-details asset-details)
      (validated-external-link external-link)
      (validated-resource-uri resource-uri)
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id asset-id) (err error-asset-not-found))
    (asserts! (validate-string-ascii validated-asset-name) (err error-invalid-input))
    (asserts! (validate-string-utf8 validated-asset-details) (err error-invalid-input))
    (asserts! (validate-string-ascii validated-resource-uri) (err error-invalid-input))
    
    ;; Ensure only holder can update
    (asserts! (is-eq tx-sender current-holder) (err error-not-asset-holder))
    
    ;; Update asset info while preserving registration date, originator and commission rate
    (map-set creative-assets
      { asset-id: asset-id }
      {
        originator: (get originator asset-info),
        asset-name: validated-asset-name,
        asset-details: validated-asset-details,
        registration-date: (get registration-date asset-info),
        external-link: validated-external-link,
        commission-rate: (get commission-rate asset-info),
        resource-uri: validated-resource-uri
      }
    )
    
    (ok true)
  )
)

;; Update commission rate
(define-public (update-commission-rate (asset-id uint) (commission-rate uint))
  (let
    (
      (validated-asset-id asset-id)
      (asset-info (unwrap! (map-get? creative-assets { asset-id: validated-asset-id }) (err error-asset-not-found)))
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id validated-asset-id) (err error-asset-not-found))
    
    ;; Ensure only originator can update commission
    (asserts! (is-eq tx-sender (get originator asset-info)) (err error-access-denied))
    
    ;; Validate commission rate (0-100%)
    (asserts! (<= commission-rate u100) (err error-invalid-commission))
    
    ;; Update commission rate while preserving other asset info
    (map-set creative-assets
      { asset-id: validated-asset-id }
      {
        originator: (get originator asset-info),
        asset-name: (get asset-name asset-info),
        asset-details: (get asset-details asset-info),
        registration-date: (get registration-date asset-info),
        external-link: (get external-link asset-info),
        commission-rate: commission-rate,
        resource-uri: (get resource-uri asset-info)
      }
    )
    
    (ok true)
  )
)

;; Helper function to handle commission payments
(define-private (process-commission-payment
                 (asset-id uint)
                 (permitted-user principal)
                 (total-payment uint)
                 (commission-amount uint)
                 (originator principal)
                 (current-holder principal))
  (begin
    ;; Transfer commission to originator
    (match (stx-transfer? commission-amount current-holder originator)
      success
        (begin
          ;; Update originator earnings
          (let ((current-earnings (get total (get-originator-earnings originator))))
            (map-set originator-earnings
              { originator: originator }
              { total: (+ current-earnings commission-amount) }
            )
          )
          
          ;; Record commission transaction
          (let ((record-id (var-get commission-record-counter)))
            (map-set commission-records
              { asset-id: asset-id, record-id: record-id }
              {
                payer: permitted-user,
                recipient: originator,
                value: commission-amount,
                block-time: burn-block-height
              }
            )
            (var-set commission-record-counter (+ record-id u1))
          )
          
          (ok true)
        )
      error (err error-commission-failed)
    )
  )
)

;; Issue a usage permit for the asset
(define-public (grant-usage-permit 
                (asset-id uint)
                (permitted-user principal)
                (duration uint)
                (permit-category (string-ascii 64))
                (usage-conditions (string-utf8 1024))
                (payment uint))
  (let
    (
      (asset-info (unwrap! (map-get? creative-assets { asset-id: asset-id }) (err error-asset-not-found)))
      (current-holder (unwrap! (get-asset-holder asset-id) (err error-asset-not-found)))
      (commission-amount (* payment (/ (get commission-rate asset-info) u100)))
      (holder-amount (- payment commission-amount))
      (originator (get originator asset-info))
      (current-block burn-block-height)
      (start-block current-block)
      (validated-end-block (+ current-block duration))
      (validated-permitted-user permitted-user)
      (validated-permit-category permit-category)
      (validated-usage-conditions usage-conditions)
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id asset-id) (err error-asset-not-found))
    (asserts! (validate-principal validated-permitted-user) (err error-invalid-input))
    (asserts! (validate-duration duration) (err error-invalid-duration))
    (asserts! (validate-string-ascii-64 validated-permit-category) (err error-invalid-input))
    (asserts! (validate-string-utf8 validated-usage-conditions) (err error-invalid-input))
    
    ;; Ensure only holder can grant permit
    (asserts! (is-eq tx-sender current-holder) (err error-not-asset-holder))
    
    ;; Check payment is not zero
    (asserts! (> payment u0) (err error-zero-amount))
    
    ;; Transfer payment from permitted user
    (match (stx-transfer? payment validated-permitted-user tx-sender)
      payment-success
        (begin
          ;; If originator is not the holder, send commission
          (if (not (is-eq originator current-holder))
              ;; Handle commission payment and store permit if successful
              (unwrap! (process-commission-payment asset-id validated-permitted-user payment commission-amount originator current-holder) 
                      (err error-commission-failed))
              true
          )
          
          ;; Store permit details
          (map-set usage-permits
            { asset-id: asset-id, permitted-user: validated-permitted-user }
            {
              start-block: start-block,
              end-block: validated-end-block,
              permit-category: validated-permit-category,
              usage-conditions: validated-usage-conditions,
              is-active: true
            }
          )
          
          (ok true)
        )
      payment-error (err error-transfer-failed)
    )
  )
)

;; Revoke a usage permit
(define-public (revoke-permit (asset-id uint) (permitted-user principal))
  (let
    (
      (current-holder (unwrap! (get-asset-holder asset-id) (err error-asset-not-found)))
      (validated-permitted-user permitted-user)
      (permit-info (unwrap! (map-get? usage-permits { asset-id: asset-id, permitted-user: validated-permitted-user }) 
                            (err error-permit-not-found)))
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id asset-id) (err error-asset-not-found))
    (asserts! (validate-principal validated-permitted-user) (err error-invalid-input))
    
    ;; Ensure only holder can revoke permit
    (asserts! (is-eq tx-sender current-holder) (err error-not-asset-holder))
    
    ;; Update permit to inactive
    (map-set usage-permits
      { asset-id: asset-id, permitted-user: validated-permitted-user }
      {
        start-block: (get start-block permit-info),
        end-block: (get end-block permit-info),
        permit-category: (get permit-category permit-info),
        usage-conditions: (get usage-conditions permit-info),
        is-active: false
      }
    )
    
    (ok true)
  )
)

;; Extend permit duration
(define-public (extend-permit (asset-id uint) (additional-duration uint) (payment uint))
  (let
    (
      (asset-info (unwrap! (map-get? creative-assets { asset-id: asset-id }) (err error-asset-not-found)))
      (current-holder (unwrap! (get-asset-holder asset-id) (err error-asset-not-found)))
      (permit-info (unwrap! (map-get? usage-permits { asset-id: asset-id, permitted-user: tx-sender }) 
                            (err error-permit-not-found)))
      (commission-amount (* payment (/ (get commission-rate asset-info) u100)))
      (holder-amount (- payment commission-amount))
      (originator (get originator asset-info))
      (current-block burn-block-height)
      (validated-new-end-block (+ (get end-block permit-info) additional-duration))
    )
    
    ;; Validate inputs
    (asserts! (validate-asset-id asset-id) (err error-asset-not-found))
    (asserts! (validate-duration additional-duration) (err error-invalid-duration))
    
    ;; Check if permit is active
    (asserts! (get is-active permit-info) (err error-permit-expired))
    
    ;; Check payment is not zero
    (asserts! (> payment u0) (err error-zero-amount))
    
    ;; Transfer payment from permitted user to holder
    (match (stx-transfer? payment tx-sender current-holder)
      payment-success
        (begin
          ;; If originator is not the holder, send commission
          (if (not (is-eq originator current-holder))
              ;; Handle commission payment
              (unwrap! (process-commission-payment asset-id tx-sender payment commission-amount originator current-holder) 
                      (err error-commission-failed))
              true
          )
          
          ;; Update permit with new end block
          (map-set usage-permits
            { asset-id: asset-id, permitted-user: tx-sender }
            {
              start-block: (get start-block permit-info),
              end-block: validated-new-end-block,
              permit-category: (get permit-category permit-info),
              usage-conditions: (get usage-conditions permit-info),
              is-active: true
            }
          )
          
          (ok true)
        )
      payment-error (err error-transfer-failed)
    )
  )
)

;; Allow originators to withdraw their accumulated earnings
(define-public (withdraw-earnings)
  (let
    (
      (earnings-info (get-originator-earnings tx-sender))
      (amount (get total earnings-info))
    )
    
    ;; Check if there are earnings to withdraw
    (asserts! (> amount u0) (err error-no-earnings))
    
    ;; Reset originator earnings
    (map-set originator-earnings
      { originator: tx-sender }
      { total: u0 }
    )
    
    ;; Transfer accumulated earnings from contract to originator
    (match (as-contract (stx-transfer? amount admin-address tx-sender))
      transfer-success (ok amount)
      transfer-error (err error-no-earnings)
    )
  )
)

;; Contract initialization
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender admin-address) (err error-admin-only))
    (ok true)
  )
)