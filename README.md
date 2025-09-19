# Creative Assets Registry Contract

A Clarity smart contract for registering, managing, and licensing creative digital assets on the Stacks blockchain. This contract enables creators to tokenize their digital works, manage ownership, issue usage permits, and automatically handle commission payments.

## Overview

The Creative Assets Registry Contract allows creators to:
- Register digital creative assets with metadata
- Transfer ownership of assets
- Issue usage permits with customizable terms
- Automatically distribute commission payments to original creators
- Track earnings and withdraw accumulated funds

## Features

### Asset Management
- **Registration**: Register creative assets with title, description, and metadata
- **Ownership Transfer**: Transfer asset ownership to other principals
- **Metadata Updates**: Update asset information (owner only)
- **Commission Rate Management**: Set and update commission rates (creator only)

### Licensing System
- **Usage Permits**: Issue time-limited permits for asset usage
- **Flexible Terms**: Customize permit categories and usage conditions
- **Permit Extension**: Extend existing permits with additional payments
- **Permit Revocation**: Revoke active permits (owner only)

### Revenue Management
- **Automatic Commissions**: Creators receive commissions from all permit sales
- **Earnings Tracking**: Track accumulated earnings for creators
- **Withdrawal System**: Creators can withdraw their accumulated earnings
- **Transaction History**: Complete record of all commission payments

## Contract Structure

### Data Maps
- `creative-assets`: Stores asset metadata and creator information
- `asset-holders`: Tracks current ownership of assets
- `usage-permits`: Manages permit details and status
- `originator-earnings`: Tracks creator earnings
- `commission-records`: Historical record of commission payments

### Key Functions

#### Asset Registration
```clarity
(register-asset asset-name asset-details external-link commission-rate resource-uri)
```
Registers a new creative asset with specified metadata and commission rate (0-100%).

#### Ownership Transfer
```clarity
(transfer-asset asset-id new-holder)
```
Transfers asset ownership to a new principal (current owner only).

#### Usage Permit Issuance
```clarity
(grant-usage-permit asset-id permitted-user duration permit-category usage-conditions payment)
```
Issues a usage permit for the specified duration with automatic commission distribution.

#### Earnings Withdrawal
```clarity
(withdraw-earnings)
```
Allows creators to withdraw their accumulated commission earnings.

## Input Validation

The contract includes comprehensive input validation to ensure data integrity:
- String inputs validated for non-empty content
- Principal addresses validated for legitimacy
- Duration values bounded to reasonable limits
- Asset IDs validated for existence
- Commission rates limited to 0-100%

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `error-admin-only` | Function restricted to contract admin |
| u101 | `error-not-asset-holder` | Caller is not the asset owner |
| u102 | `error-asset-not-found` | Asset ID does not exist |
| u103 | `error-access-denied` | Unauthorized access attempt |
| u105 | `error-permit-expired` | Permit is inactive or expired |
| u106 | `error-invalid-commission` | Commission rate exceeds 100% |
| u107 | `error-zero-amount` | Payment amount cannot be zero |
| u108 | `error-permit-not-found` | Permit does not exist |
| u109 | `error-no-earnings` | No earnings available for withdrawal |
| u110 | `error-transfer-failed` | STX transfer failed |
| u111 | `error-commission-failed` | Commission payment failed |
| u112 | `error-invalid-input` | Invalid input data provided |
| u113 | `error-invalid-duration` | Duration value out of bounds |

## Usage Examples

### Registering an Asset
```clarity
(contract-call? .creative-assets-registry register-asset 
  "Digital Artwork #1" 
  "A beautiful digital painting created in 2024" 
  (some "https://example.com/metadata.json") 
  u10 
  "https://example.com/artwork.jpg")
```

### Issuing a Usage Permit
```clarity
(contract-call? .creative-assets-registry grant-usage-permit 
  u1 
  'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE 
  u52560 
  "commercial" 
  "Limited commercial use for 1 year" 
  u1000000)
```

### Withdrawing Earnings
```clarity
(contract-call? .creative-assets-registry withdraw-earnings)
```

## Security Features

- Input validation prevents malformed data
- Owner-only functions protected by authorization checks
- Automatic commission distribution ensures creator compensation
- Transaction history provides audit trail
- Principal validation prevents invalid addresses

## Deployment Requirements

- Stacks blockchain testnet/mainnet
- Clarity compiler
- STX tokens for transaction fees

