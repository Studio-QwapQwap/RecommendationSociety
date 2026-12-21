---
name: game-ui-ux
description: Anti-dashboard, diegetic 2D tycoon UI/UX rules for Recommendation Society (추천사회) inspired by Discounty and Supermarket Simulator.
---

# Game UI/UX — Recommendation Society (추천사회)

## Core Design Philosophy
**Recommendation Society is a video game, NOT an e-commerce admin panel or inventory web app.**
Never replace in-world gameplay with web sidebars, SaaS tables, or generic web form cards.

## Mandatory Layout Rules
1. **Full-Viewport Living Pixel-Art Shop World (Godot 4.7)**
   - The `Node2D` pixel-art shop world (`default_texture_filter=0` Nearest, `Camera2D` zoomed for crisp Discounty-style pixel art) occupies the full `1280×720` viewport, with Korean UI rendered sharply on a native-res `CanvasLayer`.
   - No permanent right-hand website sidebar or multi-column admin dashboard.
2. **Floating Game HUD (Minimal & Diegetic)**
   - **Top-Left**: Day / Clock (`09:00–21:00`) / Weather / Active GenRank Edition Week pill + Cash (`₩`) + Reputation/Regulars.
   - **Top-Right**: Dual Thematic Meters (`📡 AI 가시성` vs `♥ 단골 애정`), Build Mode `[B]`, City Map `[M]`, Speed `1x/2x/3x`, `🎵 BGM` & `🔊 SFX` toggles.
   - **Bottom-Center**: Contextual `[E]` interaction prompt chip driven by the player's physical proximity (e.g., `[E] 사무실 PC 열기`, `[E] 배송 박스 들기`, `[E] 선반에 진열하기`, `[E] 계산대 열기`, `[E] 손님 상담하기`, `[E] 가게 문 열기`).
   - **Bottom-Left**: Compact live shop log during open hours + control hint strip (`WASD 이동 · E 상호작용 · B 인테리어`).
3. **Diegetic In-Game Interfaces (Only When Interacting)**
   - **Office Computer (`OfficeComputerModal`)**: Styled as a cozy retro-modern desktop OS inside a monitor bezel (`발주·배송`, `가격·신메뉴`, `GenRank 시장 이력`, `직원 채용`, `인테리어·가구`, `확장·장부`).
   - **Checkout POS Register (`CheckoutRegisterModal`)**: Supermarket Simulator tactile mini-game — conveyor item card with barcode scan (`Click`/`Space` → `*BEEP!*`), Card approval button OR Cash keypad with Korean bills/coins (`₩10,000`, `₩5,000`, `₩1,000`, `₩500`, `₩100`) and change calculation.
   - **Portrait Dialogue Box (`DialogueBox`)**: Discounty-style bottom RPG dialogue frame with character portrait, AI badge, typewriter/crisp speech text, and numbered (`1–4`) player choices for Customer Consultations and Social Dilemma Events.
   - **Closing Receipt (`GameModals`)**: Paper thermal receipt feel with clear revenue/cost breakdown and one-click next-day transition.
4. **Visual Craft & Readability**
   - Warm sunlit analog shop aesthetic contrasted against cool cyan GenRank hologram accents.
   - Never use `Graphics.arc()` without an explicit subpath reset in PixiJS v8 (use `ellipse()` / `roundRect()` to prevent stray diagonal artifacts).
   - Always keep `GenRank.com` attribution and `LIVE` / `CACHED` / `SIMULATION_FALLBACK` status clearly visible without overwhelming the game scene.
