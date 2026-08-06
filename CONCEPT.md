# Pulsar — Concept Doc

*Named **Pulsar** by Allysa 2026-07-10 (was working-title "Postmark" — retired for
ActiveCampaign's live trademark; a pulsar emits a steady signal across huge stretches
of time, which is the product). Started 2026-07-10 from Allysa's pick in
#ideas-and-brainstorming ("I like five the most" → "Lets make a channel and get
started"). This is the living home for the idea — update as decisions land.
Repo: `jinxefg/pulsar-project` (created by Allysa 2026-07-10). Channel: #pulsar-project.*

## The pitch

A letters-to-future-you / memory-capture app. Write a letter, seal it, pick a
date; it arrives back to you when the date comes. Quiet, sentimental, keepsake
energy — the anti-notes-app. The seal is the point: **you cannot reopen a sealed
letter early.** You can see how many are sealed and when they'll arrive, but not
peek. That restraint is what separates it from a journal.

## Warm Letters — folded in by Allysa, 2026-07-10

From the self-development brainstorm ("add 4 to our postmarked project"):
letters to future-you **for the days you'll need them**, not just for dates.
"Read me when you feel worthless" — your own voice, sealed and waiting.

- **Two delivery modes, one seal.** Date-sealed letters arrive on a day;
  warm letters are *condition*-sealed — "open when you feel worthless / can't
  sleep / want to quit" — and you open one when the condition is true.
- **The no-peek rule bends, deliberately.** A warm letter is openable any
  time by design — the guard is ceremony, not a lock. A gentle confirm
  ("is today one of those days?") keeps it from being casually browsed while
  keeping it reachable at 2am when it's needed. Once opened, it's opened —
  maybe it moves to the archive, maybe you can re-seal a copy. (Open design
  question.)
- **Sibling, not stranger:** same composer, same seal ceremony, same archive.
  It's one new field (condition vs date) and one new shelf ("open when...").
- This pairs with the self-worth app (see `../selfworth/CONCEPT.md`) — that
  app collects the evidence; warm letters are past-you showing up in person.

## Design convictions so far (from the 2026-07-10 brainstorm, pre-decision)

- **Delivery must feel like an arrival, not a notification.** A push saying
  "your letter is ready" is forgettable; opening the app on the date and finding
  the sealed thing waiting is the magic. Worth getting right early.
- **Start you-only.** "Letters to someone else, delivered on a date" (a kid's
  18th, an anniversary) is a whole second product hiding inside this one — bigger,
  but needs delivery to non-users (email/contacts). Keep the door open, don't
  build it first.
- **Same bones as Marginalia:** timestamped events, a growing archive, derived
  stats ("you've sealed 14 letters, 3 delivered"). The event-log data model
  carries over, and likely the Flutter + Supabase + web/PWA stack with it.

## v0 concept calls — ALL ANSWERED (Allysa, 2026-07-10)

1. **The itch → the writing.** v0 leads with the writing-to-yourself ritual: the
   composing + sealing ceremony is the front door; arrival is the payoff, not the
   centerpiece. ("for 1 lets do the writing")
2. **Text-only v0.** Photos + voice are a fast follow, not v0. ("text only for v0")
3. **Stack: Marginalia playbook confirmed.** Flutter, web/PWA pinned to the
   iPhone homescreen, storage seam now, Supabase accounts + sync as the natural
   next build. ("Yes to 3")
4. **Name: Pulsar** (settled earlier the same day). Naming-flag caveat below is
   historical for the Postmark title; Pulsar still needs a trademark pass before
   any domain/store spend (Apache Pulsar, Bajaj Pulsar, Pulsar watches exist —
   none in personal letters).

## Naming flag — read before spending anything on "Postmark"

**Postmark is ActiveCampaign's transactional-email service** (postmarkapp.com,
acquired 2022, still branded Postmark). That's a well-known, live software
trademark in *message delivery* — and this app literally delivers messages on
a schedule. Closer in category than Dog Eared was to its conflicts. Working
title only; do a real naming pass (à la `../marginalia/NAME_RESEARCH.md`)
before any store listing, domain purchase, or public page.

## Landscape (checked 2026-07-10)

- **FutureMe** (futureme.org) — the incumbent since 2002; email-delivery letters.
  Went paid (~$9–36/yr) with a restricted free tier → users are actively looking
  for alternatives. Web/email, utilitarian, no ceremony.
- **Sealed** (openwhenitstime.com) — closest in spirit: capsule "ceremony,"
  photos/voice/video, auto-captures context at sealing (mood, weather, song,
  headlines). Pay-per-capsule credits.
- **FuturePost** — free, text-only, minimal; the "FutureMe but free" play.
- **EchoeBack** — video-first capsules. **PersonalCapsule** — privacy-first,
  on-device, no account.
- **The gap:** nobody owns *cozy native keepsake with a hard no-peek seal and a
  crafted arrival moment*. Most are web forms that send email. Marginalia-grade
  design + the seal mechanic is a real differentiator; Sealed's context-capture
  idea (what song, what weather, the day's headlines) is worth stealing-with-pride
  if she likes it.

## Decisions log

- 2026-07-10 — Allysa: picked Postmark ("five") from the five brainstormed ideas;
  "lets make a channel and get started" → project committed, channel
  #postmark-project created, this doc started.
- 2026-07-10 — Allysa: **Warm Letters folded in** ("add 4 to our postmarked
  project") — condition-sealed open-when letters alongside date-sealed ones.
  See the Warm Letters section above.
- 2026-07-10 — Allysa: **named it Pulsar** (picked from the star-themed shortlist).
- 2026-07-10 — Allysa: **all three v0 calls landed** — writing ritual leads,
  text-only, Marginalia stack. She renamed the channel #pulsar-project and
  created `jinxefg/pulsar-project` herself. v0 build greenlit.
- 2026-08-06 — Allysa: **"Go ahead and do photos and voice."** The text-only
  fast-follow, built: letters carry photos + voice notes, sealed with the
  words and revealed only on open (build 9). Delivered the no-peek-covers-
  keepsakes way, inline-base64 storage (no new backend, syncs for free).

## Status

**Build 9 live: photos + voice on letters** (2026-08-06). A letter can now
carry keepsakes — photos (camera/library, compressed) and voice notes (opus,
2-min cap) — captured during the writing ritual and **sealed with the body**:
the no-peek rule covers pictures and voice exactly as it covers the words.
They reveal on the opened letter page (photos, then playable voice notes); a
sealed envelope shows only a keepsake *count*, never content. Keepsakes ride
inline (compressed base64) inside each letter, so they persist locally and
sync on the same LWW clock — no new backend — under a soft per-letter size
budget + count caps. **Scale follow:** move media to Supabase Storage (à la
Marginalia's Scrapbook) when letter volume makes inline base64 heavy; the
full-state sync GET pulls all letters each round.

Earlier: v0 (write → seal → arrive + Warm Letters shelf, 2026-07-10), PWA
deploy at jinxefg.github.io/pulsar/, Supabase accounts + cross-device sync
(build 8, 2026-07-11). Open design question, still open: what happens to an
opened warm letter — archive forever vs "re-seal a copy."
