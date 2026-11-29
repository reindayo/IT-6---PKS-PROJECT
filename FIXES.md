# What was fixed (simple version)

1. **Double booking is now blocked.** Before, two guests could book the same
   room on the same dates. A check was added inside the trigger
   `validate_schedule_rules()` in `schema_and_seed.sql`. Checking out and
   checking in on the same day is still allowed.
2. **Phone number check fixed.** The pattern had a typo (`63+9...`). It now
   accepts `+63 917 123 4567` and `0917 123 4567`.
3. **Deleting a booking that does not exist** now says "not found" (404)
   instead of pretending it worked.
4. **Numbers come back as numbers.** IDs and peso amounts used to come back
   as text (like `"17"`). Two lines in `db.js` fix this, so the long
   `normalizeNumbers` helper in `server.js` was removed.
5. **Simpler logo code.** The server just sends `public/assets/pk-logo.jpg`
   instead of searching folders for an image.
6. **queries.sql:** fixed the typo "Personss", fixed D2 (it deleted 0 rows
   because customer 12 had no booking after Dec 1), and added D4, an
   example that shows double booking being rejected.

## How to run (quick)
1. `createdb -U postgres pks_resort`
2. `psql -U postgres -d pks_resort -f schema_and_seed.sql`
3. Copy `.env.example` to `.env` and put your PostgreSQL password.
4. `npm install` then `npm start`, open http://localhost:3000
5. For the demo: `psql -U postgres -d pks_resort -f queries.sql`
   (Tip: re-run step 2 on a fresh database before presenting, because
   queries.sql really changes the data.)
