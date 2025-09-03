# VaultKeeper Smart Contract

## Overview

VaultKeeper is a comprehensive digital treasure vault management system built for the Stacks blockchain. It provides a secure, hierarchical system for managing digital assets with role-based access control, keeper management, and comprehensive audit trails.

## Features

### Core Functionality
- **Treasure Keeper Management**: Establish and manage trusted keepers with different security tiers
- **Treasure Vaulting**: Secure digital assets with categorization and worth tracking
- **Role-Based Access Control**: Fine-grained authority management for keepers
- **Backup Custodians**: Secondary guardian system for vault recovery
- **Comprehensive Auditing**: Complete activity logging and chronicle system
- **Crisis Management**: Emergency controls and lockdown capabilities

### Security Features
- **Multi-tier Security**: 5-level security tier system for keepers
- **Access Validation**: Strict permission checks for all operations
- **Operational Status**: Ability to suspend/activate keepers and vaults
- **Crisis Mode**: Emergency lockdown capabilities
- **Authority Management**: Granular permission system

## Contract Structure

### Data Maps

#### Treasure Keepers
```clarity
treasure-keepers: {
  vault-owner: principal,
  keeper-address: principal,
  is-operational: bool,
  established-time: uint,
  last-check: uint,
  security-tier: uint (1-5)
}
```

#### Secured Treasures
```clarity
secured-treasures: {
  vault-owner: principal,
  keeper-id: uint,
  treasure-category: string-ascii 50,
  treasure-worth: uint,
  vault-start: uint,
  is-secured: bool
}
```

#### Keeper Authorities
```clarity
keeper-authorities: {
  authorized: bool,
  authorized-at: uint
}
```

#### Backup Custodians
```clarity
backup-custodians: {
  custodian-address: principal,
  custodian-role: string-ascii 20
}
```

#### Vault Chronicles
```clarity
vault-chronicles: {
  activity-type: string-ascii 50,
  initiated-by: principal,
  recorded-at: uint,
  keeper-id: optional uint,
  chronicle-note: string-ascii 200
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 200 | `err-admin-only` | Operation requires admin privileges |
| 201 | `err-treasure-not-found` | Requested resource not found |
| 202 | `err-access-denied` | Insufficient permissions |
| 203 | `err-insufficient-funds` | Not enough funds for operation |
| 204 | `err-invalid-value` | Invalid parameter value |
| 205 | `err-duplicate-entry` | Resource already exists |
| 206 | `err-keeper-inactive` | Keeper is not operational |
| 207 | `err-lockdown-active` | System is in lockdown mode |
| 208 | `err-invalid-keeper` | Keeper validation failed |

## Public Functions

### Keeper Management

#### `establish-keeper`
```clarity
(establish-keeper (keeper-address principal) (security-tier uint))
```
Creates a new treasure keeper with specified security tier (1-5).

**Parameters:**
- `keeper-address`: Principal address of the keeper
- `security-tier`: Security level (1-5, where 5 is highest)

**Returns:** `(ok keeper-id)` or error

**Requirements:**
- Vault must not be suspended
- Security tier must be between 1-5
- Automatically grants "inspect" authority

#### `toggle-keeper-operations`
```clarity
(toggle-keeper-operations (keeper-id uint))
```
Toggles the operational status of a keeper.

**Access:** Vault owner only

#### `keeper-status-ping`
```clarity
(keeper-status-ping (keeper-id uint))
```
Allows keepers to confirm their operational status.

**Access:** Keeper address only

### Treasure Management

#### `secure-treasure`
```clarity
(secure-treasure (keeper-id uint) (treasure-category string-ascii 50) (treasure-worth uint))
```
Adds a new treasure to vault protection under a specific keeper.

**Parameters:**
- `keeper-id`: ID of the managing keeper
- `treasure-category`: Category description (max 50 chars)
- `treasure-worth`: Numerical value of the treasure

**Returns:** `(ok treasure-id)` or error

#### `toggle-treasure-security`
```clarity
(toggle-treasure-security (treasure-id uint))
```
Toggles the security status of a treasure.

**Access:** Vault owner or assigned keeper

### Authority Management

#### `grant-keeper-authority`
```clarity
(grant-keeper-authority (keeper-id uint) (authority-type string-ascii 20))
```
Grants specific authority to a keeper.

**Access:** Vault owner only

#### `revoke-keeper-authority`
```clarity
(revoke-keeper-authority (keeper-id uint) (authority-type string-ascii 20))
```
Revokes specific authority from a keeper.

**Access:** Vault owner only

### Custodian Management

#### `add-backup-custodian`
```clarity
(add-backup-custodian (custodian-id uint) (custodian-address principal) (custodian-role string-ascii 20))
```
Registers a backup custodian for vault recovery.

### Administrative Functions (Admin Only)

#### `activate-crisis-mode` / `deactivate-crisis-mode`
Emergency controls for system-wide crisis management.

#### `toggle-vault-suspension`
Suspends or resumes vault operations system-wide.

#### `update-lockdown-duration`
```clarity
(update-lockdown-duration (new-duration uint))
```
Updates the lockdown duration (default: 144 blocks ≈ 24 hours).

## Read-Only Functions

### `get-treasure-keeper`
```clarity
(get-treasure-keeper (keeper-id uint))
```
Returns keeper details by ID.

### `get-secured-treasure`
```clarity
(get-secured-treasure (treasure-id uint))
```
Returns treasure details by ID.

### `has-authority`
```clarity
(has-authority (keeper-id uint) (authority-type string-ascii 20))
```
Checks if a keeper has specific authority.

### `get-vault-status`
```clarity
(get-vault-status)
```
Returns comprehensive vault status including:
- Suspension status
- Crisis mode status
- Total keepers and treasures
- Treasury balance

### `get-vault-chronicle`
```clarity
(get-vault-chronicle (chronicle-id uint))
```
Returns activity record by chronicle ID.

### `is-contract-admin`
```clarity
(is-contract-admin (address principal))
```
Checks if address is the contract administrator.

## Usage Examples

### Basic Vault Setup

```clarity
;; 1. Establish a keeper
(contract-call? .vaultkeeper establish-keeper 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u3)

;; 2. Secure a treasure
(contract-call? .vaultkeeper secure-treasure u1 "Digital Art NFT" u1000000)

;; 3. Grant additional authority
(contract-call? .vaultkeeper grant-keeper-authority u1 "transfer")

;; 4. Add backup custodian
(contract-call? .vaultkeeper add-backup-custodian u1 'SP1H1733V5MZ3SZ9XRW9FKYGEZT0JDGEB8Y634C7R "recovery")
```

### Monitoring and Management

```clarity
;; Check vault status
(contract-call? .vaultkeeper get-vault-status)

;; Verify keeper details
(contract-call? .vaultkeeper get-treasure-keeper u1)

;; Check authorities
(contract-call? .vaultkeeper has-authority u1 "inspect")

;; Keeper status ping (from keeper address)
(contract-call? .vaultkeeper keeper-status-ping u1)
```

## Security Considerations

### Access Control
- All operations validate caller permissions
- Strict separation between vault owners, keepers, and admin
- Multi-level authority system prevents unauthorized access

### Operational Security
- Crisis mode for emergency situations
- Vault suspension capabilities
- Keeper operational status tracking
- Comprehensive audit trails

### Best Practices
1. **Regular Status Pings**: Keepers should ping regularly to maintain active status
2. **Authority Management**: Grant minimal necessary permissions
3. **Backup Custodians**: Always maintain backup access routes
4. **Security Tiers**: Use appropriate security levels for different assets
5. **Monitor Chronicles**: Regular audit of vault activities

## Deployment

### Prerequisites
- Stacks blockchain testnet/mainnet access
- Clarity development environment
- Sufficient STX for deployment and operations

### Deployment Steps
1. Compile the contract using Clarity tools
2. Deploy to Stacks network
3. Initialize with appropriate admin address
4. Begin establishing keepers and securing treasures

### Network Configuration
- **Testnet**: Use for development and testing
- **Mainnet**: For production deployment
- Ensure sufficient STX balance for transaction fees

## Integration

### Frontend Integration
The contract can be integrated with web applications using:
- Stacks.js library
- Wallet connections (Hiro Wallet, Xverse, etc.)
- Custom UI for vault management

### API Integration
Read-only functions can be called without transactions for:
- Status monitoring
- Data retrieval
- Authority verification

## Changelog

### Version 1.0
- Initial implementation
- Core keeper and treasure management
- Authority system
- Crisis management features
- Comprehensive chronicling