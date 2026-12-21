# Design System: Gracia Monitor

Aligned with **Ghost Finder** ("The Darkroom Light Table") as sister studio tools, with Double-Bezel machined containers and crisp thin-stroke vector icons.

## Color Ladder (Flat Tonal Layering)

| Token | Hex | Role |
|---|---|---|
| `ground` | `#0a0a0a` | Window canvas & header strip |
| `rail` | `#0d0d0e` | Fixed 86px left navigation rail |
| `well` | `#111114` | Recessed search input, progress troughs, outer card bezel |
| `panel` | `#141416` | Main 18px-rounded workspace card |
| `surface` | `#1a1a1d` | Inner card face, ghost buttons, controls |
| `raised` | `#212126` | Hover face, selected toggle face |
| `line` | `#26262c` | 1px hairlines & dividers |
| `lineStrong` | `#34343c` | Hover hairlines & pending indicators |
| `ink` | `#f4f4f5` | Primary text (pure `#ffffff` only on magenta faces & active rail) |
| `muted` | `#8a8a94` | Secondary & instructional text (contrast floor) |
| `dim` | `#5a5a64` | Disabled text & decorative marks only |

## Accents

| Token | Hex | Meaning |
|---|---|---|
| `magenta` | `#ff2d92` | One primary action per screen, live progress glow, checked checkbox |
| `magentaMid` | `#d4157d` | Gradient mid stop, 1px outline on selected toggles / active rail / active search |
| `magentaDeep` | `#7c0f4d` | Gradient start stop, active rail pill tint |
| `flagAmber` | `#ffb020` | Human notes & failed-chunk warnings (solid amber border) |
| `errorRed` | `#ff5f57` | `FAILED` status & error badges (dark `#0a0a0a` text) |
| `okGreen` | `#54d18a` | `SUCCESSFUL` / Done status, MINT badge, available credits |
| `runningBlue` | `#4c9aff` | `IN_PROGRESS` / Running status |

## Rules

- **The One Gradient Rule:** The horizontal Wine -> Deep Magenta -> Signal Magenta gradient is used for a single primary action per view.
- **The Data Is Mono Rule:** Human labels use the macOS system font; numbers, frame ranges, chunk ratios, credits, timestamps, IDs, and versions use **IBM Plex Mono** (SIL OFL) with tabular numerals.
- **The Only Light Is Magenta Rule:** No heavy drop shadows; depth comes from tonal layering and 1px hairlines. Glow is reserved strictly for live active progress bars.
- **States as Shapes + Words:** Status never relies on color alone (tick for Done, active ring + dot for Running, cross for Failed, hollow ring for Queued, dash for Cancelled).
- **Double-Bezel Cards:** Segment and dataset cards sit inside a recessed outer bezel (`#111114`, 12px radius, 3px pad) with a concentric inner core (`#1a1a1d` -> `#212126`, 9px radius).
- **No Emojis:** All icons are custom thin-stroke geometric vector shapes.
