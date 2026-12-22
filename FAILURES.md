# FAILURES.md — Pulsar

A running log of what broke, why, how we fixed it, and what it cost. Newest first.

Why this file exists: the most useful artifact from building isn't the demo, it's the
list of where it went wrong. It doubles as (1) a debugging aid — "have we hit this
before?" — and (2) the single most credible thing to publish ("I built X, here's exactly
where it broke and what I learned" beats any polished screenshot). Add an entry whenever
something breaks in a way that taught us something. Keep it honest; a thin, true list
beats a padded one.

**Entry shape:**

```
## YYYY-MM-DD — short title
**Broke:** what went wrong, observably.
**Why:** the actual root cause (not the first guess).
**Fix:** what changed.
**Cost:** time / rework / what it taught. "Publishable:" an optional one-line angle.
```

> Entries below the line are **backfilled** from git history + daily logs — dates are
> best-effort from commits/notes, not all precise. Everything from here forward is logged live.

---

## 2026-12 — "Flutter is gone" was a false blocker (twice)
**Broke:** Pulsar (and the other Flutter apps) were marked unbuildable — "no Flutter/dart on the Mac."
**Why:** a bare-`PATH` miss. `flutter`/`dart` aren't on the default PATH, but the SDK is vendored at `tools/flutter/bin` (3.44.5). We read "command not found" as "toolchain gone" and logged a blocker that stopped builds.
**Fix:** use the vendored path. Build 9 compiled and deployed with it; corrected the stale blocker and left a Workspace note.
**Cost:** builds parked on a toolchain we actually had. **Publishable:** "command not found" means "not on PATH," not "not installed" — check vendored tool dirs before you declare a blocker.

## 2026-12 — Build 9 rides media inline — a scale failure in waiting
**Broke:** nothing yet. Flagging before it bites.
**Why:** photos + voice notes are stored inline as compressed base64 *inside each Letter*, so they sync for free on the existing full-state LWW engine with no new backend. But full-state sync pulls ALL letters on every GET — once a user has many letters with media, each sync drags every attachment.
**Fix (now):** soft per-letter budget (~1.5MB) + count caps (6 photos / 3 voice) guard inline size. **Fix (later, logged in CONCEPT):** move media to object storage (e.g. Supabase/Firebase Storage) and sync references, not bytes, when inline base64 gets heavy.
**Cost:** zero today, by design — but it's a known cliff. **Publishable:** "it syncs for free" usually means "it syncs everything, every time" — know where that curve bends before you ship it.

## Design failure we are actively guarding against — the seal must be absolute
**Broke:** nothing — this is the one that would kill the product if it ever broke.
**Why:** Pulsar's entire promise is the hard no-peek seal: a sealed letter cannot be read before its arrival date. The temptation (and the easy bug) is to leak content — a preview, a thumbnail, an attachment count that reveals too much — on the sealed shelf.
**Fix / rule:** sealed content (body AND attachments) surfaces ONLY on the opened letter page, never on a sealed shelf. The shelf shows envelope metadata and a keepsake COUNT only. Any feature that touches sealed letters must prove it can't leak before the date.
**Cost:** constrains every feature that touches a sealed letter — on purpose. **Publishable:** when the product IS a promise, the seal isn't a feature, it's the invariant; guard it like auth.

## Known walls / watch-for (not bugs — stop re-solving)
- **Can't runtime-test camera/mic/playback headlessly.** Build 9's photo/voice capture needs a real-device feel-test; headless CI can compile it but not exercise the hardware paths.
- **Shared Pages repo collisions.** Pulsar builds push bundles into `jinxefg.github.io` concurrently with sibling apps — a Pulsar worker once pushed on top of a Marginalia build seconds later. It was fine, but verify your subpath (`pulsar/`) is the only thing you touched and your build stamp survived.
- **Pages build queue backs up** during busy deploy windows — "live serves the old build, correct bundle is in main" is propagation, not a failure.
