;; Vote Tally Contract
;; Collect and transparently tally votes on-chain

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ELECTION-NOT-FOUND (err u201))
(define-constant ERR-ELECTION-CLOSED (err u202))
(define-constant ERR-ALREADY-VOTED (err u203))
(define-constant ERR-INVALID-CANDIDATE (err u204))
(define-constant ERR-ELECTION-NOT-STARTED (err u205))
(define-constant ERR-INVALID-INPUT (err u206))
(define-constant ERR-CANDIDATE-EXISTS (err u207))

;; Data Variables
(define-data-var election-counter uint u0)
(define-data-var admin principal tx-sender)

;; Election status codes
(define-constant STATUS-PENDING u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-CLOSED u3)
(define-constant STATUS-FINALIZED u4)

;; Data Maps
(define-map elections
  { election-id: uint }
  {
    title: (string-utf8 256),
    description: (string-utf8 1024),
    start-time: uint,
    end-time: uint,
    status: uint,
    total-votes: uint,
    created-by: principal,
    finalized-at: (optional uint)
  }
)

(define-map candidates
  { election-id: uint, candidate-id: uint }
  {
    name: (string-utf8 128),
    description: (string-utf8 512),
    vote-count: uint,
    is-active: bool
  }
)

(define-map election-candidate-count
  { election-id: uint }
  { count: uint }
)

(define-map votes
  { election-id: uint, voter: principal }
  {
    candidate-id: uint,
    vote-time: uint,
    vote-hash: (buff 32)
  }
)

(define-map voter-participated
  { election-id: uint, voter: principal }
  { has-voted: bool }
)

(define-map election-results
  { election-id: uint }
  {
    winner-id: (optional uint),
    total-votes: uint,
    finalized: bool,
    finalization-time: uint
  }
)

(define-map candidate-rankings
  { election-id: uint, rank: uint }
  {
    candidate-id: uint,
    votes: uint
  }
)

;; Private Functions

(define-private (is-admin)
  (is-eq tx-sender (var-get admin))
)

(define-private (is-election-active (election-id uint))
  (match (map-get? elections { election-id: election-id })
    election
    (let
      (
        (current-time stacks-block-height)
        (status (get status election))
      )
      (and
        (is-eq status STATUS-ACTIVE)
        (>= current-time (get start-time election))
        (<= current-time (get end-time election))
      )
    )
    false
  )
)

(define-private (get-candidate-count (election-id uint))
  (default-to u0
    (get count (map-get? election-candidate-count { election-id: election-id }))
  )
)

;; Public Functions

;; Create a new election
(define-public (create-election
  (title (string-utf8 256))
  (description (string-utf8 1024))
  (start-time uint)
  (end-time uint)
)
  (let
    (
      (election-id (+ (var-get election-counter) u1))
      (current-time stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (> end-time start-time) ERR-INVALID-INPUT)
    (asserts! (>= start-time current-time) ERR-INVALID-INPUT)
    
    ;; Create election
    (map-set elections
      { election-id: election-id }
      {
        title: title,
        description: description,
        start-time: start-time,
        end-time: end-time,
        status: STATUS-PENDING,
        total-votes: u0,
        created-by: tx-sender,
        finalized-at: none
      }
    )
    
    ;; Initialize candidate count
    (map-set election-candidate-count
      { election-id: election-id }
      { count: u0 }
    )
    
    ;; Increment counter
    (var-set election-counter election-id)
    
    (ok election-id)
  )
)

;; Add candidate to election
(define-public (add-candidate
  (election-id uint)
  (name (string-utf8 128))
  (description (string-utf8 512))
)
  (let
    (
      (election (unwrap! (map-get? elections { election-id: election-id }) ERR-ELECTION-NOT-FOUND))
      (candidate-id (get-candidate-count election-id))
    )
    ;; Check authorization
    (asserts! (or (is-admin) (is-eq tx-sender (get created-by election))) ERR-NOT-AUTHORIZED)
    
    ;; Check election is not active or closed
    (asserts! (is-eq (get status election) STATUS-PENDING) ERR-ELECTION-CLOSED)
    
    ;; Validate inputs
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    
    ;; Add candidate
    (map-set candidates
      { election-id: election-id, candidate-id: candidate-id }
      {
        name: name,
        description: description,
        vote-count: u0,
        is-active: true
      }
    )
    
    ;; Update candidate count
    (map-set election-candidate-count
      { election-id: election-id }
      { count: (+ candidate-id u1) }
    )
    
    (ok candidate-id)
  )
)

;; Start election
(define-public (start-election (election-id uint))
  (let
    (
      (election (unwrap! (map-get? elections { election-id: election-id }) ERR-ELECTION-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (or (is-admin) (is-eq tx-sender (get created-by election))) ERR-NOT-AUTHORIZED)
    
    ;; Check election is pending
    (asserts! (is-eq (get status election) STATUS-PENDING) ERR-ELECTION-CLOSED)
    
    ;; Update election status
    (map-set elections
      { election-id: election-id }
      (merge election { status: STATUS-ACTIVE })
    )
    
    (ok true)
  )
)

;; Cast a vote
(define-public (cast-vote
  (election-id uint)
  (candidate-id uint)
  (vote-hash (buff 32))
)
  (let
    (
      (voter tx-sender)
      (election (unwrap! (map-get? elections { election-id: election-id }) ERR-ELECTION-NOT-FOUND))
      (candidate (unwrap! (map-get? candidates { election-id: election-id, candidate-id: candidate-id }) ERR-INVALID-CANDIDATE))
    )
    ;; Check election is active
    (asserts! (is-election-active election-id) ERR-ELECTION-NOT-STARTED)
    
    ;; Check voter hasn't already voted
    (asserts! (is-none (map-get? votes { election-id: election-id, voter: voter })) ERR-ALREADY-VOTED)
    
    ;; Check candidate is active
    (asserts! (get is-active candidate) ERR-INVALID-CANDIDATE)
    
    ;; Validate vote hash
    (asserts! (is-eq (len vote-hash) u32) ERR-INVALID-INPUT)
    
    ;; Record vote
    (map-set votes
      { election-id: election-id, voter: voter }
      {
        candidate-id: candidate-id,
        vote-time: stacks-block-height,
        vote-hash: vote-hash
      }
    )
    
    ;; Mark voter as participated
    (map-set voter-participated
      { election-id: election-id, voter: voter }
      { has-voted: true }
    )
    
    ;; Update candidate vote count
    (map-set candidates
      { election-id: election-id, candidate-id: candidate-id }
      (merge candidate {
        vote-count: (+ (get vote-count candidate) u1)
      })
    )
    
    ;; Update election total votes
    (map-set elections
      { election-id: election-id }
      (merge election {
        total-votes: (+ (get total-votes election) u1)
      })
    )
    
    (ok true)
  )
)

;; Close election
(define-public (close-election (election-id uint))
  (let
    (
      (election (unwrap! (map-get? elections { election-id: election-id }) ERR-ELECTION-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (or (is-admin) (is-eq tx-sender (get created-by election))) ERR-NOT-AUTHORIZED)
    
    ;; Check election is active
    (asserts! (is-eq (get status election) STATUS-ACTIVE) ERR-ELECTION-CLOSED)
    
    ;; Update election status
    (map-set elections
      { election-id: election-id }
      (merge election { status: STATUS-CLOSED })
    )
    
    (ok true)
  )
)

;; Finalize election results
(define-public (finalize-election (election-id uint) (winner-id uint))
  (let
    (
      (election (unwrap! (map-get? elections { election-id: election-id }) ERR-ELECTION-NOT-FOUND))
      (winner (unwrap! (map-get? candidates { election-id: election-id, candidate-id: winner-id }) ERR-INVALID-CANDIDATE))
    )
    ;; Check authorization
    (asserts! (is-admin) ERR-NOT-AUTHORIZED)
    
    ;; Check election is closed
    (asserts! (is-eq (get status election) STATUS-CLOSED) ERR-ELECTION-NOT-STARTED)
    
    ;; Store results
    (map-set election-results
      { election-id: election-id }
      {
        winner-id: (some winner-id),
        total-votes: (get total-votes election),
        finalized: true,
        finalization-time: stacks-block-height
      }
    )
    
    ;; Update election status
    (map-set elections
      { election-id: election-id }
      (merge election {
        status: STATUS-FINALIZED,
        finalized-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get election details
(define-read-only (get-election (election-id uint))
  (ok (map-get? elections { election-id: election-id }))
)

;; Get candidate details
(define-read-only (get-candidate (election-id uint) (candidate-id uint))
  (ok (map-get? candidates { election-id: election-id, candidate-id: candidate-id }))
)

;; Get vote by voter
(define-read-only (get-vote (election-id uint) (voter principal))
  (ok (map-get? votes { election-id: election-id, voter: voter }))
)

;; Check if voter has voted
(define-read-only (has-voter-participated (election-id uint) (voter principal))
  (ok (is-some (map-get? voter-participated { election-id: election-id, voter: voter })))
)

;; Get election results
(define-read-only (get-results (election-id uint))
  (ok (map-get? election-results { election-id: election-id }))
)

;; Get total elections
(define-read-only (get-total-elections)
  (ok (var-get election-counter))
)

;; Get candidate count for election
(define-read-only (get-election-candidate-count (election-id uint))
  (ok (get-candidate-count election-id))
)

;; Check if election is active
(define-read-only (check-election-active (election-id uint))
  (ok (is-election-active election-id))
)

;; Get election vote count
(define-read-only (get-election-vote-count (election-id uint))
  (match (map-get? elections { election-id: election-id })
    election (ok (get total-votes election))
    ERR-ELECTION-NOT-FOUND
  )
)

;; Admin functions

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

;; title: vote-tally-contract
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

