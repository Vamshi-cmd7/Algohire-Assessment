import requests
from conftest import BASE_URL, HEADERS, valid_booking


def test_create_then_read_booking_matches(booking):
    """Automates: create a booking and read it back (core happy path)."""
    r = requests.get(f"{BASE_URL}/booking/{booking}", headers={"Accept": "application/json"}, timeout=15)
    assert r.status_code == 200
    assert "application/json" in r.headers["Content-Type"]
    body = r.json()
    assert body["firstname"] == "Asha"
    assert body["totalprice"] == 3000
    assert body["bookingdates"] == {"checkin": "2027-01-10", "checkout": "2027-01-12"}
    assert r.elapsed.total_seconds() < 3


def test_update_without_credentials_is_refused(booking):
    """Automates: authentication failure must not allow changes."""
    r = requests.put(f"{BASE_URL}/booking/{booking}", json=valid_booking(firstname="Nope"), headers=HEADERS, timeout=15)
    assert r.status_code == 403


def test_booking_with_checkout_before_checkin_is_rejected():
    """Automates BUG-02. Expected to FAIL today: the API returns 200 and stores the booking."""
    body = valid_booking(bookingdates={"checkin": "2027-01-12", "checkout": "2027-01-10"})
    r = requests.post(f"{BASE_URL}/booking", json=body, headers=HEADERS, timeout=15)
    assert 400 <= r.status_code < 500, f"got {r.status_code}"
