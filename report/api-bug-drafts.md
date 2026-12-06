# API bug drafts (confirm read-back before submitting)

Environment: Restful-booker (https://restful-booker.herokuapp.com), Postman for Web 12.39.6-261204-0231, ASUS TUF Gaming A15 (FA506NCR), Windows 11 Home 26H2 (build 26300.10075), Google Chrome 158.0.8127.89

## BUG-02: API accepts a booking whose checkout is before check-in
- Kind: API bug (validation)
- Steps: POST /booking with body {"firstname":"Test","lastname":"Inverted","totalprice":8000,"depositpaid":false,"bookingdates":{"checkin":"2026-12-20","checkout":"2026-12-18"}}
- Actual: 200 OK, booking 18262 created with the dates as sent (2026-12-05 17:28 IST).
- Expected: request rejected with a 4xx validation error. Source: a stay cannot end before it starts (business rule).
- Severity: High. It creates an impossible stay that can corrupt night counts, pricing and availability in anything using the data.
- Priority: P1. Simple server-side check; bad records are created silently.
- Read-back: GET /booking/18262 at 17:31 IST returned 200 with checkin 2026-12-20, checkout 2026-12-18, so the bad dates are stored.
- Evidence: evidence/BUG-02_request_response.png, evidence/BUG-02_readback.png

## BUG-03: API accepts a negative total price
- Kind: API bug (validation)
- Steps: POST /booking with body {"firstname":"Test","lastname":"Price","totalprice":-8000,"depositpaid":true,"bookingdates":{"checkin":"2026-12-20","checkout":"2026-12-22"}}
- Actual: 200 OK, booking 18542 created with totalprice -8000 and depositpaid true (2026-12-05 17:29 IST).
- Expected: request rejected with a 4xx validation error. Source: a booking price cannot be negative (business rule; confirm whether credits are ever stored this way).
- Severity: High. It can understate revenue and break billing or refunds.
- Priority: P1. Money fields should be validated on the server.
- Read-back: CONFIRMED STORED. Re-created and read at 18:05 IST: GET /booking/2256 returned 200 with totalprice -8000 (evidence/BUG-03_readback.png). Earlier read-backs of 18542 (17:33) returned 404.
- Evidence: evidence/BUG-03_request_response.png, evidence/BUG-03_readback_404_1733.png

## BUG-04: Decimal price is silently cut from 99.99 to 99
- Kind: API bug
- Steps: 1) POST /booking with a valid body, changing only "totalprice": 99.99. 2) GET /booking/13199 with Accept: application/json.
- Actual: 200 OK, booking 13199, response totalprice 99 (2026-12-05, about 17:55 IST).
- Expected: the exact amount is stored, or the request is rejected with a 4xx explaining that decimals are not allowed. Source: money values must not change without notice; check the documented type.
- Severity: High. The amount recorded differs from the amount sent.
- Priority: P1. Affects billing accuracy with no warning.
- Read-back: pending
- Evidence: evidence/BUG-04_request_response.png

## BUG-05: Invalid check-in text is accepted and returned as "0NaN-aN-aN"
- Kind: API bug
- Steps: 1) POST /booking with a valid body, changing only "checkin": "not-a-date". 2) GET /booking/16130 with Accept: application/json.
- Actual: 200 OK, booking 16130, response checkin "0NaN-aN-aN" (2026-12-05 17:56 IST).
- Expected: 4xx validation error. Source: documented booking dates are dates (YYYY-MM-DD).
- Severity: High. A booking with no usable arrival date is created.
- Priority: P1. Basic input validation is missing.
- Read-back: pending
- Evidence: evidence/BUG-05_request_response.png

## BUG-07: 30 February is accepted and silently changed to 2 March
- Kind: API bug
- Steps: 1) POST /booking with a valid body, changing only "checkin": "2027-02-30", "checkout": "2027-03-02". 2) GET /booking/16801 with Accept: application/json.
- Actual: 200 OK, booking 16801, response checkin 2027-03-02 and checkout 2027-03-02, a zero-night stay (2026-12-05 17:57 IST).
- Expected: 4xx validation error for a date that does not exist.
- Severity: High. The guest gets a different arrival date from the one sent.
- Priority: P1. Silent date changes can cause lost or wrong bookings.
- Read-back: pending
- Evidence: evidence/BUG-07_request_response.png

## BUG-03 rerun
- 2026-12-05 17:57 IST: POST with totalprice -8000 returned 200, booking 16527. Read-back pending. evidence/BUG-03_request_response_rerun.png
- Read-back GET /booking/16527 at 18:01 IST: 404 Not Found (about 4 minutes after create). Second 404 for a negative-price booking. Cause unconfirmed; controlled comparison with a valid booking needed. evidence/BUG-03_readback_404_1801.png
- Control, 18:04 IST: valid booking (price 3000), GET /booking/1303 returned 200 with the sent values. Booking ids dropped from the 16000s to about 1300, which suggests a data reset after 17:57 (inference, not confirmed). evidence/BUG-03_control_valid_readback_1804.png
