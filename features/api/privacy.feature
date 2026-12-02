Feature: Orders are private
  A buyer's order, with what they paid and where it ships, is theirs alone.
  Another buyer can't read it, or even tell that it exists.

  Background:
    Given card checkout is on

  Scenario: Another buyer can't see an order
    Given a buyer who has bought a seat
    When another buyer asks for that order
    Then they are told there's no such order

  Scenario: An order that doesn't exist looks the same
    Given a buyer
    When the buyer asks for an order that doesn't exist
    Then they are told there's no such order
