# Art Direction Brief — 추천사회 (Godot 4.7 Pixel Top-Down)

## 1. Technical Frame (Locked)
- **Engine**: Godot 4.7 (`GL Compatibility`), GDScript
- **Viewport**: `1280×720` (`canvas_items`, `expand`)
- **World Camera**: `Camera2D` with strict **integer scale `2×`** (`640×360` logical pixel world)
- **Texture Filtering**: `Nearest` (`default_texture_filter = 0`), mipmaps OFF
- **Camera Perspective**: Unified **3/4 Oblique Top-Down** across 100% of world assets (35–45% top plane + 55–65% south-facing front plane + 2px warm contact shadow). No mixed flat-top vs pure-front furniture.
- **Grid Scale**:
  - Base tile: `16×16 px`
  - Furniture placement cell (6×3 floor grid): `48×32 px` (`3×2` base tiles)
  - Characters (Player & NPCs): `24×24 px`, bottom-center pivot `(12, 22)`, 4 directions (`down`, `up`, `left`, `right`) × 4 walk frames

## 2. Shared Palette Discipline (Warm Analog Shop vs. Cool AI Cyan)
- **Outline Ink**: `#2a1d17` (never pure `#000000`)
- **Warm Oak Wood**: `#f0d8b6` / `#d4aa78` / `#9e6f41` / `#633f22`
- **Terracotta Accent**: `#f29a72` / `#d96b43` / `#a34222`
- **Foliage Olive**: `#8ab35c` / `#558038` / `#345224`
- **AI Hologram Cyan**: `#d9f7ff` / `#38cdf0` / `#0284c7` / `#0f2942`

## 3. Asset Provenance & Temp Sprite Policy
- Current character sprites (`player_24`, `npc_*_24`) are **clean 4-direction temporary test sprites** built for walk-cycle, collision, and Y-sorting verification, ready for 1:1 drop-in replacement with final custom pixel art sheets sharing the exact `24×24` frame box and bottom-center pivot.
