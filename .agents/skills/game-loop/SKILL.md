---
name: game-loop
description: Core playable tycoon game loop for Recommendation Society (추천사회) — Interior placement, wholesale order & physical delivery box stocking, live customer consultation & manual checkout, day-close settlement, and deterministic GenRank weekly-to-daily trend locking.
---

# Game Loop — Recommendation Society (추천사회)

## Core Invariant
This project is a **playable 2D top-down shop tycoon video game** built with **Godot 4.7 + GDScript** (`godot/`, sharing `workers/genrank-proxy/` for live GenRank API v2 data).
Every feature must connect to the physical daily shop loop:

1. **Morning Setup (개장 준비)**
   - **Interior & Shelf Placement (`[B]` Build Mode)**: Player places, moves, or removes shelves, decor, and counter directly on the 6×3 shop floor grid. Moving a shelf immediately updates both visual rendering and shopper pathfinding targets.
   - **Wholesale Order (`[E]` at Office PC)**: Ordering stock deducts wholesale cost and spawns a physical cardboard `DeliveryBox` in the outdoor/entrance delivery drop zone.
   - **Physical Receiving & Stocking**: Player walks to the delivery zone, picks up a box (`[E]`), walks to a shelf, and stocks it (`[E]`). Stocking increases item `stock`, reveals `trueQuality`, and visually fills the shelf.

2. **Open Business Hours (09:00–21:00)**
   - Player opens the shop via the front door sign (`[E]`) or Open Day action.
   - Citizens walk past, enter, browse placed shelves, and carry chosen items to the checkout counter.
   - **Customer Consultation**: At least one in-shop customer requests advice (e.g., asking for an AI-recommended item). Approaching and pressing `[E]` (or clicking their `💬` prompt) pauses the clock and opens the 4-choice RPG Dialogue Box (`사용 목적 묻기`, `AI 추천 상품 판매`, `숨은 대안 추천`, `입고 예약`).
   - **Manual Checkout**: Approaching the checkout counter (`[E]`) or clicking the waiting customer badge pauses the clock and opens the interactive POS Register (barcode scan `*BEEP!*` + Card or Cash & Change). Completing checkout immediately:
     - Decrements displayed item `stock` by 1.
     - Increments live cash balance by `playerPrice` (+ manual service bonus).

3. **Day Close & Next-Day Carryover**
   - Closing the day reconciles revenue, rent, staff wages, royalties, and spoilage into a paper receipt.
   - Advancing to Day N+1 **must preserve** the previous day's remaining stock, unstocked delivery boxes, placed furniture layout, cash balance, and NPC memories.

4. **GenRank Dynamic Market & Same-Day Trend Lock**
   - In `historical_replay` mode, 1 real/test GenRank week maps chronologically to 1 game day (`historicalWeekCursor`).
   - **Same-Day Trend Lock (`trendLockedDay`)**: Once a day begins, `activeEditionWeek` and item `aiVisibility` / `trendMomentum` are locked for `state.day`.
   - Mid-day ticks, live API background syncs, or reloading/reopening the game on the same day **must never mutate** the current day's trend. Trends advance strictly on the Day N → Day N+1 transition.

## Verification Checklist (Never Treat Build Alone as Done)
- Move a shelf on the shop floor and confirm position persists.
- Order → pick up delivery box → stock onto shelf.
- Consult 1 customer and complete 1 manual barcode checkout; confirm stock decreases and cash increases.
- Reload on Day 1 and confirm Day 1 trend did not change.
- Close Day 1 → enter Day 2; confirm stock/orders carried over and Day 2 trend differs from Day 1.
