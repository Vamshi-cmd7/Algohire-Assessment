# API findings (Restful-booker)
Environment: Postman for Web 12.39.6-261204-0231, ASUS TUF Gaming A15 (FA506NCR), Windows 11 Home 26H2 (build 26300.10075), Google Chrome 158.0.8127.89
Run: Postman collection runner, 2026-12-05 17:46 IST, 30 requests, 87 tests, 77 passed, 10 failed, 0 errors. A 17:41 run gave the same totals.
Evidence: evidence/API_run_failures_1of2.png, evidence/API_run_failures_2of2.png

## Authentication
| Claim | How checked | Result |
|---|---|---|
| POST /auth with valid credentials returns a token | AUTH-01 | passed (200, token) |
| Token sent as a Cookie authorises update and delete | CH-04, CH-05, CH-06 | passed |
| Basic auth also authorises an update | AUTH-06 | passed (200) |
| Update without credentials is refused | AUTH-03 | passed (403) |
| Update with an invalid token is refused | AUTH-04 | passed (403) |
| Token sent as a Bearer header is not accepted | AUTH-05 | passed (403) |
| Delete without credentials is refused | AUTH-07 | passed (403) |
| Wrong password at /auth returns an error status | AUTH-02 | FAILED: returned 200 (response body still to be captured) |

Not yet checked: a token or Basic header on endpoints that do not need it; wrong Basic password; delete with an invalid token.

## Failures
| Request | Observed | Status |
|---|---|---|
| AUTH-02 wrong password | 200 | capture response body |
| NEG-01 checkout before check-in | 200 | confirmed stored earlier (booking 18262) |
| NEG-02 negative price | 200 | confirmed stored (booking 2256, 18:05 IST) |
| NEG-03 missing firstname | 500 | capture request and response |
| NEG-04 price as text | 200 | read-back needed |
| NEG-05 invalid date text | 200 | read-back needed |
| EDGE-01 same-day check-in and checkout | 200 | question for product owner: are zero-night stays allowed? |
| EDGE-02 30 February | 200 | read-back needed |
| EDGE-03 empty names | 200 | read-back needed |
| EDGE-04 price 99.99 | 200, response price 99 | value altered without warning; read-back needed |
