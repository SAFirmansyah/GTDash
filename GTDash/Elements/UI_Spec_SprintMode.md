# GT7 Dashboard — Main Dash (Sprint Mode) UI Specification

*Companion visual/layout spec to `GT7_DASHBOARD_SPECIFICATION.md`. This document specs the exact typography, sizing, layout, dimensions, and color of the "Main Dash — Sprint" screen design, and maps each visual element back to its data source in the main spec. Reference mockup: `Main_Dash_-_Sprint_2.png`.*

**Scope note:** Heart Rate/BPM is not part of this screen — confirmed Phase 2. Endurance Mode is a separate screen still in design development (will replace `LAPS` with `Elapsed Time`, per main spec §5.3) — not covered by this document; a dedicated UI spec will follow once that design is ready.

---

## 1. Typography System

**Font family:** SF Mono, for all text on this screen (titles, contents, units, subtitles).

### 1.1 Category Definitions
| Category | Examples | Weight | Default Size |
| :--- | :--- | :--- | :--- |
| **Title** | `RPM`, `GEAR`, `POS`, `TYRE`, `FUEL`, etc. | Semibold | 12 |
| **Content** | The `16` in POS, the `5` in GEAR, tyre temp numbers, etc. | Bold | 36 |
| **Unit** | `°C`, `%` | Regular | °C: 16 / %: 12 |
| **Subtitle** | `FUEL LEFT`, `PER LAP`, `LAPS LEFT` (captions under `FUEL` content values) | Regular | 10 |

### 1.2 Size Exceptions
| Element | Category | Size |
| :--- | :--- | :--- |
| `BEST LAP`, `DELTA`, `PREV LAP` titles | Title | **14** (not 12) |
| `CLOCK` content | Content | **20** |
| Tyre temperature values | Content | **16** |
| `RPM` content | Content | **24** |
| `GEAR` content | Content | **170** |
| `SPEED` content | Content | **40** |

All other titles stay at 12 / semibold; all other contents stay at **36 / bold** — confirmed, including `FUEL`, `BEST LAP`, `DELTA`, and `PREV LAP` values (any apparent visual size difference in the reference mockup is attributed to tile width/auto-fit, not a distinct size).

---

## 2. Global Colors & Card Styling

* **App background (overall):** Plain black, `#000000`.
* **Default text color** (any text not otherwise specified below): Plain white, `#FFFFFF`.
* **Standard card/tile background gradient:**
  * Top edge (0%): `#303030`
  * Fading to (~40% down): `#101010`, remaining flat for the rest of the card
  ```css
  background: linear-gradient(to bottom, #303030 0%, #101010 40%);
  ```
  * **Exceptions** (data-driven fill colors instead of the standard gradient): `THR`, `BOOST`, `BRK` fill bars; tyre temperature cell fills; indicator tiles (see §4.4).

---

## 3. Layout Zones & Data Mapping

### 3.1 Shift LED Strip (top, full width)
**18 LEDs total**, arranged in two mirrored halves of 9: **3×2 outer (green) — 3×2 middle (yellow) — 3×2 center (red)** → sequence: `G G G · Y Y Y · R R R · R R R · Y Y Y · G G G`.

* Each LED lights up progressively as RPM climbs through its zone (native `RPM`, offset `0x3C`, per main spec §5).
* **All 18 LEDs flash Apple Accents/Blue simultaneously** at the shift point, bound to the **`RevLimiterActive`** flag (`SimulatorFlags`, offset `0x8E`) — confirmed, consistent with main spec §5.2.
* Colors (inactive/progressive-lit state): Apple Accents/Green, Apple Accents/Yellow, Apple Accents/Red per zone.

### 3.2 Left Column
| Tile | Title | Content | Data Source |
| :--- | :--- | :--- | :--- |
| Position | `POS` | `16` | Native, current race position |
| Current Lap | `LAP#` | `18` | Native, `LapCount` (offset `0x74`) |
| Race Laps | `LAPS` | `30` | Native, `LapsInRace` (offset `0x76`) — Sprint Mode field per main spec §5.3 |
| Throttle | `THR` | *(bar only, no number)* | Native, `Throttle` (offset `0x91`). Bar fills bottom→up. Fill: `#59C413`. |
| In-Game Clock | `CLOCK` | `13:55` | Native, In-Game Time of Day (offset `0x80`, main spec §5.3) |
| Boost | `BOOST` | *(bar only, no number)* | Native + Logic, Boost Pressure (offset `0x50`, main spec §5.4). Bar fills bottom→up, **positive 0–100% range only** — confirmed, negative/vacuum split not shown on this screen. Fill: `#A4A4A4`. |
| Brake | `BRK` | *(bar only, no number)* | Native, `Brake` (offset `0x92`). Bar fills bottom→up. Fill: `#C71F2D`. |

Layout: `POS`/`LAP#`/`LAPS` sit as three small tiles across the top of this column. Below them, three tall columns share the remaining height: `THR` bar / (`CLOCK` tile stacked above `BOOST` bar) / `BRK` bar.

### 3.3 Center Column
| Element | Title | Content | Data Source |
| :--- | :--- | :--- | :--- |
| Traction control indicator | *(icon only)* | — | `TCS Active` flag (`SimulatorFlags` bit 11, main spec §5.2) |
| Steering indicator | *(icon only)* | — | `ASM Active` flag (`SimulatorFlags` bit 10) |
| RPM | `RPM` | `6789` | Native, offset `0x3C` |
| Gear | `GEAR` | `5` | Native, offset `0x90` (bits 0–3) |
| Speed | `SPEED` | `242.8` | Native, offset `0x4C` (km/h) |

Icons sit stacked at the upper-left of this column, beside the `RPM` tile. `GEAR` (large digit) and `SPEED` stack below it, center-aligned.

### 3.4 Right Column
| Element | Title | Content | Data Source |
| :--- | :--- | :--- | :--- |
| Light indicator | *(icon only)* | — | **`Lights`** flag (`SimulatorFlags` bit 7) — confirmed |
| Handbrake indicator | *(icon only)* | — | `Handbrake` flag (`SimulatorFlags` bit 6) |
| Tyre temps | `TYRE` | 4× temperature values | Native, offset `0x60` (4 floats, °C). Color fill per band, see §4.3 |
| Fuel | `FUEL` | 3 values: `49` / `11` / `4.5`, each with a `Subtitle` caption beneath (`FUEL LEFT` / `PER LAP` / `LAPS LEFT`) | Native + Derived — Fuel %, Fuel %/lap, Fuel laps left |

Icons sit at the upper-right of this column, beside the `TYRE` box. `FUEL` sits below `TYRE`.

### 3.5 Bottom Row (full width, 3 equal tiles)
| Tile | Title | Content | Data Source |
| :--- | :--- | :--- | :--- |
| Best Lap | `BEST LAP` (14pt) | `1:49,577` | Native, `BestLapTime` (offset `0x78`). Color: Apple Accents/Purple |
| Delta | `DELTA` (14pt) | `+0,755` | Derived, Live Delta Engine (main spec §6). Color: **positive → Apple Accents/Yellow, negative → Apple Accents/Green** |
| Previous Lap | `PREV LAP` (14pt) | `1:50,807` | Native, `LastLapTime` (offset `0x7C`). Color: default white |

---

## 4. Component Dimensions & Detailed Colors

### 4.1 Tile Sizes
All tiles are rounded rectangles, **corner radius 7**, **vertical padding 3**, unless noted otherwise.

| Tile(s) | Size (W × H) | Notes |
| :--- | :--- | :--- |
| `POS`, `LAP#`, `LAPS` | 80 × 60 | — |
| `CLOCK` | 70 × 50 | — |
| `THR`, `BRK` | 80 × 200 | 1pt inside stroke |
| `BOOST` | 70 × 140 | 1pt inside stroke |
| `BEST LAP`, `DELTA`, `PREV LAP` | 250 × 70 | — |
| `TYRE` | 250 × 180 | — |
| `FUEL` | 250 × 80 | — |
| Indicators (TCS, ASM/Steering, Lights, Handbrake) | 34 × 34 | Circle |

### 4.2 Bar Fill Colors
| Bar | Fill Color |
| :--- | :--- |
| `THR` | `#59C413` |
| `BRK` | `#C71F2D` |
| `BOOST` | `#A4A4A4` |

### 4.3 Tyre Temperature Fill & Stroke
| Range | Fill | Inside Stroke (3pt) |
| :--- | :--- | :--- |
| 70°C – 84°C | `#00D235` | `#036831` |
| 85°C – 90°C | `#EED202` | `#CDFF00` |
| > 91°C | `#F32013` | `#8D2A19` |

### 4.4 Indicator States
* **Background tile color** (all 4 indicators, regardless of state): `#3C3C43` at 60% opacity.
* **Inactive state:** icon in plain white, 10% opacity.
* **Active state:** icon in plain white, 100% opacity.

### 4.5 Shift LED & Accent Colors
Uses Apple's system Accent colors rather than fixed hex values, so they stay consistent with system-level dark-mode/appearance behavior:
* Green zone: Apple Accents/Green
* Yellow zone: Apple Accents/Yellow
* Red zone: Apple Accents/Red
* Rev-limit flash: Apple Accents/Blue
* `BEST LAP` content: Apple Accents/Purple
* `DELTA` content: Apple Accents/Yellow (positive) or Apple Accents/Green (negative)
