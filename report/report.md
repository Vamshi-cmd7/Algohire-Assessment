# QA Assessment Findings

**Website:** https://automationintesting.online/  
**Version observed:** restful-booker-platform v2.2  
**Environment:** Windows 11 Home; Chrome 158; AI-assisted browser interaction and Postman for Web evidence supplied in the package  
**Test dates:** 5-6 December 2026 (Asia/Kolkata)

> **Evidence integrity:** The browser and API observations below were AI-assisted or supplied as existing evidence; the candidate has not personally reproduced them. They are reported as observed evidence, not as the candidate's independent manual test results. The three timed exploratory sessions and a real booking remain incomplete.

## Part 1: Product brief

### Intended users
1. **Guest / prospective booker** — browse room types, compare facilities and price, check availability, reserve a room, and receive a clear confirmation or recoverable error.
2. **Owner / B&B manager** — maintain rooms and pricing, review bookings, respond to messages, manage branding/reporting, and keep public inventory accurate.
3. **Support/contact visitor** — submit and track a service or pre-arrival request through the public contact form.
4. **Operations / maintenance staff** — use room and availability information to prepare rooms and resolve conflicts (implied role; permissions should be confirmed).

### Core flows
- **Browse:** Home -> room cards -> check-in/check-out -> filtered/available rooms -> room details.
- **Book:** Choose room -> set stay dates -> enter guest details -> reserve -> receive confirmation; owner can then view/manage the booking.
- **Contact:** Enter name, email, phone, subject and message -> submit -> owner receives it in admin -> owner reads/responds.
- **Admin:** Login -> rooms/bookings/messages/branding/report areas -> create/update/delete data -> public site consumes the updated state.

### Top five risks
1. **Booking overlap / wrong availability (P0)** — can cause double bookings, cancellations and reputational or revenue loss.
2. **Guest checkout date and total-price calculation (P0)** — wrong charges and disputes; affects payment and trust.
3. **Admin/public state disagreement (P0)** — room or booking changes fail to reach the public site.
4. **Authentication and destructive actions (P0)** — unauthorized room/message/booking changes could damage operations.
5. **Contact-form or guest-data validation (P1)** — lost or unusable inquiries and exposure to malformed personal data.

### Assumptions
- Checkout morning releases the room for a new stay.
- A booking cannot start after or on the checkout date as an overlapping stay.
- Public prices are nightly and taxes/deposit terms are shown before booking.
- Admin credentials are for trusted staff; guest accounts are not in scope.

### Questions for the product owner
- What is the exact cancellation and refund policy?
- Are check-in/check-out times and checkout-release semantics fixed?
- Which fields are mandatory, and what are the maximum lengths?
- Should inaccessible rooms be excluded from public inventory?
- Can duplicate room numbers exist?
- Is admin success immediate across public pages, or should there be a documented refresh/cache window?
- What browsers, devices and accessibility standard are required?

## Part 2: Exploratory testing

### Exploratory evidence status
Only one focused browser investigation is recorded below. It lasted about 3 minutes 25 seconds; this does **not** satisfy the required three 45-60 minute sessions. The earlier draft described intended charters as though they were completed sessions; that was inaccurate and has been corrected. The observations were made in an AI-assisted browser session and should be repeated and understood by the candidate before submission.

### Focused investigation - Admin room creation to public listing
- **Charter:** Check whether a room created in the admin area appears on the public site and in the room API. Heuristic: state-transition tour and integration boundaries.
- **Time:** 2026-12-05 18:37:45-18:41:10 IST (3m25s; includes a two-minute wait).
- **Precondition/test data:** Admin room list showed rooms 101, 102, 103 and 999; 8482 was unused. Created room 8482, type Single, price 137, inaccessible, with no features. The public page showed its default dates, check-in 05/12/2026 and check-out 06/12/2026.
- **Tried:** Created room 8482 in `/admin/rooms`; recorded the successful `/api/room` response; hard-refreshed the public page and checked the room cards; waited two minutes and repeated the page/API check; deleted the temporary room and verified it was gone from both admin and API.
- **Observed:** Admin displayed room 8482. `GET /api/room` returned HTTP 200 and included `{ "roomName": "8482", "roomPrice": 137, "roomid": 5 }`. The refreshed public page showed only three cards priced £100, £150 and £225; it did not display 8482 or £137. The same mismatch remained after two minutes. After cleanup, the admin list and API no longer contained 8482.
- **Surprise:** The API included the new room while the public listing did not, even after a hard refresh and a two-minute wait. This is stronger evidence of a public UI/listing integration discrepancy than the earlier unverified #777 note.
- **Questions raised:** Is the public list intentionally restricted to a curated subset? If so, where is the publish/visibility state shown to the owner? Does the public site apply another eligibility filter?
- **Covered/skipped:** For room 8482, admin create/list, public page, API response, propagation wait and cleanup. Did not complete a booking or run the required three full-duration sessions.
- **Evidence:** `evidence/room-8482-admin.png`, `evidence/room-8482-public-after-2min.png`, and `evidence/room-8482-api.txt`.
- **Follow-up status:** A separate AI-assisted attempt created room 8483 (Single, accessible=false, £137) and observed it in admin. After a public-page hard refresh, the page showed three room cards and no 8483. The accessible Network view exposed only part of the request list; no `/api/room` entry or response body was verified. A future-date search for 15/01/2027-16/01/2027 was submitted, but the browser tool did not provide a verifiable post-search page state. Therefore, whether 8483 appears in search results is **unverified**. No new screenshots were saved for this follow-up. The user confirmed manually deleting room 8483; cleanup was not independently rechecked.

## Part 3: Test case design
The 35 cases are in `test-cases/test-cases.xlsx`. It includes every required column plus an `Automate First` flag and automation rationale.

## Part 4: API testing

The supplied Postman collection-run evidence records 30 requests and 87 assertions: 77 passed and 10 failed; a second run is reported with the same totals. These are historical, AI-assisted results from 5 December 2026, not a fresh run in this session. Evidence: `evidence/API_run_failures_1of2.png` and `evidence/API_run_failures_2of2.png`.

### Coverage and notable results
- Authentication, booking create/read/update/delete, invalid payloads, and boundary values were exercised.
- Cookie-token and Basic authentication were accepted for protected updates; missing or invalid credentials were rejected with 403 in the recorded checks.
- The failed checks include checkout before check-in (200), negative price (200), missing first name (500), text price (200), invalid date text (200), same-day dates (200), 30 February (200), empty names (200), decimal price (99.99 sent, 99 returned), and wrong-password authentication (200).
- Read-back evidence confirms the reversed-date booking and a negative-price booking were stored. Several other failures still require read-back or response-body evidence. A 200 response for wrong credentials alone does not establish that authentication succeeded; inspect the response body and token before classifying it.

The collection/environment files contain blank credentials; none are reproduced here. The test target is the shared demo API. No API requests were replayed for this report update, to avoid creating more shared test data.

## Part 5: SQL data verification

The supplied SQL package includes four required reporting queries and 18 data-audit queries against its seeded PostgreSQL data. The recorded outputs flag, among other items, overlapping bookings, zero/negative stays, missing room/guest references, duplicate charges, mismatched totals, duplicate room numbers, invalid contact data and payment inconsistencies. SQL source: `sql/setup.sql` and `sql/queries.sql`; the supplied output is `evidence/SQL_dbfiddle_outputs.pdf`.

These are findings in a synthetic dataset, not observations about the live booking site. The query comments document assumptions, including case-insensitive booking status and half-open stay dates.

## Part 6: Bug report evidence from this investigation

### BUG-WEB-001 - Admin-created room is absent from public room listing
- **Kind:** UI/API integration defect.
- **Environment:** automationintesting.online, Windows, Chrome/Chromium browser session, 2026-12-05 18:38-18:41 IST.
- **Steps:** Sign in to admin; create unused room 8482 (Single, £137); confirm it appears in the admin list and `GET /api/room`; hard-refresh the public home; check all displayed room cards; wait two minutes and repeat.
- **Actual:** API returned HTTP 200 with room 8482 / price 137, while the public list continued to show only £100, £150 and £225 rooms. No room 8482 or £137 card appeared after refresh or the two-minute wait.
- **Expected:** A newly created room intended for sale is available in the public listing, or admin clearly indicates that a separate publish/visibility action is required. Expectation: assessment requirement to check admin changes reaching the public site; confirm business rule with the product owner.
- **Severity/priority:** Major / P1. New inventory is unavailable to prospective guests, potentially losing bookings; existing public rooms remain bookable.
- **Cleanup:** Deleted room 8482; confirmed absent from admin and API at 18:41:10 IST.
- **Evidence:** Admin screenshot, public post-wait screenshot, and API response excerpt in `evidence/`.

### API validation observations (historical evidence; independently reproduce before filing)

| Draft finding | Recorded evidence | Confidence / next check |
|---|---|---|
| Checkout before check-in accepted | POST returned 200; GET read-back confirmed the impossible dates were stored | Strong candidate; reproduce safely in an isolated test environment |
| Negative total price accepted | POST returned 200; a later GET confirmed -8000 stored | Strong candidate; test reset behavior is inconsistent |
| Decimal price changed | 99.99 request reportedly returned 99 | Read-back and response capture still pending |
| Invalid date normalized | `not-a-date` reportedly returned as `0NaN-aN-aN`; 30 February reportedly normalized to 2 March | Read-back/controlled validation still pending |
| Wrong password returned 200 | Status recorded; response body/token not captured | Not enough evidence to conclude authentication bypass |

Source drafts are in `report/api-findings.md` and `report/api-bug-drafts.md`; screenshots are in `evidence/`. These API findings were generated in the same AI-assisted Postman session. The source notes show shared-environment resets and inconsistent record persistence; do not present uncertain entries as confirmed defects.

## Part 7: Test strategy and improvements

### Test pyramid
- **Unit (largest):** date rules, overlap logic, checkout semantics, price totals, validation and state transitions.
- **API/contract:** availability, booking create/read/update/delete, admin CRUD, auth, messages and error contracts. Fastest end-to-end coverage after units.
- **UI end-to-end (small):** smoke-critical journeys: browse/availability, reserve, contact, admin room update reflected publicly.
- **Manual exploratory:** 45-60 minute sessions around risk clusters, state changes, interrupts, mobile/assistive technology and cross-system disagreement.

### Smoke suite
Public home loads; room cards load; availability search works; valid booking completes; valid contact submits; admin login works; room list loads; public/admin basic navigation works.

### Regression suite
Automate date and overlap boundaries, price/checkout calculations, CRUD, validation, admin/public propagation, auth failures, message read states, mobile layout and accessibility smoke checks.

### Release checklist
- All P0/P1 tests pass; no open blocker/critical defects.
- Public/admin inventory agree.
- API contract and error payload checks pass.
- Smoke suite passes on target browsers.
- Accessibility scan has no critical violations.
- Test data reset/cleanup is complete.
- Monitoring and rollback owner identified.

### Test data and flakiness
Use unique made-up prefixes (for example `QA-<timestamp>`), cleanup hooks, API setup for UI tests, fixed dates, isolated room records and environment-specific accounts. Avoid shared mutable records or sleep-based waits; wait for UI/API state. Quarantine consistently failing tests with owner and ticket.

### Quality measures
1. **P0 escape defects / booking integrity defects** — direct customer and revenue impact.
2. **P0/P1 regression pass rate** — exposes release confidence without hiding low-level noise.
3. **Mean time to detect and resolve cross-layer defects** — encourages faster API/UI/database agreement and ownership.

### Prioritized improvements
| Priority | Problem | Change | Effort / value |
|---|---|---|---|
| P0 | Admin/public room propagation is unclear | Publish room changes atomically or add explicit "published" state and cache invalidation | Medium effort / high value |
| P0 | Availability overlap can double-book | Centralize availability checks and enforce overlap constraints at API/database layers | Medium-high / very high |
| P1 | Contact validation feedback depends on server round trips | Add accessible inline validation and preserve entered values | Low-medium / high |
| P1 | Shared environment is mutable | Provision named test tenants/seed reset and unique test identifiers | Medium / high |
| P2 | Accessibility and state announcements are not explicit | Add labels, landmarks, focus management and live-region feedback | Medium / high |

## Environment evidence
- Loaded public listing: `evidence/room-8482-public.png`
- Loaded admin room record: `evidence/room-8482-admin.png`
- Live observations: invalid contact input and `/admin/rooms` negative-room validation.

## Completion status
- **Completed as artifacts:** product brief, 35-case workbook, SQL scripts/output, API collection and historical run evidence, test-strategy recommendations.
- **Not completed:** three 45-60 minute exploratory sessions; candidate's independent reproduction of browser/API findings; verified future-date result for room 8483; completed public booking; final candidate video; and a fresh run of the API automation suite.
- Do not represent these outstanding activities as done. Before submission, the candidate should perform them, replace AI-assisted evidence with their own, verify cleanup, and update this report.
