-- Part 5: SQL data verification (PostgreSQL). Run setup.sql first. "Now" = 2026-03-01 00:00.
-- Assumption: status is compared case-insensitively, so 'Confirmed' counts as confirmed.

-- ===== 5.1 REQUIRED QUERIES =====

-- R1: Every room with its confirmed booking count and booked value; LEFT JOIN keeps rooms with none (0).
SELECT r.id, r.room_number, r.room_type, COUNT(b.id) AS confirmed_bookings,
       COALESCE(SUM(b.totalprice),0) AS booked_value
FROM rooms r
LEFT JOIN bookings b ON b.room_id = r.id AND LOWER(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;
/* Output:
 id | room_number | room_type | confirmed_bookings | booked_value 
----+-------------+-----------+--------------------+--------------
  1 | 101         | Single    |                  2 |        17500
  2 | 102         | Double    |                  3 |        28000
  3 | 103         | Twin      |                  1 |         3800
  4 | 201         | Family    |                  2 |        40500
  5 | 202         | Suite     |                  0 |            0
  6 | 101         | Double    |                  1 |         4000
  7 | 203         | Single    |                  0 |            0
(7 rows)
*/

-- R2: Guests with more than one booking (all statuses, grouped by guest id).
SELECT g.id, g.firstname, g.lastname, COUNT(*) AS bookings
FROM guests g JOIN bookings b ON b.guest_id = g.id
GROUP BY g.id, g.firstname, g.lastname
HAVING COUNT(*) > 1
ORDER BY g.id;
/* Output:
 id | firstname | lastname | bookings 
----+-----------+----------+----------
  1 | Rahul     | Verma    |        2
  2 | Meera     | Nair     |        2
  6 | Daniel    | Joseph   |        2
(3 rows)
*/

-- R3: Rooms free on the nights of 12 and 13 March; half-open ranges, so checkout day frees the room.
SELECT r.id, r.room_number, r.room_type, r.price_per_night
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1 FROM bookings b
  WHERE b.room_id = r.id AND LOWER(b.status) = 'confirmed'
    AND b.checkin < DATE '2026-03-14' AND b.checkout > DATE '2026-03-12')
ORDER BY r.id;
/* Output:
 id | room_number | room_type | price_per_night 
----+-------------+-----------+-----------------
  2 | 102         | Double    |            4000
  3 | 103         | Twin      |            3800
  4 | 201         | Family    |            6500
  5 | 202         | Suite     |                
  7 | 203         | Single    |               0
(5 rows)
*/

-- R4: Nights per room in March; booked_nights sums bookings, occupied_nights counts each date once.
SELECT r.id, r.room_number, COUNT(n.night) AS booked_nights,
       COUNT(DISTINCT n.night) AS occupied_nights
FROM rooms r
LEFT JOIN bookings b ON b.room_id = r.id AND LOWER(b.status) = 'confirmed'
LEFT JOIN LATERAL (
  SELECT d::date AS night
  FROM generate_series(GREATEST(b.checkin, DATE '2026-03-01')::timestamp,
                       (LEAST(b.checkout, DATE '2026-04-01') - 1)::timestamp,
                       INTERVAL '1 day') d
  WHERE b.id IS NOT NULL
) n ON TRUE
GROUP BY r.id, r.room_number
ORDER BY r.id;
/* Output:
 id | room_number | booked_nights | occupied_nights 
----+-------------+---------------+-----------------
  1 | 101         |             7 |               5
  2 | 102         |             3 |               3
  3 | 103         |             0 |               0
  4 | 201         |             3 |               3
  5 | 202         |             0 |               0
  6 | 101         |             1 |               1
  7 | 203         |             0 |               0
(7 rows)
*/

-- ===== 5.2 DATA AUDIT =====

-- A01: Overlapping confirmed bookings for the same room (double booking).
-- Cause: availability not checked, or two requests racing. Prevent: EXCLUDE USING gist (room_id WITH =, daterange(checkin,checkout) WITH &&) WHERE (LOWER(status)='confirmed'), needs btree_gist.
SELECT a.room_id, a.id AS booking_a, a.checkin, a.checkout, b.id AS booking_b, b.checkin, b.checkout
FROM bookings a JOIN bookings b ON a.room_id = b.room_id AND a.id < b.id
 AND a.checkin < b.checkout AND b.checkin < a.checkout
WHERE LOWER(a.status)='confirmed' AND LOWER(b.status)='confirmed';
/* Output:
 room_id | booking_a |  checkin   |  checkout  | booking_b |  checkin   |  checkout  
---------+-----------+------------+------------+-----------+------------+------------
       1 |         1 | 2026-03-10 | 2026-03-14 |         2 | 2026-03-12 | 2026-03-15
(1 row)
*/

-- A02: Checkout on or before checkin (negative or zero nights).
-- Cause: missing date-order validation. Prevent: CHECK (checkout > checkin).
SELECT id, checkin, checkout, checkout - checkin AS nights, totalprice, status FROM bookings WHERE checkout <= checkin;
/* Output:
 id |  checkin   |  checkout  | nights | totalprice |  status   
----+------------+------------+--------+------------+-----------
  3 | 2026-03-05 | 2026-03-03 |     -2 |       8000 | confirmed
  4 | 2026-03-20 | 2026-03-20 |      0 |       3800 | confirmed
(2 rows)
*/

-- A03: Booking created after its own check-in date.
-- Cause: past dates accepted (or an unflagged back-office entry). Prevent: CHECK (checkin >= created_at::date).
SELECT id, checkin, checkout, created_at, status FROM bookings WHERE checkin < created_at::date;
/* Output:
 id |  checkin   |  checkout  |     created_at      |  status   
----+------------+------------+---------------------+-----------
  5 | 2026-02-10 | 2026-02-13 | 2026-02-20 12:00:00 | confirmed
(1 row)
*/

-- A04: Bookings pointing to a room or guest that does not exist.
-- Cause: unvalidated ids or hard delete. Prevent: FOREIGN KEY (room_id), FOREIGN KEY (guest_id).
SELECT b.id, b.room_id, r.id IS NULL AS room_missing, b.guest_id, g.id IS NULL AS guest_missing
FROM bookings b LEFT JOIN rooms r ON r.id=b.room_id LEFT JOIN guests g ON g.id=b.guest_id
WHERE r.id IS NULL OR g.id IS NULL;
/* Output:
 id | room_id | room_missing | guest_id | guest_missing 
----+---------+--------------+----------+---------------
  6 |       9 | t            |        7 | f
  7 |       2 | f            |       42 | t
(2 rows)
*/

-- A05: Status not in the canonical lowercase set.
-- Cause: free-text status written by different code paths. Prevent: CHECK (status IN ('confirmed','cancelled')) or an enum.
SELECT id, status FROM bookings WHERE status NOT IN ('confirmed','cancelled');
/* Output:
 id |  status   
----+-----------
  8 | Confirmed
(1 row)
*/

-- A06: Total price differs from nights x room rate (assumes no discounts or extras).
-- Cause: price trusted from the client or not recalculated after edits. Prevent: server-side calculation plus trigger.
SELECT b.id, b.checkout-b.checkin AS nights, r.price_per_night, b.totalprice,
       (b.checkout-b.checkin)*r.price_per_night AS expected
FROM bookings b JOIN rooms r ON r.id=b.room_id
WHERE b.totalprice IS DISTINCT FROM (b.checkout-b.checkin)*r.price_per_night;
/* Output:
 id | nights | price_per_night | totalprice | expected 
----+--------+-----------------+------------+----------
  3 |     -2 |            4000 |       8000 |    -8000
  4 |      0 |            3800 |       3800 |        0
  8 |      3 |            6500 |      21000 |    19500
(3 rows)
*/

-- A07: Same booking charged more than once.
-- Cause: double submit or payment retry. Prevent: UNIQUE (booking_id, kind) WHERE status='captured' (if instalments are not allowed), idempotency key.
SELECT booking_id, amount, paid_at, COUNT(*) FROM payments WHERE kind='charge' AND status='captured'
GROUP BY booking_id, amount, paid_at HAVING COUNT(*) > 1;
/* Output:
 booking_id | amount |       paid_at       | count 
------------+--------+---------------------+-------
          2 |   7500 | 2026-02-03 11:31:00 |     2
(1 row)
*/

-- A08: Captured amount greater than the booking total.
-- Cause: duplicate or wrong-amount charge. Prevent: trigger limiting net captured amount to totalprice.
SELECT b.id, b.totalprice, SUM(p.amount) AS captured FROM bookings b JOIN payments p ON p.booking_id=b.id
WHERE p.status='captured' AND p.kind='charge' GROUP BY b.id, b.totalprice HAVING SUM(p.amount) > b.totalprice;
/* Output:
 id | totalprice | captured 
----+------------+----------
  2 |       7500 |    15000
  8 |      21000 |    25000
(2 rows)
*/

-- A09: depositpaid is true but no payment was captured.
-- Cause: flag set by the client or before the gateway result. Prevent: derive from payments, or trigger.
SELECT b.id, b.status, b.depositpaid, p.status AS payment_status FROM bookings b LEFT JOIN payments p ON p.booking_id=b.id
WHERE b.depositpaid AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.booking_id=b.id AND x.status='captured' AND x.kind='charge');
/* Output:
 id |  status   | depositpaid | payment_status 
----+-----------+-------------+----------------
 11 | confirmed | t           | failed
  7 | confirmed | t           | 
(2 rows)
*/

-- A10: Cancelled booking with money captured and no refund.
-- Cause: cancellation does not trigger a refund (confirm refund policy). Prevent: transactional cancel flow and reconciliation check.
SELECT b.id, b.status, p.amount FROM bookings b JOIN payments p ON p.booking_id=b.id
WHERE LOWER(b.status)='cancelled' AND p.kind='charge' AND p.status='captured'
 AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.booking_id=b.id AND x.kind='refund' AND x.status='captured');
/* Output:
 id |  status   | amount 
----+-----------+--------
  9 | cancelled |   7600
(1 row)
*/

-- A11: Payment for a booking that does not exist.
-- Cause: booking deleted or never saved after charge. Prevent: FOREIGN KEY (booking_id).
SELECT p.* FROM payments p LEFT JOIN bookings b ON b.id=p.booking_id WHERE b.id IS NULL;
/* Output:
 id | booking_id | amount |  kind  |  status  |       paid_at       
----+------------+--------+--------+----------+---------------------
  7 |         15 |   4000 | charge | captured | 2026-02-24 13:00:00
(1 row)
*/

-- A12: Payment timestamp earlier than its booking.
-- Cause: clock or timezone mismatch, or non-atomic writes. Prevent: server-generated timestamps, trigger.
SELECT p.id, p.booking_id, p.paid_at, b.created_at FROM payments p JOIN bookings b ON b.id=p.booking_id WHERE p.paid_at < b.created_at;
/* Output:
 id | booking_id |       paid_at       |     created_at      
----+------------+---------------------+---------------------
  9 |          6 | 2026-02-15 08:40:00 | 2026-02-15 08:45:00
(1 row)
*/

-- A13: Duplicate room numbers.
-- Cause: admin room creation lacks a uniqueness check. Prevent: UNIQUE (room_number).
SELECT room_number, COUNT(*), array_agg(id ORDER BY id) AS ids, array_agg(room_type ORDER BY id) AS types
FROM rooms GROUP BY room_number HAVING COUNT(*) > 1;
/* Output:
 room_number | count |  ids  |      types      
-------------+-------+-------+-----------------
 101         |     2 | {1,6} | {Single,Double}
(1 row)
*/

-- A14: Room price missing, zero or negative.
-- Cause: price not required or validated. Prevent: price_per_night NOT NULL CHECK (price_per_night > 0).
SELECT id, room_number, room_type, price_per_night FROM rooms WHERE price_per_night IS NULL OR price_per_night <= 0;
/* Output:
 id | room_number | room_type | price_per_night 
----+-------------+-----------+-----------------
  5 | 202         | Suite     |                
  7 | 203         | Single    |               0
(2 rows)
*/

-- A15: Duplicate guest accounts by case-insensitive email.
-- Cause: email not normalised. Prevent: CREATE UNIQUE INDEX ON guests (LOWER(email)).
SELECT LOWER(email) AS email, COUNT(*), array_agg(id ORDER BY id) AS ids FROM guests GROUP BY LOWER(email) HAVING COUNT(*) > 1;
/* Output:
          email          | count |  ids  
-------------------------+-------+-------
 rahul.verma@example.com |     2 | {1,4}
(1 row)
*/

-- A16: Invalid email or missing phone.
-- Cause: weak form/API validation. Prevent: NOT NULL and a basic format CHECK on email; NOT NULL on phone if mandatory.
SELECT id, email, phone FROM guests WHERE email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' OR phone IS NULL;
/* Output:
 id |          email          |   phone    
----+-------------------------+------------
  3 | arjun.mehta@example.com | 
  5 | fatima.khanexample.com  | 9800000005
(2 rows)
*/

-- A17: Booking or message dated before the guest record was created.
-- Cause: wrong guest linked, backdated data or bad migration. Prevent: trigger comparing timestamps.
SELECT 'booking' AS source, b.id, g.id AS guest_id, b.created_at, g.created_at AS guest_created
FROM bookings b JOIN guests g ON g.id=b.guest_id WHERE b.created_at::date < g.created_at
UNION ALL
SELECT 'message', m.id, g.id, m.created_at, g.created_at
FROM messages m JOIN guests g ON g.id=m.guest_id WHERE m.created_at::date < g.created_at;
/* Output:
 source  | id | guest_id |     created_at      | guest_created 
---------+----+----------+---------------------+---------------
 booking |  9 |        8 | 2026-02-22 07:40:00 | 2026-02-25
 message |  4 |        8 | 2026-02-22 07:45:00 | 2026-02-25
(2 rows)
*/

-- A18: Message from a guest that does not exist.
-- Cause: unvalidated id or guest deletion. Prevent: FOREIGN KEY (guest_id).
SELECT m.* FROM messages m LEFT JOIN guests g ON g.id=m.guest_id WHERE g.id IS NULL;
/* Output:
 id | guest_id |    subject     |     created_at      | is_read 
----+----------+----------------+---------------------+---------
  3 |       99 | Refund request | 2026-02-23 18:30:00 | f
(1 row)
*/

-- ===== 5.3 FROM DATA TO API (Restful-booker) =====
-- Result: the API accepted both problems on create. Made-up data only.
-- P1, inverted dates (A02):
--   curl -i -X POST https://restful-booker.herokuapp.com/booking -H "Content-Type: application/json" -H "Accept: application/json" -d '{"firstname":"Test","lastname":"Inverted","totalprice":8000,"depositpaid":false,"bookingdates":{"checkin":"2026-12-20","checkout":"2026-12-18"}}'
--   Request date/time: 2026-12-05 17:28 IST (Postman for Web 12.39.6, same laptop)
--   Response: 200 OK, bookingid 18262; response echoes checkin 2026-12-20, checkout 2026-12-18. Accepted.
--   Evidence: evidence/BUG-02_request_response.png
--   Read-back with GET /booking/18262 (17:31 IST): 200 OK, inverted dates stored. evidence/BUG-02_readback.png
-- P2, negative total price (related to A06):
--   curl -i -X POST https://restful-booker.herokuapp.com/booking -H "Content-Type: application/json" -H "Accept: application/json" -d '{"firstname":"Test","lastname":"Price","totalprice":-8000,"depositpaid":true,"bookingdates":{"checkin":"2026-12-20","checkout":"2026-12-22"}}'
--   Request date/time: 2026-12-05 17:29 IST (Postman for Web 12.39.6, same laptop)
--   Response: 200 OK, bookingid 18542; response echoes totalprice -8000, depositpaid true. Accepted.
--   Evidence: evidence/BUG-03_request_response.png
--   Read-back with GET /booking/18542 (17:33 IST) returned 404 (cause unconfirmed). Re-created with -8000 and read as GET /booking/2256 (18:05 IST): 200, totalprice -8000 stored. evidence/BUG-03_readback.png

-- ===== 5.4 BUG REPORT (data) =====
-- Title: Room id 1 has two confirmed bookings for the nights of 12 and 13 March 2026
-- Kind: Data problem
-- Environment: PostgreSQL 16.15 on dbfiddle.uk (https://dbfiddle.uk/s6287rNL); ASUS TUF Gaming A15 (FA506NCR), Windows 11 Home 26H2 (build 26300.10075), Google Chrome 158.0.8127.89; run on 2026-12-05, about 17:21 IST
-- Steps: 1) Load the provided schema and data. 2) Run query A01.
-- Actual: bookings 1 (10-14 March) and 2 (12-15 March) are both confirmed for room_id 1.
-- Expected: confirmed bookings for one room never share a night (checkout day frees the room, per the assessment's rule in 5.1).
-- Severity: Critical. One of two guests cannot be given the room; both have captured payments, and booking 2 was charged twice (A07).
-- Priority: P0. Both stays start within two weeks of "now", so affected guests need contacting immediately.
-- Evidence: A01 output above; evidence/BUG-01_query_output.png; full run in evidence/SQL_dbfiddle_outputs.pdf.
-- Suggested fix: check availability inside the booking transaction and add the exclusion constraint given at A01.
