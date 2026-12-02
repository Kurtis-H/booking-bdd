*** Settings ***
Library             RequestsLibrary
Library             Collections

*** Variables ***
${API}              http://127.0.0.1:8080
${ADMIN}            key-admin
# Buyers 51 to 58 are this suite's; 59 asks for other buyers' orders.
${OTHER_BUYER}      key-user-59
${NEXT}             ${50}

*** Keywords ***
Card Checkout Is On
    Create Session    api    ${API}
    ${headers}=    Create Dictionary    X-API-Key=${ADMIN}
    ${body}=    Create Dictionary    enabled=${True}    rollout_percent=${100}
    PUT On Session    api    /admin/flags/card_checkout    json=${body}    headers=${headers}    expected_status=200
    Wait Until Keyword Succeeds    15s    300ms    Buyers See Card Checkout

Buyers See Card Checkout
    ${headers}=    Create Dictionary    X-API-Key=key-user-1
    ${flags}=    GET On Session    api    /flags    headers=${headers}
    Should Be True    ${flags.json()}[card_checkout]

New Buyer
    ${n}=    Evaluate    ${NEXT} % 8 + 51
    Set Suite Variable    ${NEXT}    ${n}
    RETURN    key-user-${n}

New Event
    [Arguments]    ${seats}    ${price_cents}
    ${headers}=    Create Dictionary    X-API-Key=${ADMIN}
    ${body}=    Create Dictionary    name=Robot event    venue=Robot Hall
    ...    starts_at=2027-06-01T19:00:00Z    seats=${{int($seats)}}    price_cents=${{int($price_cents)}}
    ${created}=    POST On Session    api    /admin/events    json=${body}    headers=${headers}    expected_status=201
    ${id}=    Set Variable    ${created.json()}[id]
    ${page}=    GET On Session    api    /events/${id}/seats    params=limit=100
    ${ids}=    Evaluate    [s["id"] for s in $page.json()["items"]]
    RETURN    ${id}    ${ids}

Hold Seats
    [Arguments]    ${buyer}    ${event}    ${seat_ids}    ${expected_status}
    ${headers}=    Create Dictionary    X-API-Key=${buyer}
    ${body}=    Create Dictionary    seat_ids=${seat_ids}
    ${r}=    PUT On Session    api    /events/${event}/hold    json=${body}    headers=${headers}
    ...    expected_status=${expected_status}
    RETURN    ${r.json()}

Pay For Seats
    [Arguments]    ${buyer}    ${seat_ids}    ${card}    ${expected_status}
    ${headers}=    Create Dictionary    X-API-Key=${buyer}
    ${payment}=    Create Dictionary    number=${card}    exp_month=${12}    exp_year=${2034}    cvc=123
    ${body}=    Create Dictionary    seat_ids=${seat_ids}    payment=${payment}
    ${r}=    POST On Session    api    /orders    json=${body}    headers=${headers}
    ...    expected_status=${expected_status}
    RETURN    ${r.json()}

Get Order
    [Arguments]    ${buyer}    ${id}    ${expected_status}
    ${headers}=    Create Dictionary    X-API-Key=${buyer}
    ${r}=    GET On Session    api    /orders/${id}    headers=${headers}    expected_status=${expected_status}
    RETURN    ${r.json()}

Cancel Order
    [Arguments]    ${buyer}    ${id}    ${expected_status}
    ${headers}=    Create Dictionary    X-API-Key=${buyer}
    POST On Session    api    /orders/${id}/cancel    headers=${headers}    expected_status=${expected_status}

Seat Should Be For Sale
    [Arguments]    ${event}    ${seat}
    ${page}=    GET On Session    api    /events/${event}/seats    params=status=available&limit=100
    ${ids}=    Evaluate    [s["id"] for s in $page.json()["items"]]
    Should Contain    ${ids}    ${seat}

Seat Should Not Be For Sale
    [Arguments]    ${event}    ${seat}
    ${page}=    GET On Session    api    /events/${event}/seats    params=status=available&limit=100
    ${ids}=    Evaluate    [s["id"] for s in $page.json()["items"]]
    Should Not Contain    ${ids}    ${seat}
