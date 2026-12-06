import os
import pytest
import requests

BASE_URL = os.environ.get("BASE_URL", "https://restful-booker.herokuapp.com")
HEADERS = {"Content-Type": "application/json", "Accept": "application/json"}


def valid_booking(**overrides):
    body = {
        "firstname": "Asha",
        "lastname": "Testerly",
        "totalprice": 3000,
        "depositpaid": True,
        "bookingdates": {"checkin": "2027-01-10", "checkout": "2027-01-12"},
        "additionalneeds": "Breakfast",
    }
    body.update(overrides)
    return body


@pytest.fixture(scope="session")
def token():
    user, password = os.environ.get("API_USER"), os.environ.get("API_PASSWORD")
    if not user or not password:
        pytest.skip("Set API_USER and API_PASSWORD (see README)")
    r = requests.post(f"{BASE_URL}/auth", json={"username": user, "password": password}, headers=HEADERS, timeout=15)
    assert r.status_code == 200 and "token" in r.json()
    return r.json()["token"]


@pytest.fixture
def booking(token):
    """Creates its own booking and deletes it afterwards (the API resets and is shared)."""
    r = requests.post(f"{BASE_URL}/booking", json=valid_booking(), headers=HEADERS, timeout=15)
    assert r.status_code == 200
    booking_id = r.json()["bookingid"]
    yield booking_id
    requests.delete(f"{BASE_URL}/booking/{booking_id}", headers={"Cookie": f"token={token}"}, timeout=15)
