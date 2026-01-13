# TravelConnect Smart Contract

## Overview

TravelConnect is a decentralized marketplace built on the Stacks blockchain that connects travelers with local experience hosts. The platform enables direct booking of authentic local experiences with built-in escrow protection, transparent reputation systems, and immutable booking records.

## Features

### Core Functionality

- **Experience Listings**: Hosts can create and manage local experience offerings
- **Booking Management**: Travelers can book experiences with automatic availability tracking
- **Escrow Protection**: Platform fee handling and payment security
- **Reputation System**: Review and rating system for completed experiences
- **Host Profiles**: Comprehensive host information and performance metrics
- **Availability Calendar**: Date-specific capacity management
- **Status Management**: Dynamic control over experience and booking states

### Key Capabilities

- Decentralized peer-to-peer marketplace
- On-chain verification of all transactions
- Transparent fee structure
- Automated capacity tracking
- Immutable booking records
- Host verification system

## Contract Architecture

### Data Structures

#### Experiences Map
Stores all experience listings with the following attributes:
- Host principal
- Title, description, location, category
- Pricing and capacity information
- Duration in hours
- Status (active, inactive, suspended)
- Performance metrics (bookings, ratings, reviews)
- Creation timestamp

#### Bookings Map
Records all booking transactions:
- Associated experience ID
- Traveler principal
- Guest count and total price
- Booking and scheduled dates
- Status progression
- Confirmation timestamp

#### Reviews Map
Maintains traveler feedback:
- Rating (1-5 scale)
- Written comment
- Associated booking ID
- Creation timestamp

#### Host Profiles Map
Tracks host information and performance:
- Display name and biography
- Experience and completion counts
- Overall rating
- Verification status
- Join date

#### Availability Calendar Map
Manages date-specific capacity:
- Experience ID and date combination
- Available spots remaining

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS` (100): Admin-only function access violation
- `ERR-RESOURCE-NOT-FOUND` (101): Requested resource does not exist
- `ERR-PERMISSION-DENIED` (102): User lacks required permissions
- `ERR-INVALID-AMOUNT` (103): Invalid numeric value provided
- `ERR-ALREADY-EXISTS` (104): Resource already exists
- `ERR-INVALID-STATUS-TRANSITION` (105): Illegal status change attempted
- `ERR-CAPACITY-EXCEEDED` (106): Booking exceeds available capacity
- `ERR-DATE-PASSED` (107): Action attempted on past date
- `ERR-RATING-OUT-OF-RANGE` (108): Rating not between 1-5
- `ERR-DUPLICATE-REVIEW` (109): User already reviewed this experience
- `ERR-BOOKING-INCOMPLETE` (110): Booking not in completed state
- `ERR-INVALID-PARAMETER` (111): Invalid parameter provided

### Status Values

**Experience Status:**
- `status-active` (1): Available for booking
- `status-inactive` (2): Temporarily unavailable
- `status-suspended` (3): Administratively suspended

**Booking Status:**
- `booking-pending` (1): Awaiting host confirmation
- `booking-confirmed` (2): Confirmed by host
- `booking-completed` (3): Experience finished
- `booking-cancelled` (4): Cancelled by traveler
- `booking-refunded` (5): Refunded to traveler

## Public Functions

### Host Operations

#### register-host
```clarity
(register-host (display-name (string-ascii 100)) (bio (string-ascii 300)))
```
Creates a new host profile on the platform.

**Parameters:**
- `display-name`: Public name for the host (1-100 characters)
- `bio`: Host biography (up to 300 characters)

**Returns:** OK on success, error if profile already exists or invalid parameters

#### create-experience
```clarity
(create-experience 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (location (string-ascii 100))
  (price-per-guest uint)
  (capacity uint)
  (duration-hours uint)
  (category (string-ascii 50)))
```
Lists a new experience offering.

**Parameters:**
- `title`: Experience name (1-100 characters)
- `description`: Detailed description (1-500 characters)
- `location`: Where the experience takes place (1-100 characters)
- `price-per-guest`: Base price per participant
- `capacity`: Maximum number of guests
- `duration-hours`: Length of experience
- `category`: Experience category (1-50 characters)

**Returns:** New experience ID on success

#### update-experience-status
```clarity
(update-experience-status (experience-id uint) (new-status uint))
```
Changes the availability status of an experience.

**Restrictions:** Only the host can update their own experiences

#### set-availability
```clarity
(set-availability (experience-id uint) (date uint) (spots-available uint))
```
Sets available capacity for a specific date.

**Restrictions:** Only the host can set availability, spots cannot exceed total capacity

#### confirm-booking
```clarity
(confirm-booking (booking-id uint))
```
Confirms a pending booking request.

**Restrictions:** Only the experience host can confirm bookings

#### complete-booking
```clarity
(complete-booking (booking-id uint))
```
Marks a booking as completed after the scheduled date.

**Restrictions:** Only the host can complete bookings, must be after scheduled date

### Traveler Operations

#### book-experience
```clarity
(book-experience (experience-id uint) (guest-count uint) (scheduled-date uint))
```
Creates a new booking for an experience.

**Requirements:**
- Experience must be active
- Scheduled date must be in the future
- Sufficient capacity must be available
- Guest count must be within experience capacity

**Returns:** New booking ID on success

#### cancel-booking
```clarity
(cancel-booking (booking-id uint))
```
Cancels a pending or confirmed booking.

**Requirements:**
- Must be called by the traveler who made the booking
- Can only cancel before the scheduled date
- Automatically restores availability

#### submit-review
```clarity
(submit-review (experience-id uint) (booking-id uint) (rating uint) (comment (string-ascii 500)))
```
Submits a review for a completed experience.

**Requirements:**
- Booking must be in completed status
- Rating must be between 1-5
- Traveler can only review each experience once
- Comment limited to 500 characters

**Effects:**
- Updates experience average rating
- Updates host overall rating
- Creates permanent review record

### Administrative Functions

#### update-platform-fee
```clarity
(update-platform-fee (new-fee-rate uint))
```
Adjusts the platform fee percentage.

**Restrictions:** Admin only, maximum 10% (1000 basis points)

#### verify-host
```clarity
(verify-host (host principal))
```
Grants verification status to a host.

**Restrictions:** Admin only

#### suspend-experience
```clarity
(suspend-experience (experience-id uint))
```
Administratively suspends an experience listing.

**Restrictions:** Admin only

## Read-Only Functions

### Query Functions

- `get-experience-details`: Retrieves complete experience information
- `get-booking-details`: Fetches booking record
- `get-review`: Returns review by specific traveler
- `get-host-profile`: Gets host profile data
- `get-availability`: Checks available spots for a date
- `get-platform-fee-rate`: Returns current platform fee percentage
- `get-marketplace-stats`: Provides platform-wide statistics
- `calculate-total-cost`: Computes total price including fees
- `has-reviewed`: Checks if traveler reviewed an experience

## Usage Examples

### Creating an Experience

```clarity
;; Register as a host first
(contract-call? .travelconnect register-host "Local Food Expert" "Passionate about sharing authentic cuisine")

;; Create an experience
(contract-call? .travelconnect create-experience
  "Traditional Cooking Class"
  "Learn to cook authentic local dishes with fresh market ingredients"
  "Downtown Market District"
  u50000000 ;; 50 STX per guest
  u8        ;; Maximum 8 guests
  u4        ;; 4 hours duration
  "Food & Cooking")
```

### Booking an Experience

```clarity
;; Book experience ID 1 for 2 guests on block height 1000
(contract-call? .travelconnect book-experience u1 u2 u1000)
```

### Submitting a Review

```clarity
;; Review experience after completion
(contract-call? .travelconnect submit-review 
  u1  ;; experience-id
  u1  ;; booking-id
  u5  ;; 5-star rating
  "Amazing experience! Highly recommend.")
```

## Platform Fee Structure

The platform charges a configurable fee on all bookings, currently set at 2.5% (250 basis points). The fee is automatically calculated and included in the total booking price.

**Calculation:**
```
Total Cost = (Base Price × Guest Count) + Platform Fee
Platform Fee = (Base Price × Guest Count) × (Fee Rate / 10000)
```

## Security Considerations

- All monetary transactions should implement proper STX transfer logic
- Host and traveler permissions are strictly enforced
- Status transitions follow predefined rules
- Past dates cannot be booked
- Capacity limits are automatically enforced
- Reviews are immutable once submitted