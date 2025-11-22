# ProForma
## Real Estate Smart Contracts

A comprehensive suite of Clarity smart contracts for managing commercial real estate operations on the Stacks blockchain. This repository includes two production-ready contracts: a commercial lease management system and a property management DAO.

## 📋 Table of Contents

- [Overview](#overview)
- [Contracts](#contracts)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Usage](#usage)
- [Testing](#testing)
- [Security Considerations](#security-considerations)
- [License](#license)

## 🎯 Overview

This project provides decentralized solutions for:
- **Commercial Lease Management**: Automated rent collection, CAM fee tracking, and compliance monitoring
- **Property DAO Governance**: Democratic decision-making for property portfolios through token-based voting

## 📝 Contracts

### 1. Commercial Lease Pro (commercial-lease-pro-v1)

A smart contract for managing commercial property leases with automated payment processing and compliance tracking.

**Key Features:**
- Base rent and CAM (Common Area Maintenance) fee management
- Automated monthly payment processing
- Tenant compliance document tracking (e.g., insurance certificates)
- Landlord controls for fee adjustments and lease termination
- Payment history tracking with block-level precision

**Main Functions:**

**Landlord Functions:**
- `create-commercial-lease` - Create a new commercial lease agreement
- `update-cam-fee` - Adjust CAM fees (typically for annual increases)
- `validate-compliance` - Approve or reject tenant compliance submissions
- `terminate-lease` - End a lease agreement early

**Tenant Functions:**
- `pay-monthly-dues` - Pay monthly rent and CAM fees
- `submit-compliance-document` - Upload compliance documents via IPFS hash

**Read-Only Functions:**
- `get-lease-info` - Retrieve lease details
- `get-compliance-status` - Check compliance document status
- `get-payment-record` - View payment history
- `is-lease-active` - Verify if a lease is currently active

### 2. Property DAO (property-dao-v1)

A Decentralized Autonomous Organization for managing property portfolios through democratic governance.

**Key Features:**
- SIP-010 compliant governance tokens
- Proposal creation and voting system
- Treasury management with STX deposits
- Quorum-based decision making
- Time-locked execution for security
- Configurable governance parameters

**Main Functions:**

**Admin Functions:**
- `mint-initial-supply` - Create initial token distribution (owner only)
- `update-governance-params` - Adjust voting periods and quorum (owner only)

**Member Functions:**
- `deposit-to-treasury` - Add funds to the DAO treasury
- `create-proposal` - Submit new proposals for voting
- `vote` - Cast votes on active proposals
- `execute-proposal` - Execute approved proposals after delay

**Read-Only Functions:**
- `get-proposal-data` - View proposal details
- `get-treasury-balance` - Check DAO treasury balance
- `get-token-balance` - View member's voting power
- `has-voted` - Check if member voted on a proposal
- `can-execute-proposal` - Verify if proposal is ready for execution
- `get-governance-params` - View current governance settings

## 🔧 Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or compatible
- [Node.js](https://nodejs.org/) v14+ (for testing scripts)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)

## 📦 Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd real-estate-contracts
```

2. Install Clarinet (if not already installed):
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/v0.31.1/clarinet-linux-x64.tar.gz | tar xz
```

3. Verify installation:
```bash
clarinet --version
```

## 🚀 Usage

### Setting Up a Commercial Lease

```clarity
;; 1. Landlord creates a lease
(contract-call? .commercial-lease-pro-v1 create-commercial-lease
  'ST1TENANT-ADDRESS
  u5000000  ;; 5 STX base rent
  u1000000  ;; 1 STX CAM fee
  u12)      ;; 12 months duration

;; 2. Tenant submits insurance certificate
(contract-call? .commercial-lease-pro-v1 submit-compliance-document
  u1
  "QmXYZ123...ipfs-hash")

;; 3. Landlord validates compliance
(contract-call? .commercial-lease-pro-v1 validate-compliance
  u1
  true)

;; 4. Tenant pays monthly dues
(contract-call? .commercial-lease-pro-v1 pay-monthly-dues
  u1
  u100000)  ;; Current block height
```

### Using the Property DAO

```clarity
;; 1. Owner mints initial governance tokens
(contract-call? .property-dao-v1 mint-initial-supply
  u10000000
  'ST1MEMBER-ADDRESS)

;; 2. Members deposit to treasury
(contract-call? .property-dao-v1 deposit-to-treasury
  u100000000)

;; 3. Create a proposal for property maintenance
(contract-call? .property-dao-v1 create-proposal
  "Roof Repair - Building A"
  "QmABC456...ipfs-hash"
  'ST1VENDOR-ADDRESS
  u50000000)

;; 4. Members vote on the proposal
(contract-call? .property-dao-v1 vote
  u1
  true)  ;; Vote in favor

;; 5. Execute after voting period (if passed)
(contract-call? .property-dao-v1 execute-proposal
  u1)
```

## 🧪 Testing

### Run Contract Checks

```bash
# Check syntax and analyze contracts
clarinet check

# Run all tests
clarinet test

# Run tests with coverage
clarinet test --coverage
```

### Example Test Scenarios

Create a test file `tests/commercial-lease_test.ts`:

```typescript
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v0.31.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Landlord can create commercial lease",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        const tenant = accounts.get('wallet_1')!;

        let block = chain.mineBlock([
            Tx.contractCall(
                'commercial-lease-pro-v1',
                'create-commercial-lease',
                [
                    types.principal(tenant.address),
                    types.uint(5000000),
                    types.uint(1000000),
                    types.uint(12)
                ],
                deployer.address
            )
        ]);

        assertEquals(block.receipts.length, 1);
        assertEquals(block.receipts[0].result, '(ok u1)');
    },
});
```

## 🔒 Security Considerations

### Commercial Lease Contract

- **Access Control**: Only landlords can modify lease terms and validate compliance
- **Tenant Verification**: Payment functions verify the caller is the registered tenant
- **Lease Status**: Automatic validation of lease activity and date ranges
- **Payment Tracking**: Immutable payment records with block-level timestamps

### Property DAO Contract

- **Token-Based Voting**: Voting power proportional to token holdings
- **One Vote Per Member**: Prevents double-voting on proposals
- **Time Locks**: Execution delay prevents immediate withdrawal after voting
- **Quorum Requirements**: Ensures sufficient participation for decisions
- **Treasury Protection**: Validates sufficient balance before payouts

### Best Practices

1. **Test Thoroughly**: Always test on testnet before mainnet deployment
2. **Audit Smart Contracts**: Consider professional security audits for production use
3. **Monitor Events**: Track all transactions and state changes
4. **Key Management**: Secure private keys for contract owners and members
5. **Upgrade Path**: Plan for contract upgrades or migrations if needed

## 📊 Gas Optimization

Both contracts are optimized for gas efficiency:

- Minimal storage operations
- Efficient data structures
- Batch operations where possible
- Read-only functions for data queries
- Constants for frequently used values

## 🤝 Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feat/amazing-feature`)
3. Commit your changes (`git commit -m 'feat: add amazing feature'`)
4. Push to the branch (`git push origin feat/amazing-feature`)
5. Open a Pull Request

### Commit Convention

Follow conventional commits:
- `feat:` - New features
- `fix:` - Bug fixes
- `docs:` - Documentation changes
- `test:` - Test additions or modifications
- `refactor:` - Code refactoring
- `chore:` - Maintenance tasks

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🔗 Resources

- [Clarity Language Documentation](https://docs.stacks.co/clarity)
- [Stacks Blockchain](https://www.stacks.co/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)
- [SIP-010 Fungible Token Standard](https://github.com/stacksgov/sips/blob/main/sips/sip-010/sip-010-fungible-token-standard.md)

## 📞 Support

For questions and support:
- Open an issue in the repository
- Join the Stacks Discord community
- Check the documentation

## 🗺️ Roadmap

### Version 2.0 (Planned)
- Multi-signature support for high-value proposals
- Rental payment schedules with automatic reminders
- Integration with price oracles for rent adjustments
- Escrow functionality for security deposits
- Property token fractionalization
- Advanced reporting and analytics

---

**Note**: This is experimental software. Use at your own risk and always perform thorough testing before deploying to mainnet.