Feature: Buying seats
  A buyer picks seats, holds them while deciding, and pays by card.
  Prices always come from the booking system, never from the buyer.

  Background:
    Given card checkout is on

  Scenario: A buyer holds two seats and buys them
    Given a buyer
    And an event with 4 seats at $25.00 each
    When the buyer holds 2 of the seats
    And the buyer pays for them with the card "4242 4242 4242 4242"
    Then the order is placed
    And the order total is $50.00
    And those seats are no longer for sale

  Scenario: A seat someone else is holding can't be held
    Given a buyer
    And an event with 4 seats at $25.00 each
    And another buyer is holding 1 of the seats
    When the buyer tries to hold that seat
    Then the buyer is told it's held by someone else

  Scenario Outline: When a card doesn't go through, the buyer is told why and nothing is sold
    Given a buyer
    And an event with 2 seats at $25.00 each
    When the buyer pays for 1 of the seats with the card "<card>"
    Then the order is refused with status <status>
    And the buyer is told "<message>"
    And that seat is still for sale

    Examples:
      | card                | status | message                                                                        |
      | 4000 0000 0000 0002 | 402    | Your card was declined. Try another card.                                      |
      | 4000 0000 0000 9995 | 402    | Your card has insufficient funds. Try another card.                            |
      | 4000 0000 0000 0119 | 502    | The payment service had a problem and you were not charged. Please try again. |
