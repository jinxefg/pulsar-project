# Pulsar ✳

Letters to future you. Write one honestly, seal it, pick the day it arrives —
or seal it for *the day you'll need it*. No peeking either way.

- **The seal is the product.** A sealed letter cannot be reopened early. You
  can see the envelope (a note, the arrival date) but never the words.
- **Two seals, one ritual.** Date-sealed letters arrive on their day. Warm
  letters ("open when you feel worthless / can't sleep / want to quit") sit on
  their own shelf, guarded by ceremony instead of a clock.
- **Arrival, not notification.** A letter lands when you open the app and find
  it waiting.

## v0 scope (decided 2026-07-10)

Writing-ritual-first · text-only · Flutter + web/PWA + Supabase later
(the Marginalia playbook). Local storage now; accounts + sync are the natural
next build.

## Layout

```
CONCEPT.md   — the living concept doc (decisions, landscape, naming)
app/         — the Flutter app
```

## Develop

```
cd app
flutter test      # model + store + widget suites
flutter analyze
flutter build web # the PWA target
```
