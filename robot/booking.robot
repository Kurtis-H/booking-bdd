*** Settings ***
Documentation       The booking API's rules, the same scenarios as features/api, in Robot Framework.
...                 Run against the API through WireMock: robot --variable API:http://127.0.0.1:8080 robot/
Library             RequestsLibrary
Library             Collections
Resource            keywords.resource
Suite Setup         Card Checkout Is On

*** Test Cases ***
A buyer holds two seats and buys them
    ${buyer}=    New Buyer
    ${event}    ${seats}=    New Event    seats=4    price_cents=2500
    ${two}=    Get Slice From List    ${seats}    0    2
    Hold Seats    ${buyer}    ${event}    ${two}    expected_status=200
    ${order}=    Pay For Seats    ${buyer}    ${two}    4242 4242 4242 4242    expected_status=201
    Should Be Equal As Integers    ${order}[total_cents]    5000
    FOR    ${seat}    IN    @{two}
        Seat Should Not Be For Sale    ${event}    ${seat}
    END

A seat someone else is holding can't be held
    ${buyer}=    New Buyer
    ${other}=    New Buyer
    ${event}    ${seats}=    New Event    seats=4    price_cents=2500
    ${one}=    Get Slice From List    ${seats}    0    1
    Hold Seats    ${other}    ${event}    ${one}    expected_status=200
    ${reply}=    Hold Seats    ${buyer}    ${event}    ${one}    expected_status=409
    Should Contain    ${reply}[detail]    held by another buyer

When a card doesn't go through, the buyer is told why and nothing is sold
    [Template]    A Refused Card
    4000 0000 0000 0002    402    Your card was declined. Try another card.
    4000 0000 0000 9995    402    Your card has insufficient funds. Try another card.
    4000 0000 0000 0119    502    The payment service had a problem and you were not charged. Please try again.

Another buyer can't see an order
    ${buyer}=    New Buyer
    ${event}    ${seats}=    New Event    seats=1    price_cents=2500
    ${order}=    Pay For Seats    ${buyer}    ${seats}    4242 4242 4242 4242    expected_status=201
    ${reply}=    Get Order    ${OTHER_BUYER}    ${order}[id]    expected_status=404
    Should Be Equal    ${reply}[detail]    Order not found

An order that doesn't exist looks the same
    ${buyer}=    New Buyer
    ${reply}=    Get Order    ${buyer}    987654321    expected_status=404
    Should Be Equal    ${reply}[detail]    Order not found

Cancelling refunds the order and frees its seats
    ${buyer}=    New Buyer
    ${event}    ${seats}=    New Event    seats=1    price_cents=2500
    ${order}=    Pay For Seats    ${buyer}    ${seats}    4242 4242 4242 4242    expected_status=201
    Cancel Order    ${buyer}    ${order}[id]    expected_status=200
    ${after}=    Get Order    ${buyer}    ${order}[id]    expected_status=200
    Should Be Equal    ${after}[status]    cancelled
    Should Be Equal As Integers    ${after}[refund_cents]    2500
    Seat Should Be For Sale    ${event}    ${seats}[0]

An order is refunded only once
    ${buyer}=    New Buyer
    ${event}    ${seats}=    New Event    seats=1    price_cents=2500
    ${order}=    Pay For Seats    ${buyer}    ${seats}    4242 4242 4242 4242    expected_status=201
    Cancel Order    ${buyer}    ${order}[id]    expected_status=200
    Cancel Order    ${buyer}    ${order}[id]    expected_status=409
    ${after}=    Get Order    ${buyer}    ${order}[id]    expected_status=200
    Should Be Equal As Integers    ${after}[refund_cents]    2500

*** Keywords ***
A Refused Card
    [Arguments]    ${card}    ${status}    ${message}
    ${buyer}=    New Buyer
    ${event}    ${seats}=    New Event    seats=2    price_cents=2500
    ${one}=    Get Slice From List    ${seats}    0    1
    ${reply}=    Pay For Seats    ${buyer}    ${one}    ${card}    expected_status=${status}
    Should Be Equal    ${reply}[detail]    ${message}
    Seat Should Be For Sale    ${event}    ${one}[0]
