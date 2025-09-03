;; VaultKeeper Smart Contract
;; A comprehensive digital treasure vault management system for Stacks blockchain

;; Contract administrator
(define-constant contract-admin tx-sender)

;; Error codes
(define-constant err-admin-only (err u200))
(define-constant err-treasure-not-found (err u201))
(define-constant err-access-denied (err u202))
(define-constant err-insufficient-funds (err u203))
(define-constant err-invalid-value (err u204))
(define-constant err-duplicate-entry (err u205))
(define-constant err-keeper-inactive (err u206))
(define-constant err-lockdown-active (err u207))
(define-constant err-invalid-keeper (err u208))

;; Treasure keeper structure
(define-map treasure-keepers
  { keeper-id: uint }
  {
    vault-owner: principal,
    keeper-address: principal,
    is-operational: bool,
    established-time: uint,
    last-check: uint,
    security-tier: uint
  }
)

;; Secured treasures mapping
(define-map secured-treasures
  { treasure-id: uint }
  {
    vault-owner: principal,
    keeper-id: uint,
    treasure-category: (string-ascii 50),
    treasure-worth: uint,
    vault-start: uint,
    is-secured: bool
  }
)

;; Keeper authorities
(define-map keeper-authorities
  { keeper-id: uint, authority-type: (string-ascii 20) }
  { authorized: bool, authorized-at: uint }
)

;; Backup custodians
(define-map backup-custodians
  { vault-owner: principal, custodian-id: uint }
  { custodian-address: principal, custodian-role: (string-ascii 20) }
)

;; Vault chronicles
(define-map vault-chronicles
  { chronicle-id: uint }
  {
    activity-type: (string-ascii 50),
    initiated-by: principal,
    recorded-at: uint,
    keeper-id: (optional uint),
    chronicle-note: (string-ascii 200)
  }
)

;; Data variables
(define-data-var keeper-sequence uint u0)
(define-data-var treasure-sequence uint u0)
(define-data-var chronicle-sequence uint u0)
(define-data-var vault-suspended bool false)
(define-data-var crisis-mode bool false)
(define-data-var lockdown-duration uint u144) ;; ~24 hours in blocks

;; Contract treasury for operations
(define-data-var contract-treasury uint u0)

;; Read-only functions

;; Get keeper details
(define-read-only (get-treasure-keeper (keeper-id uint))
  (map-get? treasure-keepers { keeper-id: keeper-id })
)

;; Get secured treasure details
(define-read-only (get-secured-treasure (treasure-id uint))
  (map-get? secured-treasures { treasure-id: treasure-id })
)

;; Check if keeper has specific authority
(define-read-only (has-authority (keeper-id uint) (authority-type (string-ascii 20)))
  (match (map-get? keeper-authorities { keeper-id: keeper-id, authority-type: authority-type })
    entry (get authorized entry)
    false
  )
)

;; Get vault status
(define-read-only (get-vault-status)
  {
    suspended: (var-get vault-suspended),
    crisis-mode: (var-get crisis-mode),
    total-keepers: (var-get keeper-sequence),
    total-treasures: (var-get treasure-sequence),
    treasury-balance: (var-get contract-treasury)
  }
)

;; Get vault chronicle
(define-read-only (get-vault-chronicle (chronicle-id uint))
  (map-get? vault-chronicles { chronicle-id: chronicle-id })
)

;; Check if address is contract administrator
(define-read-only (is-contract-admin (address principal))
  (is-eq address contract-admin)
)

;; Private functions

;; Record vault activity
(define-private (record-vault-activity 
  (activity-type (string-ascii 50)) 
  (initiated-by principal) 
  (keeper-id (optional uint)) 
  (chronicle-note (string-ascii 200))
)
  (let
    (
      (current-chronicle-id (+ (var-get chronicle-sequence) u1))
    )
    (map-set vault-chronicles
      { chronicle-id: current-chronicle-id }
      {
        activity-type: activity-type,
        initiated-by: initiated-by,
        recorded-at: stacks-block-height,
        keeper-id: keeper-id,
        chronicle-note: chronicle-note
      }
    )
    (var-set chronicle-sequence current-chronicle-id)
    (ok current-chronicle-id)
  )
)

;; Validate keeper exists and is operational
(define-private (validate-treasure-keeper (keeper-id uint))
  (match (map-get? treasure-keepers { keeper-id: keeper-id })
    keeper-data
      (if (get is-operational keeper-data)
        (ok true)
        err-keeper-inactive
      )
    err-treasure-not-found
  )
)

;; Public functions

;; Establish a new treasure keeper
(define-public (establish-keeper (keeper-address principal) (security-tier uint))
  (let
    (
      (new-keeper-id (+ (var-get keeper-sequence) u1))
    )
    (asserts! (not (var-get vault-suspended)) err-access-denied)
    (asserts! (> security-tier u0) err-invalid-value)
    (asserts! (<= security-tier u5) err-invalid-value)
    
    (map-set treasure-keepers
      { keeper-id: new-keeper-id }
      {
        vault-owner: tx-sender,
        keeper-address: keeper-address,
        is-operational: true,
        established-time: stacks-block-height,
        last-check: stacks-block-height,
        security-tier: security-tier
      }
    )
    
    ;; Grant basic authorities
    (map-set keeper-authorities
      { keeper-id: new-keeper-id, authority-type: "inspect" }
      { authorized: true, authorized-at: stacks-block-height }
    )
    
    (var-set keeper-sequence new-keeper-id)
    
    ;; Record the activity
    (unwrap-panic (record-vault-activity 
      "keeper-established" 
      tx-sender 
      (some new-keeper-id) 
      "New treasure keeper established"
    ))
    
    (ok new-keeper-id)
  )
)

;; Toggle keeper operational status
(define-public (toggle-keeper-operations (keeper-id uint))
  (match (map-get? treasure-keepers { keeper-id: keeper-id })
    keeper-data
      (begin
        (asserts! (is-eq tx-sender (get vault-owner keeper-data)) err-access-denied)
        (asserts! (not (var-get vault-suspended)) err-access-denied)
        
        (map-set treasure-keepers
          { keeper-id: keeper-id }
          (merge keeper-data { 
            is-operational: (not (get is-operational keeper-data)),
            last-check: stacks-block-height
          })
        )
        
        (unwrap-panic (record-vault-activity 
          "keeper-status-changed" 
          tx-sender 
          (some keeper-id) 
          "Keeper operational status modified"
        ))
        
        (ok true)
      )
    err-treasure-not-found
  )
)

;; Secure a treasure
(define-public (secure-treasure 
  (keeper-id uint) 
  (treasure-category (string-ascii 50)) 
  (treasure-worth uint)
)
  (let
    (
      (new-treasure-id (+ (var-get treasure-sequence) u1))
    )
    (asserts! (not (var-get vault-suspended)) err-access-denied)
    (asserts! (> treasure-worth u0) err-invalid-value)
    (try! (validate-treasure-keeper keeper-id))
    
    (match (map-get? treasure-keepers { keeper-id: keeper-id })
      keeper-data
        (begin
          (asserts! (is-eq tx-sender (get vault-owner keeper-data)) err-access-denied)
          
          (map-set secured-treasures
            { treasure-id: new-treasure-id }
            {
              vault-owner: tx-sender,
              keeper-id: keeper-id,
              treasure-category: treasure-category,
              treasure-worth: treasure-worth,
              vault-start: stacks-block-height,
              is-secured: false
            }
          )
          
          (var-set treasure-sequence new-treasure-id)
          
          (unwrap-panic (record-vault-activity 
            "treasure-secured" 
            tx-sender 
            (some keeper-id) 
            "Treasure added to vault protection"
          ))
          
          (ok new-treasure-id)
        )
      err-treasure-not-found
    )
  )
)

;; Toggle treasure security status
(define-public (toggle-treasure-security (treasure-id uint))
  (match (map-get? secured-treasures { treasure-id: treasure-id })
    treasure-data
      (let
        (
          (keeper-id (get keeper-id treasure-data))
        )
        (match (map-get? treasure-keepers { keeper-id: keeper-id })
          keeper-data
            (begin
              (asserts! (not (var-get vault-suspended)) err-access-denied)
              (asserts! 
                (or 
                  (is-eq tx-sender (get vault-owner treasure-data))
                  (is-eq tx-sender (get keeper-address keeper-data))
                ) 
                err-access-denied
              )
              
              (map-set secured-treasures
                { treasure-id: treasure-id }
                (merge treasure-data { is-secured: (not (get is-secured treasure-data)) })
              )
              
              (unwrap-panic (record-vault-activity 
                "treasure-security-toggled" 
                tx-sender 
                (some keeper-id) 
                "Treasure security status modified"
              ))
              
              (ok true)
            )
          err-treasure-not-found
        )
      )
    err-treasure-not-found
  )
)

;; Grant authority to keeper
(define-public (grant-keeper-authority 
  (keeper-id uint) 
  (authority-type (string-ascii 20))
)
  (match (map-get? treasure-keepers { keeper-id: keeper-id })
    keeper-data
      (begin
        (asserts! (is-eq tx-sender (get vault-owner keeper-data)) err-access-denied)
        (asserts! (not (var-get vault-suspended)) err-access-denied)
        
        (map-set keeper-authorities
          { keeper-id: keeper-id, authority-type: authority-type }
          { authorized: true, authorized-at: stacks-block-height }
        )
        
        (unwrap-panic (record-vault-activity 
          "authority-granted" 
          tx-sender 
          (some keeper-id) 
          "Authority granted to treasure keeper"
        ))
        
        (ok true)
      )
    err-treasure-not-found
  )
)

;; Revoke authority from keeper
(define-public (revoke-keeper-authority 
  (keeper-id uint) 
  (authority-type (string-ascii 20))
)
  (match (map-get? treasure-keepers { keeper-id: keeper-id })
    keeper-data
      (begin
        (asserts! (is-eq tx-sender (get vault-owner keeper-data)) err-access-denied)
        (asserts! (not (var-get vault-suspended)) err-access-denied)
        
        (map-set keeper-authorities
          { keeper-id: keeper-id, authority-type: authority-type }
          { authorized: false, authorized-at: stacks-block-height }
        )
        
        (unwrap-panic (record-vault-activity 
          "authority-revoked" 
          tx-sender 
          (some keeper-id) 
          "Authority revoked from keeper"
        ))
        
        (ok true)
      )
    err-treasure-not-found
  )
)

;; Add backup custodian
(define-public (add-backup-custodian 
  (custodian-id uint) 
  (custodian-address principal) 
  (custodian-role (string-ascii 20))
)
  (begin
    (asserts! (not (var-get vault-suspended)) err-access-denied)
    
    (map-set backup-custodians
      { vault-owner: tx-sender, custodian-id: custodian-id }
      { custodian-address: custodian-address, custodian-role: custodian-role }
    )
    
    (unwrap-panic (record-vault-activity 
      "custodian-added" 
      tx-sender 
      none 
      "Backup custodian registered"
    ))
    
    (ok true)
  )
)

;; Activate crisis mode (admin only)
(define-public (activate-crisis-mode)
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (var-set crisis-mode true)
    
    (unwrap-panic (record-vault-activity 
      "crisis-activated" 
      tx-sender 
      none 
      "Crisis mode has been activated"
    ))
    
    (ok true)
  )
)

;; Deactivate crisis mode (admin only)
(define-public (deactivate-crisis-mode)
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (asserts! (var-get crisis-mode) err-treasure-not-found)
    (var-set crisis-mode false)
    
    (unwrap-panic (record-vault-activity 
      "crisis-deactivated" 
      tx-sender 
      none 
      "Crisis mode has been deactivated"
    ))
    
    (ok true)
  )
)

;; Toggle vault suspension (admin only)
(define-public (toggle-vault-suspension)
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (var-set vault-suspended (not (var-get vault-suspended)))
    
    (unwrap-panic (record-vault-activity 
      "vault-suspension-toggled" 
      tx-sender 
      none 
      "Vault suspension status changed"
    ))
    
    (ok true)
  )
)

;; Update lockdown duration (admin only)
(define-public (update-lockdown-duration (new-duration uint))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (asserts! (> new-duration u0) err-invalid-value)
    (var-set lockdown-duration new-duration)
    
    (unwrap-panic (record-vault-activity 
      "lockdown-duration-updated" 
      tx-sender 
      none 
      "Lockdown duration has been updated"
    ))
    
    (ok true)
  )
)

;; Keeper status ping - confirms keeper is still operational
(define-public (keeper-status-ping (keeper-id uint))
  (match (map-get? treasure-keepers { keeper-id: keeper-id })
    keeper-data
      (begin
        (asserts! (is-eq tx-sender (get keeper-address keeper-data)) err-access-denied)
        (asserts! (get is-operational keeper-data) err-keeper-inactive)
        
        (map-set treasure-keepers
          { keeper-id: keeper-id }
          (merge keeper-data { last-check: stacks-block-height })
        )
        
        (ok true)
      )
    err-treasure-not-found
  )
)