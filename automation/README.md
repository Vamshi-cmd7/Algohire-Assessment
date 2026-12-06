# Automation (bonus)

Three API tests in Python (pytest + requests), covering test cases from the Part 3 sheet:

| Test | Purpose |
|---|---|
| test_create_then_read_booking_matches | Happy path with status, header, body and response-time assertions |
| test_update_without_credentials_is_refused | Authentication check (403) |
| test_booking_with_checkout_before_checkin_is_rejected | Reproduces BUG-02; fails until the API validates dates |

## Run
    pip install -r requirements.txt
    set API_USER=<from the API documentation>     (Windows cmd; use export on macOS/Linux)
    set API_PASSWORD=<from the API documentation>
    pytest -v

Credentials are read from environment variables only. Each test creates and removes its own data because the API is shared and resets.
