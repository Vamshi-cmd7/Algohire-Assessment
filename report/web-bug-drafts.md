# Website bug drafts (reproduce by hand before submitting)

Environment: https://automationintesting.online (restful-booker-platform v2.2). Evidence below was captured by an automated browser session; add your own environment and times when you reproduce.

## BUG-08: Room created in admin is in GET /api/room but not on the public home page
- Kind: Bug (admin and public site interaction; API and screen disagree)
- Steps: 1) In admin, create a room with an unused number. 2) Hard-refresh the public home page and let it finish loading. 3) Compare the room cards with the GET /api/room response. 4) Wait 2 minutes and repeat. 5) Click Check Availability for free future dates and compare again.
- Observed 2026-12-05 18:38 to 18:40 IST: room 8482 (Single, 137) in admin and in GET /api/room; public cards showed only 100, 150 and 225. Room 999, listed in admin, also had no public card. Step 5 not yet run.
- Expected: an available room created by the owner is offered to guests. Confirm with the product owner whether a publish step or filter is intended.
- Severity: High. A room that cannot be seen cannot be booked.
- Priority: P1.
- Evidence: evidence/BUG-08_admin_room_8482.png, BUG-08_public_after_2min.png, BUG-08_api.txt, BUG-08_cleanup.png

## BUG-09: "Refreshments" label overlaps the "Safe" checkbox in the admin create-room form
- Kind: UI bug
- Steps: 1) Log in to admin and open Rooms. 2) Look at the feature checkboxes at a window width of about 1095 px.
- Actual: the Safe checkbox covers part of the word "Refreshments".
- Expected: each label and checkbox is fully readable.
- Severity: Low. Priority: P3.
- Evidence: evidence/BUG-09_admin_feature_labels.png
