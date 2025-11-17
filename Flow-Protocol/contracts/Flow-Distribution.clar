;; Programmable Payment Stream Protocol
;; Enables continuous fund distribution using mathematical curves with configurable time intervals and precision-based calculations for real-time payment flows

(define-constant contract-owner tx-sender)
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-STREAM-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-INVALID-PARAMETERS (err u103))
(define-constant ERR-STREAM-ALREADY-EXISTS (err u104))
(define-constant ERR-STREAM-ENDED (err u105))
(define-constant ERR-INVALID-CURVE-TYPE (err u106))
(define-constant ERR-INVALID-RECIPIENT (err u107))
(define-constant ERR-INVALID-TIME-INTERVAL (err u108))
(define-constant ERR-INVALID-STREAM-ID (err u109))
(define-constant precision-multiplier u1000000) ;; Micro-precision factor (10^6) for accurate fraction calculations
(define-constant interval-second u1) ;; Time unit: 1 second
(define-constant interval-minute u60) ;; Time unit: 60 seconds
(define-constant interval-hour u3600) ;; Time unit: 3600 seconds
(define-constant interval-day u86400) ;; Time unit: 86400 seconds
(define-constant curve-linear u1) ;; Linear distribution curve type
(define-constant curve-exponential u2) ;; Exponential growth curve type
(define-constant curve-logarithmic u3) ;; Logarithmic scaling curve type
(define-constant curve-sigmoid u4) ;; Sigmoid (S-curve) distribution type

(define-map payment-streams
  { stream-identifier: uint }
  {
    stream-creator: principal,
    payment-recipient: principal,
    total-stream-amount: uint,
    distribution-rate-per-interval: uint,
    time-unit-interval: uint,
    stream-start-time: uint,
    stream-end-time: uint,
    distribution-curve-type: uint,
    curve-adjustment-parameter: uint,
    total-withdrawn-amount: uint,
    stream-active-status: bool,
    stream-creation-time: uint
  }
)

(define-map stream-deposit-balances
  { stream-identifier: uint }
  { total-deposited-amount: uint }
)

(define-data-var stream-id-counter uint u1)

(define-private (get-block-timestamp)
  stacks-block-height
)

(define-private (compute-time-elapsed-since-start (stream-start-timestamp uint))
  (let ((block-timestamp (get-block-timestamp)))
    (if (> block-timestamp stream-start-timestamp)
      (- block-timestamp stream-start-timestamp)
      u0
    )
  )
)

(define-private (add-precision-factor (base-amount uint))
  (* base-amount precision-multiplier)
)

(define-private (strip-precision-factor (precise-amount uint))
  (/ precise-amount precision-multiplier)
)

(define-private (compute-linear-distribution (interval-count uint) (interval-rate uint))
  (* interval-count interval-rate)
)

(define-private (compute-exponential-distribution (interval-count uint) (interval-rate uint) (exponential-param uint))
  (let (
    (linear-base (* interval-count interval-rate))
    (growth-multiplier (pow exponential-param interval-count))
  )
    (/ (* linear-base growth-multiplier) (pow exponential-param u10))
  )
)

(define-private (compute-logarithmic-distribution (interval-count uint) (interval-rate uint) (log-param uint))
  (let (
    (linear-base (* interval-count interval-rate))
    (log-scaling-factor (+ u1 (/ interval-count log-param)))
  )
    (* linear-base log-scaling-factor)
  )
)

(define-private (compute-sigmoid-distribution (interval-count uint) (interval-rate uint) (sigmoid-param uint))
  (let (
    (linear-base (* interval-count interval-rate))
    (sigmoid-scaling-factor (/ interval-count (+ interval-count sigmoid-param)))
  )
    (* linear-base sigmoid-scaling-factor)
  )
)

(define-private (compute-distributed-amount-by-curve 
  (time-elapsed uint) 
  (interval-duration uint) 
  (distribution-rate uint) 
  (curve-type-id uint) 
  (curve-param-value uint)
  (maximum-amount uint)
)
  (let (
    (completed-intervals (/ time-elapsed interval-duration))
    (rate-with-precision (add-precision-factor distribution-rate))
    (curve-calculated-amount 
      (if (is-eq curve-type-id curve-linear)
        (compute-linear-distribution completed-intervals rate-with-precision)
        (if (is-eq curve-type-id curve-exponential)
          (compute-exponential-distribution completed-intervals rate-with-precision curve-param-value)
          (if (is-eq curve-type-id curve-logarithmic)
            (compute-logarithmic-distribution completed-intervals rate-with-precision curve-param-value)
            (if (is-eq curve-type-id curve-sigmoid)
              (compute-sigmoid-distribution completed-intervals rate-with-precision curve-param-value)
              u0
            )
          )
        )
      )
    )
    (amount-without-precision (strip-precision-factor curve-calculated-amount))
  )
    (if (> amount-without-precision maximum-amount)
      maximum-amount
      amount-without-precision
    )
  )
)

(define-private (validate-recipient (recipient principal))
  (and (not (is-eq recipient tx-sender))
       (not (is-eq recipient (as-contract tx-sender))))
)

(define-private (validate-time-interval (interval uint))
  (or (is-eq interval interval-second)
      (is-eq interval interval-minute)
      (is-eq interval interval-hour)
      (is-eq interval interval-day))
)

(define-private (validate-curve-parameter (curve-type uint) (param uint))
  (if (is-eq curve-type curve-linear)
    true
    (> param u0))
)

(define-private (validate-stream-exists (stream-id uint))
  (is-some (map-get? payment-streams { stream-identifier: stream-id }))
)

(define-public (create-payment-stream
  (recipient-address principal)
  (stream-total-amount uint)
  (payment-rate-per-interval uint)
  (interval-time-unit uint)
  (total-duration-intervals uint)
  (distribution-curve-type uint)
  (curve-param uint)
)
  (let (
    (new-stream-id (var-get stream-id-counter))
    (block-timestamp (get-block-timestamp))
    (validated-recipient recipient-address)
    (validated-interval interval-time-unit)
    (validated-curve-param curve-param)
    (calculated-end-time (+ block-timestamp (* total-duration-intervals validated-interval)))
  )
    (asserts! (validate-recipient validated-recipient) ERR-INVALID-RECIPIENT)
    (asserts! (validate-time-interval validated-interval) ERR-INVALID-TIME-INTERVAL)
    (asserts! (> stream-total-amount u0) ERR-INVALID-PARAMETERS)
    (asserts! (> payment-rate-per-interval u0) ERR-INVALID-PARAMETERS)
    (asserts! (> total-duration-intervals u0) ERR-INVALID-PARAMETERS)
    (asserts! (or (is-eq distribution-curve-type curve-linear)
                  (is-eq distribution-curve-type curve-exponential)
                  (is-eq distribution-curve-type curve-logarithmic)
                  (is-eq distribution-curve-type curve-sigmoid)) ERR-INVALID-CURVE-TYPE)
    (asserts! (validate-curve-parameter distribution-curve-type validated-curve-param) ERR-INVALID-PARAMETERS)
    (asserts! (is-none (map-get? payment-streams { stream-identifier: new-stream-id })) ERR-STREAM-ALREADY-EXISTS)
    (map-set payment-streams
      { stream-identifier: new-stream-id }
      {
        stream-creator: tx-sender,
        payment-recipient: validated-recipient,
        total-stream-amount: stream-total-amount,
        distribution-rate-per-interval: payment-rate-per-interval,
        time-unit-interval: validated-interval,
        stream-start-time: block-timestamp,
        stream-end-time: calculated-end-time,
        distribution-curve-type: distribution-curve-type,
        curve-adjustment-parameter: validated-curve-param,
        total-withdrawn-amount: u0,
        stream-active-status: true,
        stream-creation-time: block-timestamp
      }
    )
    (map-set stream-deposit-balances
      { stream-identifier: new-stream-id }
      { total-deposited-amount: stream-total-amount }
    )
    (var-set stream-id-counter (+ new-stream-id u1))
    (ok new-stream-id)
  )
)

(define-read-only (get-withdrawable-amount (stream-identifier uint))
  (match (map-get? payment-streams { stream-identifier: stream-identifier })
    stream-info
    (let (
      (block-timestamp (get-block-timestamp))
      (time-since-start (compute-time-elapsed-since-start (get stream-start-time stream-info)))
      (total-distributed-so-far 
        (if (>= block-timestamp (get stream-end-time stream-info))
          (get total-stream-amount stream-info)
          (compute-distributed-amount-by-curve
            time-since-start
            (get time-unit-interval stream-info)
            (get distribution-rate-per-interval stream-info)
            (get distribution-curve-type stream-info)
            (get curve-adjustment-parameter stream-info)
            (get total-stream-amount stream-info)
          )
        )
      )
      (remaining-withdrawable (- total-distributed-so-far (get total-withdrawn-amount stream-info)))
    )
      (ok remaining-withdrawable)
    )
    ERR-STREAM-NOT-FOUND
  )
)

(define-public (withdraw-stream-payment (stream-identifier uint) (withdrawal-amount uint))
  (let (
    (validated-stream-id stream-identifier)
  )
    (asserts! (validate-stream-exists validated-stream-id) ERR-INVALID-STREAM-ID)
    (match (map-get? payment-streams { stream-identifier: validated-stream-id })
      stream-info
      (let (
        (withdrawable-result (get-withdrawable-amount validated-stream-id))
      )
        (match withdrawable-result
          available-funds
          (begin
            (asserts! (is-eq tx-sender (get payment-recipient stream-info)) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (get stream-active-status stream-info) ERR-STREAM-ENDED)
            (asserts! (<= withdrawal-amount available-funds) ERR-INSUFFICIENT-BALANCE)
            (map-set payment-streams
              { stream-identifier: validated-stream-id }
              (merge stream-info { total-withdrawn-amount: (+ (get total-withdrawn-amount stream-info) withdrawal-amount) })
            )
            (try! (stx-transfer? withdrawal-amount (get stream-creator stream-info) tx-sender))
            (ok withdrawal-amount)
          )
          error-value (err error-value)
        )
      )
      ERR-STREAM-NOT-FOUND
    )
  )
)

(define-read-only (get-complete-stream-info (stream-identifier uint))
  (match (map-get? payment-streams { stream-identifier: stream-identifier })
    stream-info
    (let (
      (withdrawable-result (get-withdrawable-amount stream-identifier))
      (block-timestamp (get-block-timestamp))
      (has-stream-ended (>= block-timestamp (get stream-end-time stream-info)))
    )
      (match withdrawable-result
        available-funds
        (ok {
          stream-data: stream-info,
          available-amount: available-funds,
          is-ended: has-stream-ended,
          current-time: block-timestamp
        })
        error-value (err error-value)
      )
    )
    ERR-STREAM-NOT-FOUND
  )
)

(define-public (terminate-payment-stream (stream-identifier uint))
  (let (
    (validated-stream-id stream-identifier)
  )
    (asserts! (validate-stream-exists validated-stream-id) ERR-INVALID-STREAM-ID)
    (match (map-get? payment-streams { stream-identifier: validated-stream-id })
      stream-info
      (begin
        (asserts! (is-eq tx-sender (get stream-creator stream-info)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (get stream-active-status stream-info) ERR-STREAM-ENDED)
        (map-set payment-streams
          { stream-identifier: validated-stream-id }
          (merge stream-info { stream-active-status: false })
        )
        (ok true)
      )
      ERR-STREAM-NOT-FOUND
    )
  )
)

(define-read-only (get-distribution-rate-breakdown (stream-identifier uint))
  (match (map-get? payment-streams { stream-identifier: stream-identifier })
    stream-info
    (ok {
      rate-per-second: (if (is-eq (get time-unit-interval stream-info) interval-second)
                         (get distribution-rate-per-interval stream-info)
                         (/ (get distribution-rate-per-interval stream-info) (get time-unit-interval stream-info))),
      rate-per-minute: (if (is-eq (get time-unit-interval stream-info) interval-minute)
                         (get distribution-rate-per-interval stream-info)
                         (/ (* (get distribution-rate-per-interval stream-info) interval-minute) (get time-unit-interval stream-info))),
      rate-per-hour: (if (is-eq (get time-unit-interval stream-info) interval-hour)
                       (get distribution-rate-per-interval stream-info)
                       (/ (* (get distribution-rate-per-interval stream-info) interval-hour) (get time-unit-interval stream-info))),
      rate-per-day: (if (is-eq (get time-unit-interval stream-info) interval-day)
                      (get distribution-rate-per-interval stream-info)
                      (/ (* (get distribution-rate-per-interval stream-info) interval-day) (get time-unit-interval stream-info)))
    })
    ERR-STREAM-NOT-FOUND
  )
)

(define-read-only (get-streams-for-recipient (recipient-address principal))
  (ok u0) ;; Requires indexing data structure for efficient querying
)

(define-public (emergency-terminate-stream (stream-identifier uint))
  (let (
    (validated-stream-id stream-identifier)
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-stream-exists validated-stream-id) ERR-INVALID-STREAM-ID)
    (match (map-get? payment-streams { stream-identifier: validated-stream-id })
      stream-info
      (begin
        (map-set payment-streams
          { stream-identifier: validated-stream-id }
          (merge stream-info { stream-active-status: false })
        )
        (ok true)
      )
      ERR-STREAM-NOT-FOUND
    )
  )
)