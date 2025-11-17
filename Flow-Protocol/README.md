# Programmable Payment Stream Protocol

A Clarity smart contract that enables continuous fund distribution using mathematical curves with configurable time intervals and precision-based calculations for real-time payment flows on the Stacks blockchain.

## Overview

The Programmable Payment Stream Protocol allows users to create payment streams that distribute funds over time according to various mathematical distribution curves. This enables use cases such as salary streaming, vesting schedules, subscription payments, and other time-based payment scenarios.

## Key Features

- Multiple distribution curve types (linear, exponential, logarithmic, sigmoid)
- Configurable time intervals (second, minute, hour, day)
- Precision-based calculations using micro-precision factor (10^6)
- Real-time withdrawable amount calculations
- Stream management (create, withdraw, terminate)
- Emergency termination by contract owner
- Comprehensive input validation

## Contract Architecture

### Data Structures

**payment-streams**
Stores complete stream configuration and state for each payment stream.

Fields:
- `stream-creator`: Principal who created the stream
- `payment-recipient`: Principal who receives payments
- `total-stream-amount`: Total amount to be distributed
- `distribution-rate-per-interval`: Payment rate per time interval
- `time-unit-interval`: Duration of each interval in seconds
- `stream-start-time`: Block height when stream started
- `stream-end-time`: Block height when stream ends
- `distribution-curve-type`: Type of distribution curve (1-4)
- `curve-adjustment-parameter`: Parameter for curve calculations
- `total-withdrawn-amount`: Amount already withdrawn
- `stream-active-status`: Whether stream is currently active
- `stream-creation-time`: Block height when stream was created

**stream-deposit-balances**
Tracks total deposited amounts for each stream.

Fields:
- `total-deposited-amount`: Total amount deposited to the stream

### Distribution Curves

**Linear (curve-linear = 1)**
Constant payment rate over time. Amount distributed is proportional to time elapsed.

**Exponential (curve-exponential = 2)**
Accelerating payment rate. Distribution increases exponentially over time based on the curve parameter.

**Logarithmic (curve-logarithmic = 3)**
Decelerating payment rate. Distribution increases logarithmically, with larger payments early and smaller payments later.

**Sigmoid (curve-sigmoid = 4)**
S-curve distribution. Slow start, accelerated middle period, and slow finish.

### Time Intervals

- `interval-second` (1): Per-second distribution
- `interval-minute` (60): Per-minute distribution
- `interval-hour` (3600): Per-hour distribution
- `interval-day` (86400): Per-day distribution

## Public Functions

### create-payment-stream

Creates a new payment stream with specified parameters.

Parameters:
- `recipient-address` (principal): Address that will receive payments
- `stream-total-amount` (uint): Total amount to distribute
- `payment-rate-per-interval` (uint): Payment rate per interval
- `interval-time-unit` (uint): Time interval constant (1, 60, 3600, or 86400)
- `total-duration-intervals` (uint): Number of intervals for stream duration
- `distribution-curve-type` (uint): Curve type constant (1-4)
- `curve-param` (uint): Parameter for curve calculations (must be > 0 for non-linear curves)

Returns:
- `(ok uint)`: Stream ID on success
- Error codes on failure

Validations:
- Recipient cannot be tx-sender or contract
- Time interval must be valid constant
- All amounts must be greater than zero
- Curve type must be valid
- Curve parameter must be positive for non-linear curves
- Stream ID must not already exist

### withdraw-stream-payment

Withdraws available funds from a payment stream.

Parameters:
- `stream-identifier` (uint): ID of the stream
- `withdrawal-amount` (uint): Amount to withdraw

Returns:
- `(ok uint)`: Withdrawn amount on success
- Error codes on failure

Validations:
- Stream must exist
- Caller must be payment recipient
- Stream must be active
- Withdrawal amount must not exceed available funds

### terminate-payment-stream

Terminates a payment stream (only stream creator can call).

Parameters:
- `stream-identifier` (uint): ID of the stream

Returns:
- `(ok true)`: Success
- Error codes on failure

Validations:
- Stream must exist
- Caller must be stream creator
- Stream must be active

### emergency-terminate-stream

Emergency termination by contract owner only.

Parameters:
- `stream-identifier` (uint): ID of the stream

Returns:
- `(ok true)`: Success
- Error codes on failure

Validations:
- Caller must be contract owner
- Stream must exist

## Read-Only Functions

### get-withdrawable-amount

Calculates the currently withdrawable amount for a stream.

Parameters:
- `stream-identifier` (uint): ID of the stream

Returns:
- `(ok uint)`: Available amount
- `ERR-STREAM-NOT-FOUND` if stream does not exist

### get-complete-stream-info

Retrieves complete information about a stream including current state.

Parameters:
- `stream-identifier` (uint): ID of the stream

Returns:
- `(ok { stream-data, available-amount, is-ended, current-time })`
- `ERR-STREAM-NOT-FOUND` if stream does not exist

### get-distribution-rate-breakdown

Calculates distribution rates across different time units.

Parameters:
- `stream-identifier` (uint): ID of the stream

Returns:
- `(ok { rate-per-second, rate-per-minute, rate-per-hour, rate-per-day })`
- `ERR-STREAM-NOT-FOUND` if stream does not exist

### get-streams-for-recipient

Placeholder function for querying streams by recipient (requires indexing).

Parameters:
- `recipient-address` (principal): Recipient address

Returns:
- `(ok u0)`: Currently returns 0 as indexing is not implemented

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS` (100): Caller not authorized for this operation
- `ERR-STREAM-NOT-FOUND` (101): Stream ID does not exist
- `ERR-INSUFFICIENT-BALANCE` (102): Insufficient funds available for withdrawal
- `ERR-INVALID-PARAMETERS` (103): Invalid parameter values provided
- `ERR-STREAM-ALREADY-EXISTS` (104): Stream ID already exists
- `ERR-STREAM-ENDED` (105): Stream has been terminated
- `ERR-INVALID-CURVE-TYPE` (106): Invalid distribution curve type
- `ERR-INVALID-RECIPIENT` (107): Invalid recipient address
- `ERR-INVALID-TIME-INTERVAL` (108): Invalid time interval constant
- `ERR-INVALID-STREAM-ID` (109): Stream ID validation failed

## Constants

**Precision**
- `precision-multiplier`: 1,000,000 (10^6) for micro-precision calculations

**Time Intervals**
- `interval-second`: 1
- `interval-minute`: 60
- `interval-hour`: 3,600
- `interval-day`: 86,400

**Curve Types**
- `curve-linear`: 1
- `curve-exponential`: 2
- `curve-logarithmic`: 3
- `curve-sigmoid`: 4