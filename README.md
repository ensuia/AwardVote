# AwardVote

Academic achievement voting contract enabling transparent grant distribution and student recognition through peer evaluation and reputation-weighted scoring.

## Overview

AwardVote is a Clarity smart contract built on the Stacks blockchain that facilitates decentralized academic grant distribution. The system enables educational institutions, DAOs, or communities to create grants, nominate deserving students, and distribute funds through a transparent peer-voting mechanism where votes are weighted by the voter's reputation score.

## Features

### Student Registration and Reputation System
- Students register with their name and receive an initial reputation score
- Reputation increases through participation (voting) and winning grants
- Three-tier reputation system determines voting weight:
  - **Tier 1 (1-9 reputation)**: 1x vote weight
  - **Tier 2 (50-99 reputation)**: 2x vote weight
  - **Tier 3 (100+ reputation)**: 3x vote weight

### Grant Management
- Registered users can create grants with custom titles, descriptions, and STX funding
- Grants have configurable voting durations (measured in Stacks blocks)
- Grant funds are held securely in the contract until claimed by the winner
- Full lifecycle management: active, completed, and claimed states

### Nomination and Voting
- Any registered student can nominate other registered students for grants
- Reputation-weighted voting prevents gaming by new accounts
- One vote per user per grant ensures fairness
- Self-voting is prohibited
- Real-time vote tracking with both raw count and weighted scores

### Transparent Fund Distribution
- Winners are declared after the voting period ends
- Only the grant creator or contract owner can finalize results
- Winners claim funds directly to their wallet
- Complete on-chain audit trail of all distributions

## Technical Specifications

| Specification | Value |
|---------------|-------|
| **Blockchain** | Stacks |
| **Language** | Clarity |
| **Version** | 1.0.0 |
| **Token Standard** | Native STX |

### Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `REPUTATION-TIER-1` | 10 | Threshold for basic voting (1x weight) |
| `REPUTATION-TIER-2` | 50 | Threshold for intermediate voting (2x weight) |
| `REPUTATION-TIER-3` | 100 | Threshold for expert voting (3x weight) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR-NOT-AUTHORIZED` | Caller lacks required permissions |
| u101 | `ERR-ALREADY-REGISTERED` | User is already registered |
| u102 | `ERR-NOT-REGISTERED` | User must register first |
| u103 | `ERR-INVALID-AMOUNT` | Invalid grant amount (must be > 0) |
| u104 | `ERR-GRANT-NOT-FOUND` | Grant ID does not exist |
| u105 | `ERR-GRANT-NOT-ACTIVE` | Grant is not in active status |
| u106 | `ERR-ALREADY-VOTED` | User has already voted in this grant |
| u107 | `ERR-CANNOT-VOTE-SELF` | Users cannot vote for themselves |
| u108 | `ERR-NOMINEE-NOT-FOUND` | Nominee is not registered for this grant |
| u109 | `ERR-VOTING-CLOSED` | Voting period has ended |
| u110 | `ERR-VOTING-OPEN` | Voting period is still active |
| u111 | `ERR-INSUFFICIENT-FUNDS` | Grant has no funds available |
| u112 | `ERR-ALREADY-CLAIMED` | Grant has already been claimed |
| u113 | `ERR-NOT-WINNER` | Caller is not the grant winner |
| u114 | `ERR-INVALID-REPUTATION` | Invalid reputation amount |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/AwardVote.git
cd AwardVote
```

2. Install dependencies:
```bash
cd AwardVote_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
# or
npm test
```

## Usage Examples

### Register as a Student

```clarity
(contract-call? .AwardVote register-student "Alice Johnson")
```

### Create a Grant

Create a grant with 1000 STX reward and 144 blocks (~24 hours) voting period:

```clarity
(contract-call? .AwardVote create-grant
    "Outstanding Research Award"
    "Recognizing exceptional contributions to blockchain research in the academic year"
    u1000000000  ;; 1000 STX in microSTX
    u144)        ;; ~24 hours at ~10 min/block
```

### Nominate a Student

```clarity
(contract-call? .AwardVote nominate-student u1 'ST1STUDENT_ADDRESS)
```

### Cast a Vote

```clarity
(contract-call? .AwardVote cast-vote u1 'ST1NOMINEE_ADDRESS)
```

### Finalize Grant (After Voting Period)

```clarity
(contract-call? .AwardVote finalize-grant u1 'ST1WINNER_ADDRESS)
```

### Claim Grant (Winner Only)

```clarity
(contract-call? .AwardVote claim-grant u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-student`
```clarity
(define-public (register-student (name (string-ascii 50))))
```
Registers a new student in the system with an initial reputation of 1.

**Parameters:**
- `name`: Student's display name (max 50 ASCII characters)

**Returns:** `(ok true)` on success

---

#### `create-grant`
```clarity
(define-public (create-grant
    (title (string-ascii 100))
    (description (string-ascii 500))
    (amount uint)
    (voting-duration uint)))
```
Creates a new grant and transfers the funding amount to the contract.

**Parameters:**
- `title`: Grant title (max 100 ASCII characters)
- `description`: Detailed description (max 500 ASCII characters)
- `amount`: Grant amount in microSTX
- `voting-duration`: Number of blocks the voting period lasts

**Returns:** `(ok uint)` - The new grant ID

---

#### `nominate-student`
```clarity
(define-public (nominate-student (grant-id uint) (nominee principal)))
```
Nominates a registered student for a specific grant.

**Parameters:**
- `grant-id`: The ID of the grant
- `nominee`: Principal address of the student to nominate

**Returns:** `(ok true)` on success

---

#### `cast-vote`
```clarity
(define-public (cast-vote (grant-id uint) (nominee principal)))
```
Casts a reputation-weighted vote for a nominee.

**Parameters:**
- `grant-id`: The ID of the grant
- `nominee`: Principal address of the nominee to vote for

**Returns:** `(ok uint)` - The vote weight applied

---

#### `finalize-grant`
```clarity
(define-public (finalize-grant (grant-id uint) (winner principal)))
```
Finalizes a grant after voting ends and declares the winner. Only callable by the grant creator or contract owner.

**Parameters:**
- `grant-id`: The ID of the grant
- `winner`: Principal address of the winning nominee

**Returns:** `(ok true)` on success

---

#### `claim-grant`
```clarity
(define-public (claim-grant (grant-id uint)))
```
Allows the winner to claim their grant funds.

**Parameters:**
- `grant-id`: The ID of the grant to claim

**Returns:** `(ok uint)` - The amount claimed in microSTX

---

#### `boost-reputation`
```clarity
(define-public (boost-reputation (student principal) (amount uint)))
```
Admin function to increase a student's reputation. Only callable by the contract owner.

**Parameters:**
- `student`: Principal address of the student
- `amount`: Reputation points to add

**Returns:** `(ok true)` on success

---

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-student` | `principal` | `(optional {...})` | Get student registration data |
| `get-grant` | `uint` | `(optional {...})` | Get grant details |
| `get-nominee` | `uint, principal` | `(optional {...})` | Get nominee data for a grant |
| `get-vote` | `uint, principal` | `(optional {...})` | Check if/how a user voted |
| `get-total-grants` | - | `uint` | Total number of grants created |
| `get-total-distributed` | - | `uint` | Total STX distributed to winners |
| `get-grant-funds` | `uint` | `uint` | Available funds for a grant |
| `is-grant-claimed` | `uint` | `bool` | Check if grant has been claimed |
| `get-nominee-count` | `uint` | `uint` | Number of nominees for a grant |
| `is-voting-open` | `uint` | `bool` | Check if voting is currently open |
| `get-voting-weight` | `principal` | `uint` | Get user's current vote weight |

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet console:
```bash
cd AwardVote_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Fund your deployer address with testnet STX from the [Stacks Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet)

3. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure your deployer wallet has sufficient STX for deployment fees

3. Generate and apply the deployment:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify the contract on the [Stacks Explorer](https://explorer.stacks.co/)

## Security Considerations

### Access Control
- Only registered students can create grants, nominate, and vote
- Grant finalization is restricted to the grant creator or contract owner
- Reputation boosting is admin-only functionality
- Winners must claim their own grants

### Voting Integrity
- Self-voting is prohibited to prevent manipulation
- One vote per user per grant prevents double voting
- Reputation-weighted voting reduces sybil attack effectiveness
- Voting closes automatically based on block height

### Fund Safety
- Grant funds are held in the contract until claimed
- Only verified winners can withdraw funds
- Claims are tracked to prevent double-claiming
- Total distribution tracking provides audit capability

### Best Practices
- Verify nominee addresses before voting
- Set appropriate voting durations (consider block times)
- Monitor grant status before finalizing
- Keep private keys secure for the contract owner account

## Data Structures

### Student Record
```clarity
{
    name: (string-ascii 50),
    reputation: uint,
    grants-won: uint,
    total-votes-cast: uint,
    registered-at: uint
}
```

### Grant Record
```clarity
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
```

### Nominee Record
```clarity
{
    nominator: principal,
    votes-received: uint,
    weighted-score: uint,
    nominated-at: uint
}
```

## Project Structure

```
AwardVote/
├── README.md
├── AwardVote_contract/
│   ├── Clarinet.toml
│   ├── package.json
│   ├── tsconfig.json
│   ├── vitest.config.js
│   ├── contracts/
│   │   └── AwardVote.clar
│   ├── settings/
│   │   └── [network configs]
│   └── tests/
│       └── [test files]
└── .gitignore
```

## License

This project is open source. Please check the repository for specific license terms.

## Contributing

Contributions are welcome. Please ensure all changes pass the existing test suite and include appropriate test coverage for new functionality.

```bash
# Run tests before submitting
clarinet test
npm test
```
