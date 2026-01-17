;; title: AwardVote
;; version: 1.0.0
;; summary: Academic achievement voting contract for transparent grant distribution
;; description: Enables transparent grant distribution and student recognition through
;;              peer evaluation and reputation-weighted scoring

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-REGISTERED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-GRANT-NOT-FOUND (err u104))
(define-constant ERR-GRANT-NOT-ACTIVE (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-CANNOT-VOTE-SELF (err u107))
(define-constant ERR-NOMINEE-NOT-FOUND (err u108))
(define-constant ERR-VOTING-CLOSED (err u109))
(define-constant ERR-VOTING-OPEN (err u110))
(define-constant ERR-INSUFFICIENT-FUNDS (err u111))
(define-constant ERR-ALREADY-CLAIMED (err u112))
(define-constant ERR-NOT-WINNER (err u113))
(define-constant ERR-INVALID-REPUTATION (err u114))

;; Reputation thresholds for weighted voting
(define-constant REPUTATION-TIER-1 u10)  ;; Basic voter: 1x weight
(define-constant REPUTATION-TIER-2 u50)  ;; Intermediate: 2x weight
(define-constant REPUTATION-TIER-3 u100) ;; Expert: 3x weight

;; data vars
(define-data-var grant-id-nonce uint u0)
(define-data-var total-distributed uint u0)

;; data maps

;; Student registry with reputation scores
(define-map students
    principal
    {
        name: (string-ascii 50),
        reputation: uint,
        grants-won: uint,
        total-votes-cast: uint,
        registered-at: uint
    }
)

;; Grant/Award definitions
(define-map grants
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        amount: uint,
        creator: principal,
        status: (string-ascii 20),
        voting-ends-at: uint,
        winner: (optional principal),
        total-votes: uint,
        created-at: uint
    }
)

;; Nominees for each grant
(define-map grant-nominees
    { grant-id: uint, nominee: principal }
    {
        nominator: principal,
        votes-received: uint,
        weighted-score: uint,
        nominated-at: uint
    }
)

;; Track who has voted for whom in each grant
(define-map votes
    { grant-id: uint, voter: principal }
    { nominee: principal, weight: uint }
)

;; Grant fund pool
(define-map grant-funds
    uint
    uint
)

;; Track if winner has claimed their grant
(define-map grant-claimed
    uint
    bool
)

;; List of nominees per grant (for iteration tracking)
(define-map grant-nominee-count
    uint
    uint
)

;; public functions

;; Register as a student/participant
(define-public (register-student (name (string-ascii 50)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? students caller)) ERR-ALREADY-REGISTERED)
        (ok (map-set students caller {
            name: name,
            reputation: u1,
            grants-won: u0,
            total-votes-cast: u0,
            registered-at: stacks-block-height
        }))
    )
)

;; Create a new grant/award
(define-public (create-grant
    (title (string-ascii 100))
    (description (string-ascii 500))
    (amount uint)
    (voting-duration uint))
    (let
        (
            (caller tx-sender)
            (new-grant-id (+ (var-get grant-id-nonce) u1))
            (voting-end (+ stacks-block-height voting-duration))
        )
        (asserts! (is-some (map-get? students caller)) ERR-NOT-REGISTERED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer funds to contract for the grant
        (try! (stx-transfer? amount caller (as-contract tx-sender)))

        ;; Create the grant
        (map-set grants new-grant-id {
            title: title,
            description: description,
            amount: amount,
            creator: caller,
            status: "active",
            voting-ends-at: voting-end,
            winner: none,
            total-votes: u0,
            created-at: stacks-block-height
        })

        ;; Track grant funds
        (map-set grant-funds new-grant-id amount)
        (map-set grant-nominee-count new-grant-id u0)

        ;; Update nonce
        (var-set grant-id-nonce new-grant-id)

        (ok new-grant-id)
    )
)

;; Nominate a student for a grant
(define-public (nominate-student (grant-id uint) (nominee principal))
    (let
        (
            (caller tx-sender)
            (grant (unwrap! (map-get? grants grant-id) ERR-GRANT-NOT-FOUND))
            (current-count (default-to u0 (map-get? grant-nominee-count grant-id)))
        )
        ;; Verify caller is registered
        (asserts! (is-some (map-get? students caller)) ERR-NOT-REGISTERED)
        ;; Verify nominee is registered
        (asserts! (is-some (map-get? students nominee)) ERR-NOMINEE-NOT-FOUND)
        ;; Check grant is active
        (asserts! (is-eq (get status grant) "active") ERR-GRANT-NOT-ACTIVE)
        ;; Check voting is still open
        (asserts! (<= stacks-block-height (get voting-ends-at grant)) ERR-VOTING-CLOSED)
        ;; Check not already nominated
        (asserts! (is-none (map-get? grant-nominees { grant-id: grant-id, nominee: nominee })) ERR-ALREADY-REGISTERED)

        ;; Add nomination
        (map-set grant-nominees
            { grant-id: grant-id, nominee: nominee }
            {
                nominator: caller,
                votes-received: u0,
                weighted-score: u0,
                nominated-at: stacks-block-height
            }
        )

        ;; Update nominee count
        (map-set grant-nominee-count grant-id (+ current-count u1))

        (ok true)
    )
)

;; Cast a vote for a nominee (reputation-weighted)
(define-public (cast-vote (grant-id uint) (nominee principal))
    (let
        (
            (caller tx-sender)
            (grant (unwrap! (map-get? grants grant-id) ERR-GRANT-NOT-FOUND))
            (voter-data (unwrap! (map-get? students caller) ERR-NOT-REGISTERED))
            (nominee-data (unwrap! (map-get? grant-nominees { grant-id: grant-id, nominee: nominee }) ERR-NOMINEE-NOT-FOUND))
            (vote-weight (calculate-vote-weight (get reputation voter-data)))
        )
        ;; Cannot vote for self
        (asserts! (not (is-eq caller nominee)) ERR-CANNOT-VOTE-SELF)
        ;; Check grant is active
        (asserts! (is-eq (get status grant) "active") ERR-GRANT-NOT-ACTIVE)
        ;; Check voting is still open
        (asserts! (<= stacks-block-height (get voting-ends-at grant)) ERR-VOTING-CLOSED)
        ;; Check not already voted in this grant
        (asserts! (is-none (map-get? votes { grant-id: grant-id, voter: caller })) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set votes
            { grant-id: grant-id, voter: caller }
            { nominee: nominee, weight: vote-weight }
        )

        ;; Update nominee votes and weighted score
        (map-set grant-nominees
            { grant-id: grant-id, nominee: nominee }
            (merge nominee-data {
                votes-received: (+ (get votes-received nominee-data) u1),
                weighted-score: (+ (get weighted-score nominee-data) vote-weight)
            })
        )

        ;; Update grant total votes
        (map-set grants grant-id
            (merge grant (merge grant { total-votes: (+ (get total-votes grant) u1) }))
        )

        ;; Update voter stats and reputation
        (map-set students caller
            (merge voter-data {
                total-votes-cast: (+ (get total-votes-cast voter-data) u1),
                reputation: (+ (get reputation voter-data) u1)
            })
        )

        (ok vote-weight)
    )
)

;; Finalize grant and declare winner (can only be called after voting period)
(define-public (finalize-grant (grant-id uint) (winner principal))
    (let
        (
            (grant (unwrap! (map-get? grants grant-id) ERR-GRANT-NOT-FOUND))
            (winner-nomination (unwrap! (map-get? grant-nominees { grant-id: grant-id, nominee: winner }) ERR-NOMINEE-NOT-FOUND))
            (winner-data (unwrap! (map-get? students winner) ERR-NOT-REGISTERED))
        )
        ;; Only creator or contract owner can finalize
        (asserts! (or (is-eq tx-sender (get creator grant)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        ;; Check grant is still active
        (asserts! (is-eq (get status grant) "active") ERR-GRANT-NOT-ACTIVE)
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get voting-ends-at grant)) ERR-VOTING-OPEN)

        ;; Update grant with winner and status
        (map-set grants grant-id
            (merge grant {
                status: "completed",
                winner: (some winner)
            })
        )

        ;; Update winner's stats and boost reputation
        (map-set students winner
            (merge winner-data {
                grants-won: (+ (get grants-won winner-data) u1),
                reputation: (+ (get reputation winner-data) u10)
            })
        )

        (ok true)
    )
)

;; Winner claims their grant funds
(define-public (claim-grant (grant-id uint))
    (let
        (
            (caller tx-sender)
            (grant (unwrap! (map-get? grants grant-id) ERR-GRANT-NOT-FOUND))
            (grant-amount (unwrap! (map-get? grant-funds grant-id) ERR-GRANT-NOT-FOUND))
            (claimed (default-to false (map-get? grant-claimed grant-id)))
        )
        ;; Check grant is completed
        (asserts! (is-eq (get status grant) "completed") ERR-GRANT-NOT-ACTIVE)
        ;; Check caller is the winner
        (asserts! (is-eq (some caller) (get winner grant)) ERR-NOT-WINNER)
        ;; Check not already claimed
        (asserts! (not claimed) ERR-ALREADY-CLAIMED)
        ;; Check sufficient funds
        (asserts! (> grant-amount u0) ERR-INSUFFICIENT-FUNDS)

        ;; Transfer funds to winner
        (try! (as-contract (stx-transfer? grant-amount tx-sender caller)))

        ;; Mark as claimed
        (map-set grant-claimed grant-id true)

        ;; Update total distributed
        (var-set total-distributed (+ (var-get total-distributed) grant-amount))

        (ok grant-amount)
    )
)

;; Admin function to boost student reputation
(define-public (boost-reputation (student principal) (amount uint))
    (let
        (
            (student-data (unwrap! (map-get? students student) ERR-NOT-REGISTERED))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-REPUTATION)

        (ok (map-set students student
            (merge student-data {
                reputation: (+ (get reputation student-data) amount)
            })
        ))
    )
)

;; read only functions

;; Get student information
(define-read-only (get-student (student principal))
    (map-get? students student)
)

;; Get grant information
(define-read-only (get-grant (grant-id uint))
    (map-get? grants grant-id)
)

;; Get nominee information for a grant
(define-read-only (get-nominee (grant-id uint) (nominee principal))
    (map-get? grant-nominees { grant-id: grant-id, nominee: nominee })
)

;; Check if a user has voted in a grant
(define-read-only (get-vote (grant-id uint) (voter principal))
    (map-get? votes { grant-id: grant-id, voter: voter })
)

;; Get total grants created
(define-read-only (get-total-grants)
    (var-get grant-id-nonce)
)

;; Get total funds distributed
(define-read-only (get-total-distributed)
    (var-get total-distributed)
)

;; Get grant funds available
(define-read-only (get-grant-funds (grant-id uint))
    (default-to u0 (map-get? grant-funds grant-id))
)

;; Check if grant has been claimed
(define-read-only (is-grant-claimed (grant-id uint))
    (default-to false (map-get? grant-claimed grant-id))
)

;; Get number of nominees for a grant
(define-read-only (get-nominee-count (grant-id uint))
    (default-to u0 (map-get? grant-nominee-count grant-id))
)

;; Check if voting is still open for a grant
(define-read-only (is-voting-open (grant-id uint))
    (match (map-get? grants grant-id)
        grant (and
            (is-eq (get status grant) "active")
            (<= stacks-block-height (get voting-ends-at grant))
        )
        false
    )
)

;; Get a user's voting weight based on reputation
(define-read-only (get-voting-weight (user principal))
    (match (map-get? students user)
        student (calculate-vote-weight (get reputation student))
        u0
    )
)

;; private functions

;; Calculate vote weight based on reputation tier
(define-private (calculate-vote-weight (reputation uint))
    (if (>= reputation REPUTATION-TIER-3)
        u3
        (if (>= reputation REPUTATION-TIER-2)
            u2
            u1
        )
    )
)
