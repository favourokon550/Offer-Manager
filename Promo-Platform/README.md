# Voucher Discount Management System Contract

A blockchain-based smart contract for creating and managing promotional discount campaigns with comprehensive tracking, access controls, and analytics capabilities.

## Overview

This smart contract enables businesses to create flexible discount voucher campaigns on the blockchain with support for percentage-based or fixed-amount discounts, expiration dates, usage limits, minimum purchase requirements, and granular user access controls.

## Features

### Campaign Management
- Create voucher campaigns with customizable parameters
- Support for two discount types: percentage-based and fixed-amount
- Configurable expiration dates and usage limits
- Minimum purchase amount requirements
- Activate and deactivate campaigns
- Extend campaign expiration dates
- Reset usage counters
- Update minimum purchase requirements

### Access Control
- Owner-only administrative functions
- Per-user access control for restricted campaigns
- Transferable contract ownership
- Comprehensive audit logging

### User Features
- Redeem vouchers with automatic discount calculation
- Preview discount amounts before redemption
- Check eligibility status
- View redemption history
- Track campaign statistics

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS` (100): Caller lacks required permissions
- `ERR-VOUCHER-NOT-FOUND` (101): Campaign code does not exist
- `ERR-CAMPAIGN-EXPIRED` (102): Campaign has passed expiration date
- `ERR-USAGE-LIMIT-REACHED` (103): Maximum redemptions reached
- `ERR-INVALID-PARAMETERS` (104): Input validation failed
- `ERR-VOUCHER-ALREADY-EXISTS` (105): Campaign code already in use
- `ERR-ACCESS-DENIED` (106): User lacks access to restricted campaign
- `ERR-CAMPAIGN-INACTIVE` (107): Campaign is deactivated
- `ERR-MINIMUM-PURCHASE-NOT-MET` (108): Purchase amount below minimum

### Discount Types
- `discount-type-percentage` (0): Percentage-based discount
- `discount-type-fixed` (1): Fixed-amount discount

### Configuration
- `no-usage-limit` (0): Indicates unlimited redemptions
- `min-discount-value` (0): Minimum allowed discount value
- `max-percentage-value` (100): Maximum percentage discount
- `max-batch-size` (200): Maximum batch operation size

## Data Structures

### Campaign Data
```clarity
{
  discount-amount: uint,
  expires-at-block: uint,
  max-uses: uint,
  times-used: uint,
  min-purchase: uint,
  is-active: bool,
  discount-type: uint,
  started-at-block: uint,
  created-by: principal
}
```

### User Redemption History
```clarity
{
  redemption-count: uint,
  first-used-block: uint,
  last-used-block: uint
}
```

### Access Control Record
```clarity
{
  has-access: bool,
  granted-at-block: uint,
  granted-by: principal
}
```

## Public Functions

### Administrative Functions

#### create-campaign
Creates a new voucher campaign.

**Parameters:**
- `code` (string-ascii 32): Unique campaign identifier
- `type-id` (uint): Discount type (0 for percentage, 1 for fixed)
- `amount` (uint): Discount value (1-100 for percentage, any positive for fixed)
- `duration` (uint): Campaign duration in blocks
- `usage-limit` (uint): Maximum redemptions (0 for unlimited)
- `min-purchase` (uint): Minimum purchase amount required

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### set-user-access
Grant or revoke user access to a campaign.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `user` (principal): User address
- `grant-access` (bool): True to grant, false to revoke

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### deactivate-campaign
Temporarily disable a campaign.

**Parameters:**
- `code` (string-ascii 32): Campaign code

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### activate-campaign
Reactivate a disabled campaign.

**Parameters:**
- `code` (string-ascii 32): Campaign code

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### reset-usage-count
Reset the redemption counter for a campaign.

**Parameters:**
- `code` (string-ascii 32): Campaign code

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### extend-expiration
Extend campaign expiration by specified blocks.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `additional-blocks` (uint): Blocks to add to expiration

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### update-min-purchase
Update minimum purchase requirement.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `new-amount` (uint): New minimum purchase amount

**Returns:** `(ok true)` on success

**Authorization:** Contract owner only

#### transfer-ownership
Transfer contract ownership to new address.

**Parameters:**
- `new-owner` (principal): New owner address

**Returns:** `(ok true)` on success

**Authorization:** Current owner only

### User Functions

#### redeem-voucher
Redeem a voucher and receive discount amount.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `purchase-amount` (uint): Purchase amount in base units

**Returns:** `(ok discount-amount)` with calculated discount

**Validations:**
- Campaign must be active and not expired
- Usage limit not reached
- Meets minimum purchase requirement
- User has access (if restricted)

## Read-Only Functions

#### get-campaign-info
Retrieve complete campaign information and statistics.

**Parameters:**
- `code` (string-ascii 32): Campaign code

**Returns:** Campaign details including usage percentage and blocks until expiry

#### check-eligibility
Check if user can redeem a voucher.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `user` (principal): User address
- `purchase-amount` (uint): Intended purchase amount

**Returns:** Eligibility status with detailed breakdown

#### get-user-history
Get user's redemption history for a campaign.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `user` (principal): User address

**Returns:** Redemption count and timestamp data

#### preview-discount
Calculate discount without redeeming.

**Parameters:**
- `code` (string-ascii 32): Campaign code
- `purchase-amount` (uint): Purchase amount

**Returns:** Discount amount, final price, and effective discount rate

#### get-platform-stats
Get platform-wide statistics.

**Returns:** Owner address, total campaigns, total redemptions, current block

#### get-audit-log
Retrieve audit log entry.

**Parameters:**
- `log-block` (uint): Block height of log entry
- `admin` (principal): Admin who performed action

**Returns:** Audit log details if exists

## Usage Examples

### Creating a Percentage Discount Campaign
```clarity
(contract-call? .voucher-system create-campaign
  "SUMMER2024"
  u0          ;; percentage type
  u20         ;; 20% discount
  u144000     ;; ~1000 days
  u1000       ;; max 1000 uses
  u50000000   ;; minimum purchase 50 tokens
)
```

### Creating a Fixed Discount Campaign
```clarity
(contract-call? .voucher-system create-campaign
  "FIXED50"
  u1          ;; fixed type
  u50000000   ;; 50 tokens discount
  u14400      ;; ~100 days
  u0          ;; unlimited uses
  u100000000  ;; minimum purchase 100 tokens
)
```

### Redeeming a Voucher
```clarity
(contract-call? .voucher-system redeem-voucher
  "SUMMER2024"
  u100000000  ;; purchase amount
)
```

### Checking Eligibility
```clarity
(contract-call? .voucher-system check-eligibility
  "SUMMER2024"
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u100000000
)
```

## Security Considerations

- All administrative functions require owner authorization
- Input validation on all parameters
- Access control enforcement for restricted campaigns
- Audit logging for administrative actions
- Prevention of duplicate campaign codes
- Automatic expiration enforcement
- Usage limit enforcement

## Best Practices

1. Set appropriate usage limits to prevent abuse
2. Use reasonable expiration dates
3. Implement access controls for exclusive campaigns
4. Monitor audit logs regularly
5. Preview discounts before redemption
6. Check eligibility before attempting redemption
7. Keep minimum purchase amounts reasonable