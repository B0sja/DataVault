;; DataVault - Secure data contribution and monetization platform
(define-data-var vault-administrator principal tx-sender)
(define-data-var total-data-contributions uint u0)
(define-data-var monetization-rate uint u50) ;; rate per data unit
(define-data-var last-data-audit uint u0)

(define-map contributor-data principal uint)
(define-map data-categories principal (string-utf8 64))
(define-map approved-categories (string-utf8 64) bool)

;; Error codes
(define-constant err-unauthorized-admin (err u9200))
(define-constant err-admin-already-set (err u9201))
(define-constant err-invalid-data-units (err u9202))
(define-constant err-no-monetization-available (err u9203))
(define-constant err-no-data-contributions (err u9204))
(define-constant err-invalid-category (err u9205))
(define-constant err-category-not-approved (err u9206))

;; Verify vault administrator authorization
(define-private (is-vault-admin (caller principal))
  (begin
    (asserts! (is-eq caller (var-get vault-administrator)) err-unauthorized-admin)
    (ok true)))

;; Initialize data vault network
(define-public (initialize-data-vault (administrator principal))
  (begin
    (asserts! (is-none (map-get? contributor-data administrator)) err-admin-already-set)
    (var-set vault-administrator administrator)
    (ok "DataVault monetization platform initialized")))

;; Approve data category for contributions
(define-public (approve-data-category (category (string-utf8 64)))
  (begin
    (try! (is-vault-admin tx-sender))
    (asserts! (> (len category) u0) err-invalid-category)
    (map-set approved-categories category true)
    (ok "Data category approved for vault")))

;; Submit data contribution
(define-public (submit-data-contribution (data-units uint) (category (string-utf8 64)))
  (begin
    (asserts! (> data-units u0) err-invalid-data-units)
    (asserts! (default-to false (map-get? approved-categories category)) err-category-not-approved)
    
    (let ((current-data (default-to u0 (map-get? contributor-data tx-sender))))
      (map-set contributor-data tx-sender (+ current-data data-units))
      (map-set data-categories tx-sender category)
      (var-set total-data-contributions (+ (var-get total-data-contributions) data-units))
      (ok (+ current-data data-units)))))

;; Execute data audit round
(define-public (execute-data-audit)
  (begin
    (try! (is-vault-admin tx-sender))
    (let ((current-audit (+ (var-get last-data-audit) u1))
          (total-data (var-get total-data-contributions)))
      (asserts! (> total-data (var-get last-data-audit)) err-no-monetization-available)
      
      (let ((monetization-pool (* (var-get monetization-rate) total-data)))
        (var-set last-data-audit current-audit)
        (ok monetization-pool)))))

;; Claim data monetization rewards
(define-public (claim-data-rewards)
  (begin
    (let ((contributed-data (default-to u0 (map-get? contributor-data tx-sender))))
      (asserts! (> contributed-data u0) err-no-data-contributions)
      
      (let ((total-data (var-get total-data-contributions))
            (base-monetization (* (var-get monetization-rate) contributed-data))
            (contribution-ratio (/ (* contributed-data u100000) total-data)))
        
        (let ((final-monetization (/ (* contribution-ratio base-monetization) u100000)))
          (map-delete contributor-data tx-sender)
          (map-delete data-categories tx-sender)
          (var-set total-data-contributions (- (var-get total-data-contributions) contributed-data))
          (ok (+ contributed-data final-monetization)))))))

;; Read-only functions
(define-read-only (get-contributor-data (contributor principal))
  (default-to u0 (map-get? contributor-data contributor)))

(define-read-only (get-data-category (contributor principal))
  (map-get? data-categories contributor))

(define-read-only (get-total-data-contributions)
  (var-get total-data-contributions))

(define-read-only (is-category-approved (category (string-utf8 64)))
  (default-to false (map-get? approved-categories category)))