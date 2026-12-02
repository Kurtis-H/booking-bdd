Feature: Cancelling an order
  A buyer can cancel their order before the event. They get their money back
  once, and the seats go back on sale.

  Background:
    Given card checkout is on

  Scenario: Cancelling refunds the order and frees its seats
    Given a buyer who has bought a seat for $25.00
    When the buyer cancels the order
    Then the order is refunded $25.00
    And that seat is still for sale

  Scenario: An order is refunded only once
    Given a buyer who has bought a seat for $25.00
    And the buyer has cancelled the order
    When the buyer cancels it again
    Then the cancel is refused with status 409
    And the order is refunded $25.00
