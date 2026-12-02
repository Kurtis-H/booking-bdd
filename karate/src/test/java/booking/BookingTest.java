package booking;

import com.intuit.karate.junit5.Karate;

class BookingTest {
    @Karate.Test
    Karate booking() {
        return Karate.run("booking").relativeTo(getClass());
    }
}
