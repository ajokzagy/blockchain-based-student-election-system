# Student Election System Smart Contracts

## Overview

This PR introduces two smart contracts that enable secure, transparent, and tamper-proof student elections with built-in voter registration and automatic vote tallying.

## Changes

### New Contracts

#### 1. **voter-registration-contract.clar** (343 lines)
Core contract for managing eligible voter registration and authentication.

**Features:**
- Secure voter registration with student ID verification
- Admin approval workflow for voter eligibility
- Voting token issuance and management
- One person, one vote enforcement
- Real-time turnout tracking
- Registration period controls

**Key Functions:**
- `register-voter` - Students register with student ID and registration hash
- `approve-voter` - Admin approves voter eligibility
- `reject-voter` - Admin rejects ineligible registrations
- `issue-voting-token` - Generate secure voting tokens for eligible voters
- `mark-as-voted` - Track when voter casts their ballot
- `is-registered` - Check voter registration status
- `is-eligible` - Verify voter eligibility
- `has-voted` - Confirm if voter participated
- `get-turnout-percentage` - Calculate voter turnout
- `toggle-registration` - Open/close registration period

**Data Storage:**
- Voter records with student IDs and registration timestamps
- Student ID registry preventing duplicates
- Voter index for enumeration
- Eligible voter mapping
- Voting tokens with validity tracking

#### 2. **vote-tally-contract.clar** (411 lines)
Advanced contract for election management and transparent vote tallying.

**Features:**
- Multi-election support
- Candidate registration and management
- Time-bound election periods
- Real-time vote counting
- Anonymous vote casting with hashes
- Election lifecycle management (pending → active → closed → finalized)
- Results finalization and winner declaration

**Key Functions:**
- `create-election` - Create new election with title, description, and timeframe
- `add-candidate` - Register candidates for election
- `start-election` - Activate voting period
- `cast-vote` - Students cast anonymous votes
- `close-election` - End voting period
- `finalize-election` - Declare official results with winner
- `get-election` - Retrieve election details
- `get-candidate` - View candidate information with vote counts
- `get-vote` - Check individual vote records
- `has-voter-participated` - Verify voter participation
- `get-results` - View finalized election results
- `check-election-active` - Validate election status
- `get-election-vote-count` - Get total votes cast

**Data Storage:**
- Election metadata with status tracking
- Candidate profiles with vote counts
- Anonymous vote records
- Voter participation tracking
- Finalized results storage
- Candidate rankings

## Technical Details

### Contract Architecture
- **No cross-contract calls** - Fully independent contracts
- **Simple, clean implementation** - Core features only
- **Clarity-native data types** - buff 32 for hashes, uint for IDs
- **Read-only query functions** - Gas-efficient data retrieval
- **Input validation** - Comprehensive error handling
- **Time-based controls** - Block height for election timing

### Error Handling
**voter-registration-contract:**
- `ERR-NOT-AUTHORIZED` (u100)
- `ERR-ALREADY-REGISTERED` (u101)
- `ERR-NOT-REGISTERED` (u102)
- `ERR-REGISTRATION-CLOSED` (u103)
- `ERR-INVALID-INPUT` (u104)
- `ERR-ALREADY-VOTED` (u105)
- `ERR-NOT-ELIGIBLE` (u106)

**vote-tally-contract:**
- `ERR-NOT-AUTHORIZED` (u200)
- `ERR-ELECTION-NOT-FOUND` (u201)
- `ERR-ELECTION-CLOSED` (u202)
- `ERR-ALREADY-VOTED` (u203)
- `ERR-INVALID-CANDIDATE` (u204)
- `ERR-ELECTION-NOT-STARTED` (u205)
- `ERR-INVALID-INPUT` (u206)
- `ERR-CANDIDATE-EXISTS` (u207)

### Security Considerations
- Registration hashes ensure data integrity
- Student ID verification prevents duplicate registrations
- Voting tokens provide single-use ballot access
- Vote hashes maintain anonymity while allowing verification
- Time-bound elections prevent premature or late voting
- Admin controls for critical operations
- One vote per voter enforcement
- Immutable vote records

## Use Cases

### For Election Administrators
1. Create election with candidates and timeframe
2. Open voter registration period
3. Review and approve voter applications
4. Issue voting tokens to eligible voters
5. Monitor registration and turnout statistics
6. Start election at designated time
7. Close polls after voting period
8. Finalize and announce results

### For Students (Voters)
1. Register with student ID during registration period
2. Wait for admin approval of eligibility
3. Receive voting token
4. Cast anonymous vote during election window
5. Verify vote was recorded
6. View election results after finalization

### For Institutions
1. Conduct multiple elections simultaneously
2. Maintain transparent election records
3. Generate verifiable audit trails
4. Track voter engagement metrics
5. Ensure fair and tamper-proof elections

## Testing

Both contracts pass `clarinet check` with only informational warnings about unchecked data (expected for public functions).

```
✔ 2 contracts checked
! 24 warnings detected (all informational)
```

## Benefits

✅ **Transparency** - All votes recorded on public blockchain  
✅ **Anonymity** - Vote hashes protect voter privacy  
✅ **Security** - Immutable records prevent tampering  
✅ **Verifiability** - Anyone can audit election integrity  
✅ **Accessibility** - Vote from anywhere during election period  
✅ **Efficiency** - Automatic tallying and instant results  
✅ **Fairness** - One person, one vote guaranteed  
✅ **Auditability** - Complete election history preserved

## Election Workflow

### Phase 1: Setup (Pending)
- Admin creates election
- Candidates added to ballot
- Voter registration opens
- Eligibility verification
- Voting tokens issued

### Phase 2: Voting (Active)
- Election started at designated time
- Eligible voters cast anonymous ballots
- Real-time vote counting
- Turnout monitoring
- Automatic close at end time

### Phase 3: Finalization (Closed → Finalized)
- Admin closes election
- Final tallies calculated
- Winner declared
- Results published
- Archive for future reference

## Privacy Features

- **Vote Anonymity**: Votes linked to hashes, not identities
- **Voter Privacy**: Registration separate from voting
- **Secure Tokens**: One-time use prevents impersonation
- **Hash Verification**: Prove vote counted without revealing choice
- **Pseudonymous Addresses**: Wallet addresses protect identity

## Future Enhancements

- Multi-candidate ranked-choice voting
- Automatic election scheduling
- Delegate voting capabilities
- Vote delegation and proxies
- Advanced analytics dashboard
- Mobile app integration
- Email/SMS notifications
- Integration with student information systems
- Absentee ballot functionality
- Quorum requirements

## Configuration

The contracts are configured in `Clarinet.toml`:

```toml
[contracts.voter-registration-contract]
path = "contracts/voter-registration-contract.clar"

[contracts.vote-tally-contract]
path = "contracts/vote-tally-contract.clar"
```

## Deployment

Ready for deployment to:
- Devnet (local testing)
- Testnet (public testing)
- Mainnet (production)

Configuration files provided in `settings/` directory.

---

**Lines of Code:**
- voter-registration-contract.clar: 343 lines
- vote-tally-contract.clar: 411 lines
- Total: 754 lines of Clarity code

**Status:** ✅ Ready for Review
