@web
Feature: Checkout in the web app when the API misbehaves
  The web app talks to the booking API through WireMock, which passes every
  request through except the fault a scenario switches on. These are the
  failures a real API won't produce on demand.

  Background:
    Given card checkout is on
    And a buyer signed in to the web app
    And an event with 2 seats at $30.00 each

  Scenario: The API is down when the buyer pays
    Given placing an order fails with status 503
    When the buyer picks a seat and pays with the card "4242 4242 4242 4242"
    Then the buyer sees an error and stays on the event page
    And exactly 1 order was sent to the API

  Scenario: A slow answer and an impatient double click place one order
    Given placing an order takes 3 seconds
    When the buyer picks a seat and double-clicks pay with the card "4242 4242 4242 4242"
    Then the buyer sees the order confirmation
    And exactly 1 order was sent to the API

  Scenario: An answer that isn't JSON doesn't break the page
    Given placing an order answers with a broken body
    When the buyer picks a seat and pays with the card "4242 4242 4242 4242"
    Then the buyer sees an error and stays on the event page

  Scenario: A double click in the shop buys one poster, not two
    Given a poster in the shop for $12.00
    And placing an order takes 3 seconds
    When the buyer adds the poster and double-clicks pay with the card "4242 4242 4242 4242"
    Then the buyer sees the order confirmation
    And exactly 1 order was sent to the API
    And the buyer has 1 order for the poster
