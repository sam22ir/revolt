# UI art (night and lamp)

Painted UI pieces cut from Google Flow (Nano Banana 2.1) sheets, generated 28 Oct 2026 with `docs/design/concepts/c-night-ui.jpg` attached as the style reference. Spec: `docs/design/design-system.md`.

Sources are in `source/` (`ui-kit-1.jpg`, `icons-1.jpg`). The cutouts are transparent PNGs, cut from a white background (a faint light fringe can remain on some bottom edges).

## Frames (use as `StyleBoxTexture`, nine-slice)

Margins are in source pixels, measured by eye to keep the bolts and corners out of the stretch zone. Adjust after a look on the device.

| File | Size | Margins L/T/R/B | Use |
|---|---|---|---|
| `frame_hud.png` | 727×117 | 40 / 30 / 40 / 30 | Top resource bar. The four inset slots are painted in, so stretch it horizontally only (or draw it as a plain scaled image at screen width). |
| `frame_card.png` | 648×405 | 64 / 52 / 64 / 48 | Building card. The two hinge clips sit in the top edge and stretch with it, so keep cards near this aspect, or overlay the hinges separately later. |
| `frame_bar.png` | 733×172 | 60 / 48 / 60 / 48 | Bottom nav bar body; generic wide strip. |
| `frame_page.png` | 265×398 | 60 / 56 / 60 / 56 | Full pages and tall sheets. |
| `button_square.png` | 162×165 | 28 / 28 / 28 / 28 | Nav button, normal. |
| `button_square_active.png` | 162×165 | 28 / 28 / 28 / 28 | Nav button, active (amber glow). |
| `button_primary.png` | 343×92 | 24 / 20 / 24 / 20 | Primary amber button; label in `ink`. |
| `frame_nav_slots.png` | 768×162 | — | Nav bar with five painted slots, cut off at the bottom in the source. Reference only; prefer `frame_bar` + `button_square`. |

Draw the frame centre so text sits on the painted panel. The centres are near the `panel` token (`#2A2E25`).

## Icons (256×256, transparent, centred)

| File | Meaning |
|---|---|
| `icon_food.png` | Grain sack (`food`) |
| `icon_materiel.png` | Supply crate (`materiel`) |
| `icon_funds.png` | Coin stack (`funds`) |
| `icon_support.png` | Open hand (`support`) |
| `icon_nav_camp.png` | Tent: Camp |
| `icon_nav_map.png` | Folded map: Map |
| `icon_nav_alliance.png` | Three people: Alliance |
| `icon_nav_supplies.png` | Stacked boxes: Supplies (purpose still open) |
| `icon_nav_settings.png` | Gear: Settings |

Licensing and AI-content disclosure: see `docs/art.md` and GDD §7 (check Flow's commercial-use terms before release).
