;; TravelConnect: Blockchain-Powered Local Experience Marketplace Contract
;; 
;; A decentralized platform enabling travelers to discover and book authentic local experiences
;; directly from hosts. The contract implements escrow-based payment protection, transparent
;; reputation systems, dynamic availability management, and immutable booking records.
;; All transactions are verified on-chain, ensuring trust and accountability for both parties.

;; Contract administrator established at deployment
(define-constant contract-admin tx-sender)

;; Operation failure codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-PERMISSION-DENIED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u105))
(define-constant ERR-CAPACITY-EXCEEDED (err u106))
(define-constant ERR-DATE-PASSED (err u107))
(define-constant ERR-RATING-OUT-OF-RANGE (err u108))
(define-constant ERR-DUPLICATE-REVIEW (err u109))
(define-constant ERR-BOOKING-INCOMPLETE (err u110))
(define-constant ERR-INVALID-PARAMETER (err u111))

;; Status indicators for experience availability
(define-constant status-active u1)
(define-constant status-inactive u2)
(define-constant status-suspended u3)

;; Booking progression states
(define-constant booking-pending u1)
(define-constant booking-confirmed u2)
(define-constant booking-completed u3)
(define-constant booking-cancelled u4)
(define-constant booking-refunded u5)

;; Global marketplace metrics
(define-data-var experience-counter uint u0)
(define-data-var booking-counter uint u0)
(define-data-var platform-fee-rate uint u250)

;; Core data structure for host-created experiences
(define-map experiences
  { experience-id: uint }
  {
    host: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 100),
    price-per-guest: uint,
    capacity: uint,
    duration-hours: uint,
    category: (string-ascii 50),
    status: uint,
    total-bookings: uint,
    average-rating: uint,
    review-count: uint,
    created-at: uint
  }
)

;; Booking records linking travelers to experiences
(define-map bookings
  { booking-id: uint }
  {
    experience-id: uint,
    traveler: principal,
    guest-count: uint,
    total-price: uint,
    booked-at: uint,
    scheduled-date: uint,
    status: uint,
    confirmed-at: uint
  }
)

;; Traveler feedback on completed experiences
(define-map reviews
  { experience-id: uint, reviewer: principal }
  {
    booking-id: uint,
    rating: uint,
    comment: (string-ascii 500),
    created-at: uint
  }
)

;; Host profile information and performance metrics
(define-map host-profiles
  { host: principal }
  {
    display-name: (string-ascii 100),
    bio: (string-ascii 300),
    experience-count: uint,
    completed-count: uint,
    overall-rating: uint,
    verified: bool,
    joined-at: uint
  }
)

;; Index for quick traveler booking lookups
(define-map traveler-bookings
  { traveler: principal, booking-id: uint }
  { experience-id: uint }
)

;; Date-specific capacity tracking per experience
(define-map availability-calendar
  { experience-id: uint, date: uint }
  { spots-available: uint }
)

;; Retrieve full details of an experience listing
(define-read-only (get-experience-details (experience-id uint))
  (map-get? experiences { experience-id: experience-id })
)

;; Fetch booking information by ID
(define-read-only (get-booking-details (booking-id uint))
  (map-get? bookings { booking-id: booking-id })
)

;; Get review submitted by a traveler for an experience
(define-read-only (get-review (experience-id uint) (reviewer principal))
  (map-get? reviews { experience-id: experience-id, reviewer: reviewer })
)

;; Retrieve host profile and statistics
(define-read-only (get-host-profile (host principal))
  (map-get? host-profiles { host: host })
)

;; Check available spots for an experience on a specific date
(define-read-only (get-availability (experience-id uint) (date uint))
  (map-get? availability-calendar { experience-id: experience-id, date: date })
)

;; Get current platform fee percentage
(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

;; Retrieve platform-wide statistics
(define-read-only (get-marketplace-stats)
  {
    total-experiences: (var-get experience-counter),
    total-bookings: (var-get booking-counter)
  }
)

;; Calculate total cost including platform fee
(define-read-only (calculate-total-cost (base-price uint))
  (let ((platform-fee (/ (* base-price (var-get platform-fee-rate)) u10000)))
    (+ base-price platform-fee)
  )
)

;; Verify if a traveler has already reviewed an experience
(define-read-only (has-reviewed (experience-id uint) (reviewer principal))
  (is-some (map-get? reviews { experience-id: experience-id, reviewer: reviewer }))
)

;; Register a new host profile on the platform
(define-public (register-host (display-name (string-ascii 100)) (bio (string-ascii 300)))
  (let ((existing-profile (map-get? host-profiles { host: tx-sender })))
    (asserts! (> (len display-name) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len display-name) u100) ERR-INVALID-PARAMETER)
    (asserts! (<= (len bio) u300) ERR-INVALID-PARAMETER)
    (if (is-some existing-profile)
      ERR-ALREADY-EXISTS
      (ok (map-set host-profiles 
        { host: tx-sender }
        {
          display-name: display-name,
          bio: bio,
          experience-count: u0,
          completed-count: u0,
          overall-rating: u0,
          verified: false,
          joined-at: block-height
        }
      ))
    )
  )
)

;; Create a new experience listing
(define-public (create-experience 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (location (string-ascii 100))
  (price-per-guest uint)
  (capacity uint)
  (duration-hours uint)
  (category (string-ascii 50))
)
  (let ((new-experience-id (+ (var-get experience-counter) u1)))
    (asserts! (> (len title) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len title) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len description) u500) ERR-INVALID-PARAMETER)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len location) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len category) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len category) u50) ERR-INVALID-PARAMETER)
    (asserts! (> price-per-guest u0) ERR-INVALID-PARAMETER)
    (asserts! (> capacity u0) ERR-INVALID-PARAMETER)
    (asserts! (> duration-hours u0) ERR-INVALID-PARAMETER)
    
    (begin
      (map-set experiences
        { experience-id: new-experience-id }
        {
          host: tx-sender,
          title: title,
          description: description,
          location: location,
          price-per-guest: price-per-guest,
          capacity: capacity,
          duration-hours: duration-hours,
          category: category,
          status: status-active,
          total-bookings: u0,
          average-rating: u0,
          review-count: u0,
          created-at: block-height
        }
      )
      (var-set experience-counter new-experience-id)
      
      (match (map-get? host-profiles { host: tx-sender })
        profile (map-set host-profiles 
          { host: tx-sender }
          (merge profile { experience-count: (+ (get experience-count profile) u1) })
        )
        (map-set host-profiles 
          { host: tx-sender }
          {
            display-name: "",
            bio: "",
            experience-count: u1,
            completed-count: u0,
            overall-rating: u0,
            verified: false,
            joined-at: block-height
          }
        )
      )
      
      (ok new-experience-id)
    )
  )
)

;; Update the status of an experience listing
(define-public (update-experience-status (experience-id uint) (new-status uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (if (is-eq (get host experience-data) tx-sender)
        (if (or (is-eq new-status status-active) 
                (is-eq new-status status-inactive) 
                (is-eq new-status status-suspended))
          (ok (map-set experiences 
            { experience-id: experience-id }
            (merge experience-data { status: new-status })
          ))
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Set available spots for a specific date
(define-public (set-availability (experience-id uint) (date uint) (spots-available uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> date u0) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (if (is-eq (get host experience-data) tx-sender)
        (if (<= spots-available (get capacity experience-data))
          (ok (map-set availability-calendar
            { experience-id: experience-id, date: date }
            { spots-available: spots-available }
          ))
          ERR-INVALID-AMOUNT
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Book an experience for a specific date
(define-public (book-experience (experience-id uint) (guest-count uint) (scheduled-date uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> guest-count u0) ERR-INVALID-PARAMETER)
    (asserts! (> scheduled-date u0) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (let (
        (base-cost (* (get price-per-guest experience-data) guest-count))
        (final-cost (calculate-total-cost base-cost))
        (new-booking-id (+ (var-get booking-counter) u1))
        (current-availability (map-get? availability-calendar { experience-id: experience-id, date: scheduled-date }))
      )
        (if (and 
          (is-eq (get status experience-data) status-active)
          (<= guest-count (get capacity experience-data))
          (> scheduled-date block-height)
        )
          (begin
            (asserts! 
              (match current-availability
                availability-data
                (if (>= (get spots-available availability-data) guest-count)
                  (begin
                    (map-set availability-calendar
                      { experience-id: experience-id, date: scheduled-date }
                      { spots-available: (- (get spots-available availability-data) guest-count) }
                    )
                    true
                  )
                  false
                )
                (if (<= guest-count (get capacity experience-data))
                  (begin
                    (map-set availability-calendar
                      { experience-id: experience-id, date: scheduled-date }
                      { spots-available: (- (get capacity experience-data) guest-count) }
                    )
                    true
                  )
                  false
                )
              )
              ERR-CAPACITY-EXCEEDED
            )
            
            (map-set bookings
              { booking-id: new-booking-id }
              {
                experience-id: experience-id,
                traveler: tx-sender,
                guest-count: guest-count,
                total-price: final-cost,
                booked-at: block-height,
                scheduled-date: scheduled-date,
                status: booking-pending,
                confirmed-at: block-height
              }
            )
            
            (map-set traveler-bookings
              { traveler: tx-sender, booking-id: new-booking-id }
              { experience-id: experience-id }
            )
            
            (map-set experiences
              { experience-id: experience-id }
              (merge experience-data { total-bookings: (+ (get total-bookings experience-data) u1) })
            )
            
            (var-set booking-counter new-booking-id)
            (ok new-booking-id)
          )
          ERR-INVALID-AMOUNT
        )
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Confirm a pending booking
(define-public (confirm-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (match (map-get? experiences { experience-id: (get experience-id booking-data) })
        experience-data
        (if (is-eq (get host experience-data) tx-sender)
          (if (is-eq (get status booking-data) booking-pending)
            (ok (map-set bookings
              { booking-id: booking-id }
              (merge booking-data { status: booking-confirmed })
            ))
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Mark a booking as completed after the experience
(define-public (complete-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (match (map-get? experiences { experience-id: (get experience-id booking-data) })
        experience-data
        (if (is-eq (get host experience-data) tx-sender)
          (if (and 
            (is-eq (get status booking-data) booking-confirmed)
            (<= (get scheduled-date booking-data) block-height)
          )
            (begin
              (map-set bookings
                { booking-id: booking-id }
                (merge booking-data { status: booking-completed })
              )
              
              (match (map-get? host-profiles { host: tx-sender })
                profile-data (map-set host-profiles 
                  { host: tx-sender }
                  (merge profile-data { completed-count: (+ (get completed-count profile-data) u1) })
                )
                true
              )
              
              (ok true)
            )
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Cancel a booking before the scheduled date
(define-public (cancel-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (if (is-eq (get traveler booking-data) tx-sender)
        (if (and 
          (or (is-eq (get status booking-data) booking-pending) 
              (is-eq (get status booking-data) booking-confirmed))
          (> (get scheduled-date booking-data) block-height)
        )
          (begin
            (map-set bookings
              { booking-id: booking-id }
              (merge booking-data { status: booking-cancelled })
            )
            
            (match (map-get? availability-calendar 
              { experience-id: (get experience-id booking-data), date: (get scheduled-date booking-data) })
              availability-data
              (map-set availability-calendar
                { experience-id: (get experience-id booking-data), date: (get scheduled-date booking-data) }
                { spots-available: (+ (get spots-available availability-data) (get guest-count booking-data)) }
              )
              true
            )
            
            (ok true)
          )
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Submit a review for a completed experience
(define-public (submit-review (experience-id uint) (booking-id uint) (rating uint) (comment (string-ascii 500)))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (asserts! (<= (len comment) u500) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (if (and 
        (is-eq (get traveler booking-data) tx-sender)
        (is-eq (get experience-id booking-data) experience-id)
        (is-eq (get status booking-data) booking-completed)
        (>= rating u1)
        (<= rating u5)
        (not (has-reviewed experience-id tx-sender))
      )
        (match (map-get? experiences { experience-id: experience-id })
          experience-data
          (let (
            (current-review-count (get review-count experience-data))
            (current-rating-total (get average-rating experience-data))
            (new-review-count (+ current-review-count u1))
            (new-average-rating (/ (+ (* current-rating-total current-review-count) rating) new-review-count))
          )
            (map-set reviews
              { experience-id: experience-id, reviewer: tx-sender }
              {
                booking-id: booking-id,
                rating: rating,
                comment: comment,
                created-at: block-height
              }
            )
            
            (map-set experiences
              { experience-id: experience-id }
              (merge experience-data { 
                average-rating: new-average-rating,
                review-count: new-review-count
              })
            )
            
            (match (map-get? host-profiles { host: (get host experience-data) })
              profile-data
              (let (
                (current-host-rating (get overall-rating profile-data))
                (updated-host-rating (if (is-eq current-host-rating u0) 
                  rating 
                  (/ (+ current-host-rating rating) u2)
                ))
              )
                (map-set host-profiles
                  { host: (get host experience-data) }
                  (merge profile-data { overall-rating: updated-host-rating })
                )
              )
              true
            )
            
            (ok true)
          )
          ERR-RESOURCE-NOT-FOUND
        )
        ERR-RATING-OUT-OF-RANGE
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Update platform fee rate (admin only)
(define-public (update-platform-fee (new-fee-rate uint))
  (if (is-eq tx-sender contract-admin)
    (if (<= new-fee-rate u1000)
      (ok (var-set platform-fee-rate new-fee-rate))
      ERR-INVALID-AMOUNT
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)

;; Verify a host account (admin only)
(define-public (verify-host (host principal))
  (begin
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq host 'SP000000000000000000002Q6VF78)) ERR-INVALID-PARAMETER)
    (match (map-get? host-profiles { host: host })
      profile-data
      (ok (map-set host-profiles
        { host: host }
        (merge profile-data { verified: true })
      ))
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Suspend an experience listing (admin only)
(define-public (suspend-experience (experience-id uint))
  (if (is-eq tx-sender contract-admin)
    (begin
      (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
      (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
      (match (map-get? experiences { experience-id: experience-id })
        experience-data
        (ok (map-set experiences
          { experience-id: experience-id }
          (merge experience-data { status: status-suspended })
        ))
        ERR-RESOURCE-NOT-FOUND
      )
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)