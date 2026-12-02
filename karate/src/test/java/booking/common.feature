@ignore
Feature: Shared steps, called from the scenarios

  @card-checkout-on
  Scenario: Card checkout is on
    Given url api
    And path 'admin', 'flags', 'card_checkout'
    And headers admin
    And request { enabled: true, rollout_percent: 100 }
    When method put
    Then status 200
    # The API reads flags every few seconds: wait until a buyer sees it.
    * configure retry = { count: 50, interval: 300 }
    Given url api
    And path 'flags'
    And header X-API-Key = 'key-user-1'
    And retry until response.card_checkout == true
    When method get
    Then status 200

  @buyer
  Scenario: A new buyer, signed up for this scenario
    * def email = 'karate-' + java.util.UUID.randomUUID() + '@example.test'
    Given url api
    And path 'auth', 'register'
    And request { name: 'Karate buyer', email: '#(email)', password: 'correct horse battery 9' }
    When method post
    Then status 201
    * def buyer = { Authorization: '#("Bearer " + response.token)' }

  @event
  Scenario: An event
    Given url api
    And path 'admin', 'events'
    And headers admin
    And request { name: 'Karate event', venue: 'Karate Hall', starts_at: '2027-06-01T19:00:00Z', seats: '#(seats)', price_cents: '#(priceCents)' }
    When method post
    Then status 201
    * def eventId = response.id
    Given url api
    And path 'events', eventId, 'seats'
    And param limit = 100
    When method get
    Then status 200
    * def seatIds = karate.map(response.items, function(s){ return s.id })

  @available
  Scenario: The seats still for sale
    Given url api
    And path 'events', eventId, 'seats'
    And param status = 'available'
    And param limit = 100
    When method get
    Then status 200
    * def available = karate.map(response.items, function(s){ return s.id })
