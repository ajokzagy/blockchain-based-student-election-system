;; Voter Registration Contract
;; Register eligible student voters securely

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-REGISTERED (err u102))
(define-constant ERR-REGISTRATION-CLOSED (err u103))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-NOT-ELIGIBLE (err u106))

;; Data Variables
(define-data-var registration-open bool true)
(define-data-var total-registered uint u0)
(define-data-var total-voted uint u0)
(define-data-var admin principal tx-sender)

;; Registration status codes
(define-constant STATUS-PENDING u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)

;; Data Maps
(define-map voters
  { voter-address: principal }
  {
    student-id: (string-ascii 64),
    registration-time: uint,
    is-eligible: bool,
    has-voted: bool,
    status: uint,
    approved-by: (optional principal),
    registration-hash: (buff 32)
  }
)

(define-map student-id-registry
  { student-id: (string-ascii 64) }
  { voter-address: principal, is-used: bool }
)

(define-map voter-index
  { index: uint }
  { voter-address: principal }
)

(define-map eligible-voters
  { voter-address: principal }
  { eligible: bool }
)

(define-map voting-tokens
  { voter-address: principal }
  {
    token-hash: (buff 32),
    issued-time: uint,
    is-valid: bool,
    used: bool
  }
)

;; Private Functions

(define-private (is-admin)
  (is-eq tx-sender (var-get admin))
)

(define-private (is-valid-status (status uint))
  (or 
    (is-eq status STATUS-PENDING)
    (or (is-eq status STATUS-APPROVED)
      (is-eq status STATUS-REJECTED))
  )
)

;; Public Functions

;; Register a new voter
(define-public (register-voter (student-id (string-ascii 64)) (registration-hash (buff 32)))
  (let
    (
      (voter-address tx-sender)
      (current-time stacks-block-height)
    )
    ;; Check if registration is open
    (asserts! (var-get registration-open) ERR-REGISTRATION-CLOSED)
    
    ;; Validate inputs
    (asserts! (> (len student-id) u0) ERR-INVALID-INPUT)
    (asserts! (is-eq (len registration-hash) u32) ERR-INVALID-INPUT)
    
    ;; Check if already registered
    (asserts! (is-none (map-get? voters { voter-address: voter-address })) ERR-ALREADY-REGISTERED)
    
    ;; Check if student ID is already used
    (asserts! (is-none (map-get? student-id-registry { student-id: student-id })) ERR-ALREADY-REGISTERED)
    
    ;; Register voter
    (map-set voters
      { voter-address: voter-address }
      {
        student-id: student-id,
        registration-time: current-time,
        is-eligible: false,
        has-voted: false,
        status: STATUS-PENDING,
        approved-by: none,
        registration-hash: registration-hash
      }
    )
    
    ;; Register student ID
    (map-set student-id-registry
      { student-id: student-id }
      { voter-address: voter-address, is-used: true }
    )
    
    ;; Add to voter index
    (let ((index (var-get total-registered)))
      (map-set voter-index
        { index: index }
        { voter-address: voter-address }
      )
    )
    
    ;; Increment counter
    (var-set total-registered (+ (var-get total-registered) u1))
    
    (ok true)
  )
)

;; Approve voter registration (admin only)
(define-public (approve-voter (voter-address principal))
  (let
    (
      (voter (unwrap! (map-get? voters { voter-address: voter-address }) ERR-NOT-REGISTERED))
    )
    ;; Check admin authorization
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    
    ;; Update voter status
    (map-set voters
      { voter-address: voter-address }
      (merge voter {
        is-eligible: true,
        status: STATUS-APPROVED,
        approved-by: (some tx-sender)
      })
    )
    
    ;; Add to eligible voters
    (map-set eligible-voters
      { voter-address: voter-address }
      { eligible: true }
    )
    
    (ok true)
  )
)

;; Reject voter registration (admin only)
(define-public (reject-voter (voter-address principal))
  (let
    (
      (voter (unwrap! (map-get? voters { voter-address: voter-address }) ERR-NOT-REGISTERED))
    )
    ;; Check admin authorization
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    
    ;; Update voter status
    (map-set voters
      { voter-address: voter-address }
      (merge voter {
        status: STATUS-REJECTED,
        approved-by: (some tx-sender)
      })
    )
    
    (ok true)
  )
)

;; Issue voting token to eligible voter
(define-public (issue-voting-token (voter-address principal) (token-hash (buff 32)))
  (let
    (
      (voter (unwrap! (map-get? voters { voter-address: voter-address }) ERR-NOT-REGISTERED))
    )
    ;; Check admin authorization
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    
    ;; Check voter is eligible
    (asserts! (get is-eligible voter) ERR-NOT-ELIGIBLE)
    
    ;; Validate token hash
    (asserts! (is-eq (len token-hash) u32) ERR-INVALID-INPUT)
    
    ;; Issue token
    (map-set voting-tokens
      { voter-address: voter-address }
      {
        token-hash: token-hash,
        issued-time: stacks-block-height,
        is-valid: true,
        used: false
      }
    )
    
    (ok true)
  )
)

;; Mark voter as voted
(define-public (mark-as-voted (voter-address principal))
  (let
    (
      (voter (unwrap! (map-get? voters { voter-address: voter-address }) ERR-NOT-REGISTERED))
      (token (unwrap! (map-get? voting-tokens { voter-address: voter-address }) ERR-NOT-ELIGIBLE))
    )
    ;; Check voter hasn't already voted
    (asserts! (not (get has-voted voter)) ERR-ALREADY-VOTED)
    
    ;; Check token is valid and unused
    (asserts! (get is-valid token) ERR-NOT-ELIGIBLE)
    (asserts! (not (get used token)) ERR-ALREADY-VOTED)
    
    ;; Update voter status
    (map-set voters
      { voter-address: voter-address }
      (merge voter { has-voted: true })
    )
    
    ;; Mark token as used
    (map-set voting-tokens
      { voter-address: voter-address }
      (merge token { used: true })
    )
    
    ;; Increment vote counter
    (var-set total-voted (+ (var-get total-voted) u1))
    
    (ok true)
  )
)

;; Read-only functions

;; Check if voter is registered
(define-read-only (is-registered (voter-address principal))
  (ok (is-some (map-get? voters { voter-address: voter-address })))
)

;; Check if voter is eligible
(define-read-only (is-eligible (voter-address principal))
  (match (map-get? voters { voter-address: voter-address })
    voter (ok (get is-eligible voter))
    (ok false)
  )
)

;; Check if voter has voted
(define-read-only (has-voted (voter-address principal))
  (match (map-get? voters { voter-address: voter-address })
    voter (ok (get has-voted voter))
    (ok false)
  )
)

;; Get voter information
(define-read-only (get-voter (voter-address principal))
  (ok (map-get? voters { voter-address: voter-address }))
)

;; Get voting token info
(define-read-only (get-voting-token (voter-address principal))
  (ok (map-get? voting-tokens { voter-address: voter-address }))
)

;; Get total registered voters
(define-read-only (get-total-registered)
  (ok (var-get total-registered))
)

;; Get total voted
(define-read-only (get-total-voted)
  (ok (var-get total-voted))
)

;; Check if registration is open
(define-read-only (is-registration-open)
  (ok (var-get registration-open))
)

;; Get voter by index
(define-read-only (get-voter-by-index (index uint))
  (match (map-get? voter-index { index: index })
    entry (ok (some (get voter-address entry)))
    (ok none)
  )
)

;; Get voter turnout percentage
(define-read-only (get-turnout-percentage)
  (let
    (
      (registered (var-get total-registered))
      (voted (var-get total-voted))
    )
    (if (is-eq registered u0)
      (ok u0)
      (ok (/ (* voted u100) registered))
    )
  )
)

;; Admin functions

;; Toggle registration status
(define-public (toggle-registration)
  (begin
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    (var-set registration-open (not (var-get registration-open)))
    (ok (var-get registration-open))
  )
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    (var-set admin new-admin)
    (ok true)
  )
)

;; Get admin address
(define-read-only (get-admin)
  (ok (var-get admin))
)

;; title: voter-registration-contract
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

