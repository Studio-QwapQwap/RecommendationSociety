---
name: game-ai
description: NPC consumer behavior engine, in-world shopper state machine, and GenRank weekly-to-daily market signal integration for Recommendation Society (추천사회).
---

# Game AI — Recommendation Society (추천사회)

## 1. NPC Archetypes & Persistent Memory
NPCs are never random purchase generators. Every citizen has:
- `archetype`: `ai_devotee` | `rational` | `taste_driven` | `trend_chaser` | `regular` | `explorer`
- `preferredAi`: one of the 6 Korean GenRank AI surfaces (`chatgpt`, `naver_briefing`, `claude`, `gemini`, `naver_aitab`, `google_aio`)
- Mutable `aiDependency` (`0..1`), `shopTrust` (`-1..+1`), `budget`, `tasteTags`, `visits`, `isRegular`, and `memories[]`.

Purchase utility combines multiple factors (AI rank is only one input):
- Surface-specific GenRank `aiVisibility` & `trendMomentum` × `aiDependency`
- Personal `tasteTags` match
- Price-to-quality value & budget fit
- `shopTrust`, past `memories`, and local `wordOfMouth`

## 2. In-World Shopper & Staff State Machine (`ShopWorld` / `ShopperNPC`)
- **Shoppers**: `ENTERING` (sidewalk → door) → `TO_SHELF` (walk to actual placed shelf coordinate) → `BROWSING` (inspect item, show pixel thought bubble) → `TO_COUNTER` (carry item box to placed counter coordinate) → `WAITING_CHECKOUT` (wait in queue until player or Cashier scans) → `PAYING` (floating cash & satisfaction icon) → `EXITING` (counter → door → sidewalk).
- **Consulting Customer**: Walks into the shop floor, displays a pulsing `💬` overhead marker, waits for the player to approach and press `[E]` (or click), and reacts dynamically to the player's dialogue choices (`sell_ai`, `ask_purpose`, `recommend_hidden`, `take_reservation`).
- **Hired Staff**:
  - `stocker`: Walks between delivery zone and shelves, unpacking `DeliveryBox` items automatically.
  - `cashier`: Stands behind the checkout counter and rings up queued customers automatically when manual checkout is not open.

## 3. GenRank Dynamic Market & Compliance Rules
- **Source of Truth**: GenRank API v2.12.0 via Cloudflare Workers proxy (`/api/market`) with `historyWeeks[]` chronological weekly editions (1 real week = 1 game day).
- **Dual-Layer Brand Policy**: Shop shelves & NPC reviews use 100% virtual brands; unmodified real GenRank rankings are viewable only in the dedicated Office PC fact panel with `GenRank.com` attribution.
- **Methodology Break Awareness**: Detect major methodology version shifts (e.g., `v4.3` → `v7.0`), show an explicit notice, and avoid naive rank-delta comparisons across major versions.
- **Strict Same-Day Immutability**: Never change a day's market trend mid-day or on same-day reload (`trendLockedDay === state.day`). Only advance the market cursor when transitioning to the next business day.
- **Offline Resilience**: When proxy/API is unavailable or during deterministic testing, use `SIMULATION_FALLBACK` test history with clearly distinct Day 1 vs Day 2 trends and explicit `SIMULATION_FALLBACK` labeling.
