# Vacation Booking Smart Contract

A decentralized vacation rental booking system built on the Stacks blockchain using Clarity smart contracts. This contract enables property owners to list their properties and renters to book stays with transparent, trustless payments.

## Features

- **Property Management**: List and delist vacation rental properties
- **Booking System**: Request and confirm bookings with automatic payment processing
- **Availability Tracking**: Prevent double-booking with on-chain calendar management
- **Check-in System**: Track guest arrivals with on-chain verification
- **Transparent Pricing**: Clear per-day pricing in micro-STX

## Contract Overview

### Data Structures

#### Properties
Each property contains:
- `owner`: Principal address of the property owner
- `price-per-day`: Daily rental cost in micro-STX
- `description`: Property description (max 256 characters)
- `is-listed`: Boolean flag for availability status

#### Bookings
Each booking contains:
- `property-id`: Reference to the booked property
- `renter`: Principal address of the guest
- `start-block`: Blockchain height when stay begins
- `end-block`: Blockchain height when stay ends
- `total-cost`: Total payment amount in micro-STX
- `is-confirmed`: Payment confirmation status
- `is-checked-in`: Guest arrival status

## Functions

### Property Owner Functions

#### `list-property`
```clarity
(list-property (price-per-day uint) (description (string-utf8 256)))
```
Lists a new property for rent.

**Parameters:**
- `price-per-day`: Cost in micro-STX for one day's rent
- `description`: Property description

**Returns:** Property ID

**Example:**
```clarity
(contract-call? .vacation-booking-v1 list-property u1000000 u"Beautiful beachfront villa")
```

#### `delist-property`
```clarity
(delist-property (property-id uint))
```
Removes a property from active listings (prevents new bookings).

**Parameters:**
- `property-id`: The ID of the property to delist

**Returns:** Success boolean

**Authorization:** Only property owner can delist

### Renter Functions

#### `request-booking`
```clarity
(request-booking (property-id uint) (start-offset-days uint) (duration-days uint))
```
Creates a booking and transfers payment to property owner.

**Parameters:**
- `property-id`: The property to book
- `start-offset-days`: Days from now when booking starts
- `duration-days`: Length of stay in days

**Returns:** Booking ID

**Example:**
```clarity
;; Book property #1 starting in 7 days for 5 nights
(contract-call? .vacation-booking-v1 request-booking u1 u7 u5)
```

**Payment:** Automatically transfers `duration-days * price-per-day` STX to property owner

#### `check-in`
```clarity
(check-in (booking-id uint))
```
Records guest arrival at the property.

**Parameters:**
- `booking-id`: The booking to check in

**Returns:** Success boolean

**Requirements:**
- Must be called by the renter
- Can only check in on or after start date
- Cannot check in twice

### Read-Only Functions

#### `get-property-info`
```clarity
(get-property-info (property-id uint))
```
Retrieves property details.

**Returns:** Property object or none

#### `get-booking-info`
```clarity
(get-booking-info (booking-id uint))
```
Retrieves booking details.

**Returns:** Booking object or none

#### `is-block-booked`
```clarity
(is-block-booked (property-id uint) (block-height-to-check uint))
```
Checks if a specific block height is booked for a property.

**Returns:** Boolean

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED | Caller lacks permission for this action |
| u101 | ERR-PROPERTY-NOT-FOUND | Property ID does not exist |
| u102 | ERR-BOOKING-NOT-FOUND | Booking ID does not exist |
| u103 | ERR-DATES-UNAVAILABLE | Requested dates are already booked |
| u104 | ERR-INVALID-DATES | Invalid date range provided |
| u105 | ERR-INCORRECT-PAYMENT | Payment amount incorrect |
| u106 | ERR-BOOKING-NOT-CONFIRMED | Booking not confirmed |
| u107 | ERR-ALREADY-CHECKED-IN | Guest already checked in |
| u108 | ERR-PROPERTY-NOT-LISTED | Property not available for booking |
| u109 | ERR-TOO-EARLY-TO-CHECK-IN | Check-in date not yet reached |

## Constants

- `BLOCKS-PER-DAY`: 144 (approximate Stacks blocks per day)

## Usage Example

### Complete Booking Flow

```clarity
;; 1. Property owner lists their property
(contract-call? .vacation-booking-v1 list-property u2000000 u"Mountain cabin with lake view")
;; Returns: (ok u1) - Property ID 1

;; 2. Renter books the property
(contract-call? .vacation-booking-v1 request-booking u1 u14 u3)
;; Returns: (ok u1) - Booking ID 1
;; Transfers 6000000 micro-STX (3 days * 2000000) to owner

;; 3. Check property details
(contract-call? .vacation-booking-v1 get-property-info u1)

;; 4. After 14 days, renter checks in
(contract-call? .vacation-booking-v1 check-in u1)
;; Returns: (ok true)

;; 5. Owner can delist property if needed
(contract-call? .vacation-booking-v1 delist-property u1)
```

## Development

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher

### Testing

Run the Clarity checker:
```bash
clarinet check
```

Run tests:
```bash
clarinet test
```

### Deployment

1. Configure your deployment settings in `Clarinet.toml`
2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Limitations & Future Improvements

### Current Limitations

1. **Simplified Calendar**: The current implementation only checks start and end blocks for availability. A production version should iterate through all blocks in the booking period.

2. **No Cancellations**: There's no cancellation or refund mechanism implemented.

3. **No Reviews**: No rating or review system for properties or guests.

4. **Basic Payment**: Payment is immediate and final with no escrow or dispute resolution.

### Potential Enhancements

- Implement full date range iteration for comprehensive availability checking
- Add cancellation policy with partial refunds
- Implement escrow system with dispute resolution
- Add property reviews and ratings
- Support for multiple payment tokens
- Implement damage deposits
- Add property images (via IPFS integration)
- Multi-property discounts
- Seasonal pricing variations

## Security Considerations

- All payments are atomic and non-reversible
- Only property owners can delist their properties
- Only renters can check in to their bookings
- Double-booking prevention through on-chain calendar
- All state changes are permanent and transparent on-chain

## License

MIT License - Feel free to use and modify for your projects.

## Contributing

Contributions are welcome! Please ensure all changes pass `clarinet check` before submitting.

## Support

For issues or questions, please open an issue in the repository.