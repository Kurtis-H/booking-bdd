Feature: The booking API's rules, the same scenarios as features/api, in Karate

  Background:
    * callonce read('common.feature@card-checkout-on')
    * def buyer = call read('common.feature@buyer')
    * def buyer = buyer.buyer

  Scenario: A buyer holds two seats and buys them
    * def e = call read('common.feature@event') { seats: 4, priceCents: 2500 }
    * def two = e.seatIds.slice(0, 2)
    Given url api
    And path 'events', e.eventId, 'hold'
    And headers buyer
    And request { seat_ids: '#(two)' }
    When method put
    Then status 200
    Given url api
    And path 'orders'
    And headers buyer
    And request { seat_ids: '#(two)', payment: '#(karate.merge({ number: "4242 4242 4242 4242" }, card))' }
    When method post
    Then status 201
    And match response.total_cents == 5000
    * def after = call read('common.feature@available') { eventId: '#(e.eventId)' }
    * match after.available !contains two[0]
    * match after.available !contains two[1]

  Scenario: A seat someone else is holding can't be held
    * def e = call read('common.feature@event') { seats: 4, priceCents: 2500 }
    * def other = call read('common.feature@buyer')
    * def one = e.seatIds.slice(0, 1)
    Given url api
    And path 'events', e.eventId, 'hold'
    And headers other.buyer
    And request { seat_ids: '#(one)' }
    When method put
    Then status 200
    Given url api
    And path 'events', e.eventId, 'hold'
    And headers buyer
    And request { seat_ids: '#(one)' }
    When method put
    Then status 409
    And match response.detail contains 'held by another buyer'

  Scenario Outline: When a card doesn't go through, the buyer is told why and nothing is sold
    * def e = call read('common.feature@event') { seats: 2, priceCents: 2500 }
    * def one = e.seatIds.slice(0, 1)
    Given url api
    And path 'orders'
    And headers buyer
    And request { seat_ids: '#(one)', payment: '#(karate.merge({ number: "<card>" }, card))' }
    When method post
    Then status <status>
    And match response.detail == '<message>'
    * def after = call read('common.feature@available') { eventId: '#(e.eventId)' }
    * match after.available contains one[0]

    Examples:
      | card                | status | message                                                                        |
      | 4000 0000 0000 0002 | 402    | Your card was declined. Try another card.                                      |
      | 4000 0000 0000 9995 | 402    | Your card has insufficient funds. Try another card.                            |
      | 4000 0000 0000 0119 | 502    | The payment service had a problem and you were not charged. Please try again. |

  Scenario: Another buyer can't see an order
    * def e = call read('common.feature@event') { seats: 1, priceCents: 2500 }
    Given url api
    And path 'orders'
    And headers buyer
    And request { seat_ids: '#(e.seatIds)', payment: '#(karate.merge({ number: "4242 4242 4242 4242" }, card))' }
    When method post
    Then status 201
    * def orderId = response.id
    Given url api
    And path 'orders', orderId
    And headers otherBuyer
    When method get
    Then status 404
    And match response.detail == 'Order not found'

  Scenario: An order that doesn't exist looks the same
    Given url api
    And path 'orders', 987654321
    And headers buyer
    When method get
    Then status 404
    And match response.detail == 'Order not found'

  Scenario: Cancelling refunds the order and frees its seats
    * def e = call read('common.feature@event') { seats: 1, priceCents: 2500 }
    Given url api
    And path 'orders'
    And headers buyer
    And request { seat_ids: '#(e.seatIds)', payment: '#(karate.merge({ number: "4242 4242 4242 4242" }, card))' }
    When method post
    Then status 201
    * def orderId = response.id
    Given url api
    And path 'orders', orderId, 'cancel'
    And headers buyer
    And request {}
    When method post
    Then status 200
    Given url api
    And path 'orders', orderId
    And headers buyer
    When method get
    Then status 200
    And match response contains { status: 'cancelled', refund_cents: 2500 }
    * def after = call read('common.feature@available') { eventId: '#(e.eventId)' }
    * match after.available contains e.seatIds[0]

  Scenario: An order is refunded only once
    * def e = call read('common.feature@event') { seats: 1, priceCents: 2500 }
    Given url api
    And path 'orders'
    And headers buyer
    And request { seat_ids: '#(e.seatIds)', payment: '#(karate.merge({ number: "4242 4242 4242 4242" }, card))' }
    When method post
    Then status 201
    * def orderId = response.id
    Given url api
    And path 'orders', orderId, 'cancel'
    And headers buyer
    And request {}
    When method post
    Then status 200
    Given url api
    And path 'orders', orderId, 'cancel'
    And headers buyer
    And request {}
    When method post
    Then status 409
    Given url api
    And path 'orders', orderId
    And headers buyer
    When method get
    Then status 200
    And match response.refund_cents == 2500
