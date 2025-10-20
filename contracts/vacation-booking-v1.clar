;; vacation-booking-v1
;; This contract manages vacation rental bookings. Property owners can list properties,
;; manage availability, and accept bookings. Renters can book properties and make payments.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Errors
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROPERTY-NOT-FOUND (err u101))
(define-constant ERR-BOOKING-NOT-FOUND (err u102))
(define-constant ERR-DATES-UNAVAILABLE (err u103))
(define-constant ERR-INVALID-DATES (err u104))
(define-constant ERR-INCORRECT-PAYMENT (err u105))
(define-constant ERR-BOOKING-NOT-CONFIRMED (err u106))
(define-constant ERR-ALREADY-CHECKED-IN (err u107))
(define-constant ERR-PROPERTY-NOT-LISTED (err u108))
(define-constant ERR-TOO-EARLY-TO-CHECK-IN (err u109))

(define-constant BLOCKS-PER-DAY u144) ;; Stacks blocks per day (approx)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Structures and Maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Represents a listed property
(define-map properties uint {
  owner: principal,
  price-per-day: uint,
  description: (string-utf8 256),
  is-listed: bool
})
(define-data-var property-counter uint u0)

;; Represents a single booking
(define-map bookings uint {
  property-id: uint,
  renter: principal,
  start-block: uint,
  end-block: uint,
  total-cost: uint,
  is-confirmed: bool,
  is-checked-in: bool
})
(define-data-var booking-counter uint u0)

;; Tracks booked blocks for each property to prevent double booking
(define-map property-calendar {property-id: uint, block: uint} principal)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Private Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Checks if dates are available for booking
;; @param property-id: The property to check
;; @param start-block: Start block of the booking
;; @param end-block: End block of the booking
;; @returns bool - true if available, false otherwise
(define-private (check-availability (property-id uint) (start-block uint) (end-block uint))
  (begin
    (asserts! (> end-block start-block) false)
    (and 
      (is-none (map-get? property-calendar {property-id: property-id, block: start-block}))
      (is-none (map-get? property-calendar {property-id: property-id, block: end-block}))
    )
  )
)

;; @desc Books the dates in the calendar
;; @param property-id: The property to book
;; @param start-block: Start block of the booking
;; @param end-block: End block of the booking
;; @param renter: The principal booking the property
;; @returns (response bool uint)
(define-private (book-dates (property-id uint) (start-block uint) (end-block uint) (renter principal))
  (begin
    (map-set property-calendar {property-id: property-id, block: start-block} renter)
    (map-set property-calendar {property-id: property-id, block: end-block} renter)
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public: Property Owner Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Lists a new property for rent
;; @param price-per-day: Cost in micro-STX for one day's rent
;; @param description: A description of the property
;; @returns (response uint uint)
(define-public (list-property (price-per-day uint) (description (string-utf8 256)))
  (let ((property-id (+ (var-get property-counter) u1)))
    (map-set properties property-id {
      owner: tx-sender,
      price-per-day: price-per-day,
      description: description,
      is-listed: true
    })
    (var-set property-counter property-id)
    (ok property-id)
  )
)

;; @desc Delists a property, making it unavailable for new bookings
;; @param property-id: The ID of the property to delist
;; @returns (response bool uint)
(define-public (delist-property (property-id uint))
  (let ((property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner property)) ERR-UNAUTHORIZED)
    (map-set properties property-id (merge property {is-listed: false}))
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public: Renter Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Creates a booking request and pays for the stay
;; @param property-id: The ID of the property to book
;; @param start-offset-days: How many days from now the booking should start
;; @param duration-days: The number of days for the booking
;; @returns (response uint uint)
(define-public (request-booking (property-id uint) (start-offset-days uint) (duration-days uint))
  (let (
    (property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND))
    (start-block (+ block-height (* start-offset-days BLOCKS-PER-DAY)))
    (end-block (+ start-block (* duration-days BLOCKS-PER-DAY)))
    (total-cost (* duration-days (get price-per-day property)))
    (property-owner (get owner property))
    (booking-id (+ (var-get booking-counter) u1))
  )
    (asserts! (> duration-days u0) ERR-INVALID-DATES)
    (asserts! (get is-listed property) ERR-PROPERTY-NOT-LISTED)
    (asserts! (check-availability property-id start-block end-block) ERR-DATES-UNAVAILABLE)

    (try! (stx-transfer? total-cost tx-sender property-owner))

    (map-set bookings booking-id {
      property-id: property-id,
      renter: tx-sender,
      start-block: start-block,
      end-block: end-block,
      total-cost: total-cost,
      is-confirmed: true,
      is-checked-in: false
    })
    (var-set booking-counter booking-id)
    (try! (book-dates property-id start-block end-block tx-sender))
    (ok booking-id)
  )
)

;; @desc Renter "checks in" to the property, confirming their stay has begun
;; @param booking-id: The ID of the booking
;; @returns (response bool uint)
(define-public (check-in (booking-id uint))
  (let ((booking (unwrap! (map-get? bookings booking-id) ERR-BOOKING-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get renter booking)) ERR-UNAUTHORIZED)
    (asserts! (get is-confirmed booking) ERR-BOOKING-NOT-CONFIRMED)
    (asserts! (not (get is-checked-in booking)) ERR-ALREADY-CHECKED-IN)
    (asserts! (>= block-height (get start-block booking)) ERR-TOO-EARLY-TO-CHECK-IN)

    (map-set bookings booking-id (merge booking {is-checked-in: true}))
    (print {event: "check-in", booking-id: booking-id, renter: tx-sender})
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; @desc Gets the details of a listed property
;; @param property-id: The ID of the property
;; @returns (optional object)
(define-read-only (get-property-info (property-id uint))
  (map-get? properties property-id)
)

;; @desc Gets the details of a booking
;; @param booking-id: The ID of the booking
;; @returns (optional object)
(define-read-only (get-booking-info (booking-id uint))
  (map-get? bookings booking-id)
)

;; @desc Checks if a specific block is booked for a property
;; @param property-id: The ID of the property
;; @param block-height-to-check: The block height to check
;; @returns bool
(define-read-only (is-block-booked (property-id uint) (block-height-to-check uint))
  (is-some (map-get? property-calendar {property-id: property-id, block: block-height-to-check}))
)