# UI specification

First version, Phase 1. The web values live in `packages/design-system/src/styles.css`, the mobile values in `packages/mobile-core/lib/src/theme.dart`.

## Colour

| Name | Value | Use |
|---|---|---|
| Navy | `#12233F` | Text, headers |
| Blue | `#2563EB` | Main actions, focus |
| Green | `#16A36A` | Success marks |
| Orange | `#F59E0B` | Highlights, waiting |

Green and orange from the brief are too light for text on white. Text uses `#0B6B45` and `#92500A` instead. White text on blue is fine.

## Type

Inter for Latin, Noto Sans Tamil and Noto Sans Sinhala for the other scripts. The fonts are part of the apps and are not loaded from Google. Tamil and Sinhala text gets more line height on the web.

## Behaviour

- Designed for a 360 pixel wide phone first. No page scrolls sideways.
- Touch targets are at least 44 pixels high.
- Every screen that loads data has loading, empty and error states. Errors say what to do next.
- State is always written in words. Colour only repeats it.
- A menu entry appears together with its page, never before.
- The company and admin websites have their menu at the side, and at the top on small screens.
- The language menu names each language in its own script. The choice is remembered.
