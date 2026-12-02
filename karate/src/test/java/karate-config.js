function fn() {
  // The API through WireMock. Buyers 1 to 50 are Cucumber's, 51 to 58 Robot's; Karate uses
  // a fresh account per scenario (signed up), and 59 asks for other buyers' orders.
  return {
    api: karate.properties['api.url'] || 'http://127.0.0.1:8080',
    admin: { 'X-API-Key': 'key-admin' },
    otherBuyer: { 'X-API-Key': 'key-user-59' },
    card: { exp_month: 12, exp_year: 2034, cvc: '123' }
  };
}
