# Story review gate

GDD §6: historian review is a release gate. No story content ships before review. M5 is code-complete, but it is NOT accepted until this gate, an Arabic-language review and a real-phone check pass.

## State today

- Every chapter in `packages/rules/src/data/story.ts` has `reviewed: false`.
- Algeria's text (`story.algeria.*` in `ar`, `fr`, `en`) is a historically grounded draft set in the Aurès, autumn 1954 to winter 1954–55. It names events and institutions but no real people, and its claims and sources for the historian are listed in `docs/story-review-algeria.md`. Titles start with a draft marker and every scene starts with "Draft, needs historian review". The story panel always shows a draft notice.
- `packages/locales/test/locales.test.ts` fails if chapter text lacks the draft marker while the chapter is `reviewed: false`, or if story text exists that no chapter uses.
- Heroes are role-only ("inspired by", GDD §4.4, §6): no real names or portraits.
- Chapter 1 asks for command post level 2 (60 s), because a producer cannot be raised before the command post.

## Vietnam (M6)

Three placeholder chapters, `story.vietnam.ch1` to `ch3`, all `reviewed: false` and all awaiting historian review, an Arabic read and a French read: Preparations, A Trusted Helper, The First Outing. Same neutral scene-setting as Algeria's: no dates, battles, places or real names. The setting words (under the trees, the paths) are generic. The siege event belongs to M7, not here. Vietnam's building, troop and rice names (`background.vietnam.*`, including the picker description `background.vietnam.desc` and the porter text `background.vietnam.troop.porters.desc`, now kept generic: no place names, no transport details) and its six role-only heroes (`hero.trail_scout` and the rest) also need the historian's eye. Open question: who reviews the Vietnam content.

## Checklist for a chapter (against GDD §6)

- No playable colonial side; colonial forces appear only as an army or institution, never a people.
- Atrocities never appear as rewards or mechanics.
- Real events are context, not gameplay; real figures only if separately approved.
- Facts, dates and place names checked by the historian; Arabic text read by a native speaker.

## Flipping a chapter after review

1. Replace the placeholder text in all three locales with the reviewed text.
2. Remove the draft markers from that chapter's keys and set `reviewed: true` in `data/story.ts`.
3. Update the draft-marker test so reviewed chapters are exempt (it already skips `reviewed` chapters).
4. Keep the panel's draft notice until every chapter is reviewed.

Open question (GDD §12): who reviews the Algeria content.

## Event text (M7)

`seasonal_campaign` (Algeria) and `vietnam_seasonal_placeholder` (Vietnam) are placeholders with draft markers in `event.<id>.name/desc` in all three locales and `needsReview: true` in `data/events.ts`. The historian must supply the real names and framing before release (GDD §6): scoring is only ever for beating colonial armies and convoys, never for harming civilians. Cosmetic names (`cosmetic.*`) are neutral; check them too. The other events (supply route, convoy hunt) are generic game text. A test fails if a `needsReview` event loses its draft marker.
