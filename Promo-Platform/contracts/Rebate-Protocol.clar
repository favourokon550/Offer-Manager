;; Voucher Discount Management System Smart Contract
;; 
;; A blockchain-based voucher management platform that enables businesses to create
;; and manage promotional discount campaigns with configurable rules including discount
;; types (percentage or fixed), expiration dates, usage limits, minimum purchase amounts,
;; user access controls, and comprehensive tracking for analytics and compliance.

;; Error constants for authorization and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-VOUCHER-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-EXPIRED (err u102))
(define-constant ERR-USAGE-LIMIT-REACHED (err u103))
(define-constant ERR-INVALID-PARAMETERS (err u104))
(define-constant ERR-VOUCHER-ALREADY-EXISTS (err u105))
(define-constant ERR-ACCESS-DENIED (err u106))
(define-constant ERR-CAMPAIGN-INACTIVE (err u107))
(define-constant ERR-MINIMUM-PURCHASE-NOT-MET (err u108))

;; Discount type identifiers
(define-constant discount-type-percentage u0)
(define-constant discount-type-fixed u1)

;; System configuration constants
(define-constant no-usage-limit u0)
(define-constant min-discount-value u0)
(define-constant max-percentage-value u100)
(define-constant max-batch-size u200)

;; Platform state variables
(define-data-var contract-owner principal tx-sender)
(define-data-var campaigns-created-count uint u0)
(define-data-var redemptions-completed-count uint u0)

;; Campaign configuration storage
(define-map voucher-campaigns
  { code: (string-ascii 32) }
  {
    discount-amount: uint,
    expires-at-block: uint,
    max-uses: uint,
    times-used: uint,
    min-purchase: uint,
    is-active: bool,
    discount-type: uint,
    started-at-block: uint,
    created-by: principal
  }
)

;; Per-user redemption tracking
(define-map user-redemptions
  { user: principal, code: (string-ascii 32) }
  { 
    redemption-count: uint,
    first-used-block: uint,
    last-used-block: uint
  }
)

;; Access control for campaigns
(define-map access-controls
  { code: (string-ascii 32), user: principal }
  { 
    has-access: bool,
    granted-at-block: uint,
    granted-by: principal
  }
)

;; Administrative action logging
(define-map audit-logs
  { log-block: uint, admin: principal }
  {
    action-type: (string-ascii 25),
    voucher-code: (string-ascii 32),
    executed-at-block: uint
  }
)

;; Check if campaign exists
(define-private (campaign-exists (code (string-ascii 32)))
  (is-some (map-get? voucher-campaigns {code: code}))
)

;; Validate discount type
(define-private (is-valid-discount-type (type-id uint))
  (or (is-eq type-id discount-type-percentage) 
      (is-eq type-id discount-type-fixed))
)

;; Validate discount amount based on type
(define-private (is-valid-discount-amount (type-id uint) (amount uint))
  (if (is-eq type-id discount-type-percentage)
    (and (<= amount max-percentage-value) 
         (> amount min-discount-value))
    (> amount min-discount-value)
  )
)

;; Validate campaign duration
(define-private (is-valid-duration (blocks uint))
  (> blocks u0)
)

;; Validate usage limit
(define-private (is-valid-usage-limit (limit uint))
  (>= limit no-usage-limit)
)

;; Validate minimum purchase amount
(define-private (is-valid-min-purchase (amount uint))
  (>= amount u0)
)

;; Validate principal address
(define-private (is-valid-principal (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Validate voucher code format
(define-private (is-valid-code (code (string-ascii 32)))
  (and (> (len code) u0) (<= (len code) u32))
)

;; Create a new voucher campaign
(define-public (create-campaign 
    (code (string-ascii 32))
    (type-id uint)
    (amount uint)
    (duration uint)
    (usage-limit uint)
    (min-purchase uint))
  (begin
    ;; Verify admin privileges
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate all input parameters
    (asserts! (is-valid-code code) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-discount-type type-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-discount-amount type-id amount) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-duration duration) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-usage-limit usage-limit) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-min-purchase min-purchase) ERR-INVALID-PARAMETERS)
    
    ;; Check for duplicate code
    (asserts! (not (campaign-exists code)) ERR-VOUCHER-ALREADY-EXISTS)
    
    ;; Calculate expiration block
    (let ((expiration (+ block-height duration)))
      
      ;; Store campaign data
      (map-set voucher-campaigns
        {code: code}
        {
          discount-amount: amount,
          expires-at-block: expiration,
          max-uses: usage-limit,
          times-used: u0,
          min-purchase: min-purchase,
          is-active: true,
          discount-type: type-id,
          started-at-block: block-height,
          created-by: tx-sender
        }
      )
      
      ;; Update campaign counter
      (var-set campaigns-created-count (+ (var-get campaigns-created-count) u1))
      
      ;; Log action
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "VOUCHER-CREATED",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
      
      (ok true)
    )
  )
)

;; Grant or revoke user access to campaign
(define-public (set-user-access 
    (code (string-ascii 32))
    (user principal)
    (grant-access bool))
  (begin
    ;; Verify admin authorization
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate inputs
    (asserts! (is-valid-principal user) ERR-INVALID-PARAMETERS)
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    ;; Update access record
    (map-set access-controls
      {code: code, user: user}
      {
        has-access: grant-access,
        granted-at-block: block-height,
        granted-by: tx-sender
      }
    )
    
    ;; Log permission change
    (map-set audit-logs
      {log-block: block-height, admin: tx-sender}
      {
        action-type: "ACCESS-MODIFIED",
        voucher-code: code,
        executed-at-block: block-height
      }
    )
    
    (ok true)
  )
)

;; Deactivate a campaign
(define-public (deactivate-campaign (code (string-ascii 32)))
  (begin
    ;; Check admin rights
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Verify campaign exists
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let ((campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND)))
      ;; Set campaign to inactive
      (map-set voucher-campaigns
        {code: code}
        (merge campaign {is-active: false})
      )
      
      ;; Log deactivation
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "VOUCHER-DEACTIVATED",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Reactivate a suspended campaign
(define-public (activate-campaign (code (string-ascii 32)))
  (begin
    ;; Verify admin privileges
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Check campaign exists
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let ((campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND)))
      ;; Activate campaign
      (map-set voucher-campaigns
        {code: code}
        (merge campaign {is-active: true})
      )
      
      ;; Log activation
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "VOUCHER-REACTIVATED",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Reset campaign usage counter
(define-public (reset-usage-count (code (string-ascii 32)))
  (begin
    ;; Verify admin access
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Confirm campaign exists
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let ((campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND)))
      ;; Reset counter
      (map-set voucher-campaigns
        {code: code}
        (merge campaign {times-used: u0})
      )
      
      ;; Log reset
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "COUNTER-RESET",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Extend campaign expiration
(define-public (extend-expiration (code (string-ascii 32)) (additional-blocks uint))
  (begin
    ;; Check admin authorization
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate extension amount
    (asserts! (> additional-blocks u0) ERR-INVALID-PARAMETERS)
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let ((campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND)))
      ;; Update expiration
      (map-set voucher-campaigns
        {code: code}
        (merge campaign {expires-at-block: (+ (get expires-at-block campaign) additional-blocks)})
      )
      
      ;; Log extension
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "EXPIRATION-EXTENDED",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Update minimum purchase requirement
(define-public (update-min-purchase (code (string-ascii 32)) (new-amount uint))
  (begin
    ;; Verify admin rights
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate new amount
    (asserts! (is-valid-min-purchase new-amount) ERR-INVALID-PARAMETERS)
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let ((campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND)))
      ;; Update minimum
      (map-set voucher-campaigns
        {code: code}
        (merge campaign {min-purchase: new-amount})
      )
      
      ;; Log update
      (map-set audit-logs
        {log-block: block-height, admin: tx-sender}
        {
          action-type: "MIN-PURCHASE-UPDATED",
          voucher-code: code,
          executed-at-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    ;; Verify current owner
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate new owner address
    (asserts! (is-valid-principal new-owner) ERR-INVALID-PARAMETERS)
    
    ;; Update owner
    (var-set contract-owner new-owner)
    
    ;; Log transfer
    (map-set audit-logs
      {log-block: block-height, admin: tx-sender}
      {
        action-type: "OWNERSHIP-TRANSFERRED",
        voucher-code: "",
        executed-at-block: block-height
      }
    )
    
    (ok true)
  )
)

;; Redeem voucher and calculate discount
(define-public (redeem-voucher (code (string-ascii 32)) (purchase-amount uint))
  (begin
    ;; Validate purchase amount
    (asserts! (> purchase-amount u0) ERR-INVALID-PARAMETERS)
    (asserts! (campaign-exists code) ERR-VOUCHER-NOT-FOUND)
    
    (let (
      (campaign (unwrap! (map-get? voucher-campaigns {code: code}) ERR-VOUCHER-NOT-FOUND))
      (discount-type (get discount-type campaign))
      (discount-value (get discount-amount campaign))
      (expiration (get expires-at-block campaign))
      (max-uses (get max-uses campaign))
      (used-count (get times-used campaign))
      (min-purchase (get min-purchase campaign))
      (active (get is-active campaign))
      (user-history (default-to 
        {redemption-count: u0, first-used-block: u0, last-used-block: u0} 
        (map-get? user-redemptions {user: tx-sender, code: code})))
      (user-count (get redemption-count user-history))
    )
      (begin
        ;; Check campaign status
        (asserts! active ERR-CAMPAIGN-INACTIVE)
        (asserts! (< block-height expiration) ERR-CAMPAIGN-EXPIRED)
        (asserts! (or (is-eq max-uses no-usage-limit) 
                     (< used-count max-uses)) ERR-USAGE-LIMIT-REACHED)
        (asserts! (>= purchase-amount min-purchase) ERR-MINIMUM-PURCHASE-NOT-MET)
        
        ;; Verify user access if restricted
        (let ((access-record (map-get? access-controls {code: code, user: tx-sender})))
          (if (is-some access-record)
            (asserts! (get has-access (default-to {has-access: false, granted-at-block: u0, granted-by: tx-sender} access-record)) ERR-ACCESS-DENIED)
            true
          )
        )
        
        ;; Calculate discount
        (let ((discount-amount 
          (if (is-eq discount-type discount-type-percentage)
            ;; Percentage discount
            (/ (* purchase-amount discount-value) u100)
            ;; Fixed discount (capped at purchase amount)
            (if (> discount-value purchase-amount) 
                purchase-amount 
                discount-value)
          )))
          
          ;; Update campaign usage
          (map-set voucher-campaigns
            {code: code}
            (merge campaign {times-used: (+ used-count u1)})
          )
          
          ;; Update user history
          (map-set user-redemptions
            {user: tx-sender, code: code}
            {
              redemption-count: (+ user-count u1),
              first-used-block: (if (is-eq user-count u0) block-height (get first-used-block user-history)),
              last-used-block: block-height
            }
          )
          
          ;; Update global counter
          (var-set redemptions-completed-count (+ (var-get redemptions-completed-count) u1))
          
          ;; Return discount amount
          (ok discount-amount)
        )
      )
    )
  )
)

;; Get campaign details and statistics
(define-read-only (get-campaign-info (code (string-ascii 32)))
  (match (map-get? voucher-campaigns {code: code})
    campaign 
    (ok {
      code: code,
      discount-type: (get discount-type campaign),
      discount-amount: (get discount-amount campaign),
      expires-at-block: (get expires-at-block campaign),
      max-uses: (get max-uses campaign),
      times-used: (get times-used campaign),
      min-purchase: (get min-purchase campaign),
      is-active: (get is-active campaign),
      started-at-block: (get started-at-block campaign),
      created-by: (get created-by campaign),
      blocks-until-expiry: (- (get expires-at-block campaign) block-height),
      usage-percentage: (if (is-eq (get max-uses campaign) no-usage-limit)
                          u0
                          (/ (* (get times-used campaign) u100) (get max-uses campaign)))
    })
    ERR-VOUCHER-NOT-FOUND
  )
)

;; Check if user can redeem voucher
(define-read-only (check-eligibility (code (string-ascii 32)) (user principal) (purchase-amount uint))
  (begin
    ;; Validate user address
    (asserts! (is-valid-principal user) ERR-INVALID-PARAMETERS)
    
    ;; Get eligibility status
    (match (map-get? voucher-campaigns {code: code})
      campaign 
      (let (
        (active (get is-active campaign))
        (expiration (get expires-at-block campaign))
        (max-uses (get max-uses campaign))
        (used-count (get times-used campaign))
        (min-purchase (get min-purchase campaign))
        (user-history (default-to 
          {redemption-count: u0, first-used-block: u0, last-used-block: u0} 
          (map-get? user-redemptions {user: user, code: code})))
        (access-record (map-get? access-controls {code: code, user: user}))
      )
        ;; Return eligibility details
        (ok {
          is-eligible: (and 
            active
            (< block-height expiration)
            (or (is-eq max-uses no-usage-limit) (< used-count max-uses))
            (>= purchase-amount min-purchase)
            (if (is-some access-record)
              (get has-access (default-to {has-access: false, granted-at-block: u0, granted-by: tx-sender} access-record))
              true
            )
          ),
          is-active: active,
          is-expired: (>= block-height expiration),
          limit-reached: (and (> max-uses no-usage-limit) (>= used-count max-uses)),
          meets-minimum: (>= purchase-amount min-purchase),
          has-access: (if (is-some access-record)
                        (get has-access (default-to {has-access: false, granted-at-block: u0, granted-by: tx-sender} access-record))
                        true),
          user-redemptions: (get redemption-count user-history)
        })
      )
      (ok {
        is-eligible: false,
        is-active: false,
        is-expired: true,
        limit-reached: true,
        meets-minimum: false,
        has-access: false,
        user-redemptions: u0
      })
    )
  )
)

;; Get user's redemption history for a campaign
(define-read-only (get-user-history (code (string-ascii 32)) (user principal))
  (begin
    ;; Validate user address
    (asserts! (is-valid-principal user) ERR-INVALID-PARAMETERS)
    
    ;; Return user's history
    (ok (default-to 
          {redemption-count: u0, first-used-block: u0, last-used-block: u0}
          (map-get? user-redemptions {user: user, code: code})
        ))
  )
)

;; Preview discount without redeeming
(define-read-only (preview-discount (code (string-ascii 32)) (purchase-amount uint))
  (begin
    ;; Validate amount
    (asserts! (> purchase-amount u0) ERR-INVALID-PARAMETERS)
    
    ;; Calculate preview
    (match (map-get? voucher-campaigns {code: code})
      campaign
      (let (
        (discount-type (get discount-type campaign))
        (discount-value (get discount-amount campaign))
        (min-purchase (get min-purchase campaign))
      )
        (ok {
          discount-amount: (if (is-eq discount-type discount-type-percentage)
                            ;; Percentage calculation
                            (/ (* purchase-amount discount-value) u100)
                            ;; Fixed calculation
                            (if (> discount-value purchase-amount) 
                                purchase-amount 
                                discount-value)),
          final-price: (- purchase-amount 
                        (if (is-eq discount-type discount-type-percentage)
                          (/ (* purchase-amount discount-value) u100)
                          (if (> discount-value purchase-amount) 
                              purchase-amount 
                              discount-value))),
          meets-minimum: (>= purchase-amount min-purchase),
          effective-rate: (if (is-eq discount-type discount-type-percentage)
                                 discount-value
                                 (/ (* (if (> discount-value purchase-amount) 
                                           purchase-amount 
                                           discount-value) u100) purchase-amount))
        })
      )
      ERR-VOUCHER-NOT-FOUND
    )
  )
)

;; Get platform-wide statistics
(define-read-only (get-platform-stats)
  (ok {
    owner: (var-get contract-owner),
    total-campaigns: (var-get campaigns-created-count),
    total-redemptions: (var-get redemptions-completed-count),
    current-block: block-height
  })
)

;; Get audit log entry
(define-read-only (get-audit-log (log-block uint) (admin principal))
  (ok (map-get? audit-logs {log-block: log-block, admin: admin}))
)