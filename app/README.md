# Pulsar — the app

Flutter app for Pulsar (letters to future you). See the repo root README and
CONCEPT.md for what this is.

- `lib/models/` — Letter, seal kinds, derived letter state (the no-peek rule
  lives in the model: state is computed, never stored)
- `lib/store/` — one-JSON-doc persistence behind a platform seam
  (documents-dir file on device, localStorage on web; sync replaces this)
- `lib/ui/` — Write (the ritual, the front door) · Sealed (arrivals, transit,
  the "open when..." shelf) · Archive (opened letters)

`flutter test` runs without any device SDKs.
