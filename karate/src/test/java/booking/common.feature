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
    And path 'auth', 'signup'
    And request { name: 'Karate buyer', email: '#(email)', password: 'correct horse battery 9' }
    When method post
    Then status 202
    # The account is made by the link in the email: read it from the test inbox (Mailpit).
    * configure retry = { count: 50, interval: 200 }
    Given url mailpit
    And path 'api', 'v1', 'search'
    And param query = 'to:"' + email + '"'
    And retry until response.messages.length > 0
    When method get
    Then status 200
    * def messageId = response.messages[0].ID
    Given url mailpit
    And path 'api', 'v1', 'message', messageId
    When method get
    Then status 200
    * def token = karate.extract(response.Text, '#token=([A-Za-z0-9_-]+)', 1)
    Given url api
    And path 'auth', 'signup', 'confirm'
    And request { token: '#(token)' }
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
