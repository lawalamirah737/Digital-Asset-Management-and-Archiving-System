;; Customer Management Contract
;; Manages customer profiles, preferences, and fabric care requirements

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-CUSTOMER-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-DUPLICATE-CUSTOMER (err u203))

;; Data Variables
(define-data-var next-customer-id uint u1)
(define-data-var next-preference-id uint u1)

;; Customer Status Types
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-INACTIVE u2)
(define-constant STATUS-VIP u3)

;; Data Maps
(define-map customers
  { customer-id: uint }
  {
    name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    address: (string-ascii 200),
    status: uint,
    registration-date: uint,
    total-services: uint,
    total-spent: uint
  }
)

(define-map fabric-preferences
  { customer-id: uint, preference-id: uint }
  {
    fabric-type: (string-ascii 50),
    cleaning-method: (string-ascii 50),
    special-instructions: (string-ascii 200),
    allergen-concerns: (string-ascii 100),
    preferred-products: (string-ascii 100)
  }
)

(define-map service-history
  { customer-id: uint, service-id: uint }
  {
    service-date: uint,
    service-type: (string-ascii 50),
    items-cleaned: uint,
    total-cost: uint,
    satisfaction-rating: uint,
    notes: (string-ascii 200)
  }
)

(define-map customer-emails
  { email: (string-ascii 100) }
  { customer-id: uint }
)

;; Customer Management Functions

(define-public (register-customer (name (string-ascii 100)) (email (string-ascii 100)) (phone (string-ascii 20)) (address (string-ascii 200)))
  (let ((customer-id (var-get next-customer-id)))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len email) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? customer-emails { email: email })) ERR-DUPLICATE-CUSTOMER)

    (map-set customers
      { customer-id: customer-id }
      {
        name: name,
        email: email,
        phone: phone,
        address: address,
        status: STATUS-ACTIVE,
        registration-date: block-height,
        total-services: u0,
        total-spent: u0
      }
    )

    (map-set customer-emails
      { email: email }
      { customer-id: customer-id }
    )

    (var-set next-customer-id (+ customer-id u1))
    (ok customer-id)
  )
)

(define-public (update-customer-status (customer-id uint) (new-status uint))
  (let ((customer-data (unwrap! (map-get? customers { customer-id: customer-id }) ERR-CUSTOMER-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-status u3) ERR-INVALID-INPUT)

    (map-set customers
      { customer-id: customer-id }
      (merge customer-data { status: new-status })
    )
    (ok true)
  )
)

(define-public (add-fabric-preference (customer-id uint) (fabric-type (string-ascii 50)) (cleaning-method (string-ascii 50)) (special-instructions (string-ascii 200)) (allergen-concerns (string-ascii 100)) (preferred-products (string-ascii 100)))
  (let ((preference-id (var-get next-preference-id)))
    (asserts! (is-some (map-get? customers { customer-id: customer-id })) ERR-CUSTOMER-NOT-FOUND)
    (asserts! (> (len fabric-type) u0) ERR-INVALID-INPUT)

    (map-set fabric-preferences
      { customer-id: customer-id, preference-id: preference-id }
      {
        fabric-type: fabric-type,
        cleaning-method: cleaning-method,
        special-instructions: special-instructions,
        allergen-concerns: allergen-concerns,
        preferred-products: preferred-products
      }
    )

    (var-set next-preference-id (+ preference-id u1))
    (ok preference-id)
  )
)

(define-public (record-service (customer-id uint) (service-type (string-ascii 50)) (items-cleaned uint) (total-cost uint) (satisfaction-rating uint) (notes (string-ascii 200)))
  (let
    (
      (customer-data (unwrap! (map-get? customers { customer-id: customer-id }) ERR-CUSTOMER-NOT-FOUND))
      (service-id block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= satisfaction-rating u5) ERR-INVALID-INPUT)
    (asserts! (> items-cleaned u0) ERR-INVALID-INPUT)

    ;; Record service
    (map-set service-history
      { customer-id: customer-id, service-id: service-id }
      {
        service-date: block-height,
        service-type: service-type,
        items-cleaned: items-cleaned,
        total-cost: total-cost,
        satisfaction-rating: satisfaction-rating,
        notes: notes
      }
    )

    ;; Update customer totals
    (map-set customers
      { customer-id: customer-id }
      (merge customer-data
        {
          total-services: (+ (get total-services customer-data) u1),
          total-spent: (+ (get total-spent customer-data) total-cost)
        }
      )
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-customer (customer-id uint))
  (map-get? customers { customer-id: customer-id })
)

(define-read-only (get-customer-by-email (email (string-ascii 100)))
  (match (map-get? customer-emails { email: email })
    email-data (map-get? customers { customer-id: (get customer-id email-data) })
    none
  )
)

(define-read-only (get-fabric-preference (customer-id uint) (preference-id uint))
  (map-get? fabric-preferences { customer-id: customer-id, preference-id: preference-id })
)

(define-read-only (get-service-record (customer-id uint) (service-id uint))
  (map-get? service-history { customer-id: customer-id, service-id: service-id })
)

(define-read-only (is-vip-customer (customer-id uint))
  (match (map-get? customers { customer-id: customer-id })
    customer-data (is-eq (get status customer-data) STATUS-VIP)
    false
  )
)

(define-read-only (get-customer-lifetime-value (customer-id uint))
  (match (map-get? customers { customer-id: customer-id })
    customer-data (get total-spent customer-data)
    u0
  )
)
