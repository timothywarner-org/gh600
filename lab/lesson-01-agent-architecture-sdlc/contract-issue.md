## Goal
Return 404, not 500, for an unknown VIN

## Acceptance criteria
- GET /recalls/{vin} returns 404 with a message
- The check-in page shows a not-found message for an unknown VIN
- Unit tests cover the unknown VIN in both places

## Constraints
- Change only src/recalls/ and src/checkin/
- No new dependencies
