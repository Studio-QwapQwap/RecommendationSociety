import { useEffect, useRef } from 'react';
import { Application, Container, Graphics, Text, TextStyle } from 'pixi.js';
import type { DayTimelineEvent, GameState, SectorPack } from '../sim/types.ts';
import type { LiveDayPlayback } from '../store/gameStore.ts';

interface ShopCanvasProps {
  state: GameState;
  pack: SectorPack;
  isDayAnimating: boolean;
  livePlayback: LiveDayPlayback | null;
  simSpeed: 1 | 2 | 3;
  onClickCurationHint: () => void;
}

interface AmbientWalker {
  container: Container;
  x: number;
  y: number;
  vx: number;
  bobPhase: number;
  isAiType: boolean;
  isRegular: boolean;
}

interface ActiveShopper {
  eventId: string;
  container: Container;
  bubble: Container;
  carriedBox: Graphics;
  phase: 'entering' | 'to_shelf' | 'browsing' | 'to_counter' | 'paying' | 'exiting' | 'pass_by';
  x: number;
  y: number;
  targetX: number;
  targetY: number;
  shelfX: number;
  shelfY: number;
  counterX: number;
  counterY: number;
  doorX: number;
  sidewalkY: number;
  timer: number;
  bobPhase: number;
  event: DayTimelineEvent;
}

interface FloatingFx {
  node: Container | Graphics;
  vx: number;
  vy: number;
  life: number;
  maxLife: number;
}

const ARCHETYPE_COLORS: Record<string, number> = {
  ai_devotee: 0x00b8d9,
  trend_chaser: 0x6366f1,
  rational: 0x475569,
  taste_driven: 0xd96b43,
  regular: 0xeab308,
  explorer: 0x5f7a61,
};

const BOX_PALETTE = [0xd96b43, 0x0284c7, 0xd97706, 0x5f7a61, 0x7c3aed, 0xbe123c];

/**
 * PixiJS v8 2.5D Diorama Miniature Shop & Neighborhood Street Canvas.
 * Looks and feels like a genuine illustrated shop interior:
 * - Architectural back wall (menu board, wall clock, warm pendant lamps) + glass storefront + striped awning
 * - Physical wooden/metal shelves stocked with miniature merchandise that visually depletes 1-by-1 per real sale!
 * - Kitchen (fridge, sizzling fryer/oven, display counter, dining tables), Retail (gondola aisles, window pedestal, register), Space (study booths / gym machines)
 * - Real timeline-driven shoppers walking Door -> Shelf -> Pick Up Item -> Checkout Counter -> +₩ Pop -> Exit!
 */
export function ShopCanvas({
  state,
  pack,
  isDayAnimating,
  livePlayback,
  simSpeed,
  onClickCurationHint,
}: ShopCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const propsRef = useRef({ state, pack, isDayAnimating, livePlayback, simSpeed, onClickCurationHint });
  propsRef.current = { state, pack, isDayAnimating, livePlayback, simSpeed, onClickCurationHint };

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    let destroyed = false;
    let initialized = false;
    const app = new Application();
    const ambientWalkers: AmbientWalker[] = [];
    const activeShoppers: ActiveShopper[] = [];
    const spawnedEventIds = new Set<string>();
    const fxList: FloatingFx[] = [];
    const shelfCoords: Array<{ x: number; y: number }> = [];
    let registerPos = { x: 420, y: 360 };
    let doorPos = { x: 300, y: 200 };
    let sidewalkLineY = 175;

    const init = async () => {
      try {
        await app.init({
          background: '#efe8da',
          resizeTo: host,
          antialias: true,
          resolution: Math.min(window.devicePixelRatio || 1, 2),
          autoDensity: true,
        });
      } catch (err) {
        console.error('[ShopCanvas] Pixi init failed:', err);
        return;
      }

      if (destroyed) {
        try {
          app.destroy(true, { children: true });
        } catch {
          // Ignore React StrictMode teardown race
        }
        return;
      }
      initialized = true;

      host.innerHTML = '';
      host.appendChild(app.canvas);

      const sceneLayer = new Container();
      const stockLayer = new Container();
      const walkerLayer = new Container();
      const fxLayer = new Container();
      const moodLayer = new Graphics();

      app.stage.addChild(sceneLayer, stockLayer, walkerLayer, fxLayer, moodLayer);

      const spawnFloatingCash = (x: number, y: number, amount: number, isRegular: boolean, isAi: boolean) => {
        const c = new Container();
        const txt = new Text({
          text: isRegular
            ? `♥ +₩${amount.toLocaleString()}`
            : isAi
              ? `📡 +₩${amount.toLocaleString()}`
              : `+₩${amount.toLocaleString()}`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 13,
            fontWeight: '800',
            fill: isRegular ? '#b45309' : isAi ? '#0284c7' : '#15803d',
            stroke: { color: '#ffffff', width: 3.5 },
          }),
        });
        txt.anchor.set(0.5, 0.5);
        c.addChild(txt);
        c.position.set(x, y);
        fxLayer.addChild(c);
        fxList.push({ node: c, vx: 0, vy: -0.75, life: 56, maxLife: 56 });
      };

      const drawPottedPlant = (g: Graphics, x: number, y: number) => {
        g.ellipse(x, y + 11, 10, 4).fill({ color: 0x000000, alpha: 0.14 });
        g.roundRect(x - 8, y, 16, 12, 3).fill(0xb45309).stroke({ color: 0x78350f, width: 1 });
        g.circle(x - 6, y - 5, 6.5).fill(0x4d7c0f);
        g.circle(x + 6, y - 5, 6.5).fill(0x65a30d);
        g.circle(x, y - 11, 7.5).fill(0x3f6212);
      };

      const drawPersonSprite = (archetype: string, isRegular: boolean): Container => {
        const c = new Container();
        const body = new Graphics();
        const color = ARCHETYPE_COLORS[archetype] ?? 0x64748b;
        body.ellipse(0, 12, 9, 4).fill({ color: 0x000000, alpha: 0.18 });
        // Legs
        body.rect(-4, 4, 3, 7).fill(0x292524);
        body.rect(1, 4, 3, 7).fill(0x292524);
        // Torso jacket
        body.roundRect(-7, -6, 14, 13, 5).fill(color).stroke({ color: 0x1c1917, width: 1 });
        // Head + hair cap
        body.circle(0, -13, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
        body.arc(0, -14, 7, Math.PI, 0).fill(0x292524);
        // Archetype tell: glowing cyan phone vs gold regular star
        if (isRegular) {
          body.circle(0, -25, 3.8).fill(0xf59e0b).stroke({ color: 0xffffff, width: 1 });
        } else if (archetype === 'ai_devotee' || archetype === 'trend_chaser') {
          body.rect(6, -8, 4.5, 6.5).fill(0x00e5ff).stroke({ color: 0x0369a1, width: 0.8 });
        }
        c.addChild(body);
        return c;
      };

      const makeBubble = (label: string, bg: number, fg: string): Container => {
        const bubble = new Container();
        const txt = new Text({
          text: label,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 10,
            fontWeight: '700',
            fill: fg,
          }),
        });
        txt.anchor.set(0.5, 0.5);
        const bw = Math.max(52, txt.width + 14);
        const bgG = new Graphics();
        bgG.roundRect(-bw / 2, -10, bw, 20, 8).fill(bg).stroke({ color: 0x1c1917, width: 1 });
        bubble.addChild(bgG, txt);
        bubble.position.set(0, -34);
        return bubble;
      };

      /**
       * Draws physical miniature merchandise sitting on a wooden/metal shelf
       * directly reflecting liveStock (boxes disappear 1-by-1 as customers buy!).
       */
      const drawPhysicalDioramaShelves = () => {
        stockLayer.removeChildren();
        shelfCoords.length = 0;
        const w = app.screen.width;
        const h = app.screen.height;
        const { state: cur, pack: curPack, livePlayback: pb } = propsRef.current;

        const isCompact = w < 640;
        const skyH = isCompact ? 104 : Math.max(84, h * 0.19);
        const roadH = Math.max(66, h * 0.16);
        const shopY = skyH + roadH;
        const backWallH = isCompact ? 34 : 44;
        const floorTop = shopY + 18 + backWallH;
        const floorH = h - floorTop - 16;

        const g = new Graphics();
        stockLayer.addChild(g);

        const displayed = cur.items.filter((i) => i.shelfSlot !== 'none').slice(0, 6);
        const padX = Math.max(24, w * 0.055);
        const innerW = w - padX * 2;
        const isWarmStyle = cur.algoAlignment < 12;

        // Reserve right-bottom corner for Checkout Counter & Register!
        const counterW = isCompact ? 112 : 148;
        const counterH = isCompact ? 46 : 56;
        const counterX = w - padX - counterW;
        const counterY = h - counterH - 20;
        registerPos = { x: counterX + counterW * 0.35, y: counterY - 12 };

        // === DRAW 2.5D CHECKOUT COUNTER + CASH REGISTER + OWNER ===
        g.roundRect(counterX + 4, counterY + 6, counterW, counterH, 8).fill({ color: 0x1c1917, alpha: 0.14 });
        // Counter base
        g.roundRect(counterX, counterY, counterW, counterH, 8)
          .fill(isWarmStyle ? 0x7c5832 : 0x334155)
          .stroke({ color: 0x1c1917, width: 1.5 });
        // Counter wooden top slab (2.5D thickness)
        g.roundRect(counterX - 3, counterY - 5, counterW + 6, 16, 5)
          .fill(isWarmStyle ? 0xc29563 : 0x94a3b8)
          .stroke({ color: 0x1c1917, width: 1.2 });
        // Cash register POS terminal on counter
        g.roundRect(counterX + 14, counterY - 14, 28, 18, 3).fill(0x1e293b).stroke({ color: 0x38bdf8, width: 1.2 });
        g.rect(counterX + 18, counterY - 11, 20, 9).fill(0x38bdf8);
        // Shopping bags stack
        g.roundRect(counterX + counterW - 34, counterY - 10, 18, 14, 2).fill(0xfef3c7).stroke({ color: 0xb45309, width: 1 });
        // Owner sprite standing behind register (unless unmanned)
        if (!cur.isUnmannedMode) {
          const ox = counterX + counterW * 0.56;
          const oy = counterY + 18;
          g.roundRect(ox - 8, oy - 2, 16, 14, 5).fill(0xd96b43).stroke({ color: 0x1c1917, width: 1 });
          g.circle(ox, oy - 9, 7.5).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
          g.arc(ox, oy - 10, 7.5, Math.PI, 0).fill(0x451a03);
        }
        const regLbl = new Text({
          text: cur.isUnmannedMode ? '🤖 무인 키오스크' : '💳 계산대',
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 10,
            fontWeight: '800',
            fill: '#ffffff',
          }),
        });
        regLbl.position.set(counterX + 10, counterY + counterH - 16);
        stockLayer.addChild(regLbl);

        // === DRAW ENGINE-SPECIFIC INTERIOR FURNITURE & MERCHANDISE SHELVES ===
        const shelfAreaW = Math.max(220, innerW - (isCompact ? 0 : counterW + 24));
        const cols = isCompact ? 2 : Math.min(3, Math.max(2, displayed.length));
        const rows = Math.ceil(Math.max(1, displayed.length) / cols);
        const shelfW = Math.min(182, (shelfAreaW - (cols - 1) * 18) / cols);
        const shelfH = Math.min(82, Math.max(60, (floorH - (isCompact ? counterH + 24 : 26)) / Math.max(1, rows) - 16));

        displayed.forEach((item, idx) => {
          const col = idx % cols;
          const row = Math.floor(idx / cols);
          const sx = padX + col * (shelfW + 18);
          const sy = floorTop + 14 + row * (shelfH + 18);
          shelfCoords.push({ x: sx + shelfW / 2, y: sy + shelfH + 10 });

          const liveStock = pb ? (pb.liveStockByItemId[item.id] ?? item.stock) : item.stock;
          const isWindow = item.shelfSlot === 'window';
          const isCuration = item.shelfSlot === 'curation' || Boolean(item.isSignatureRecipe);
          const isAiTop = item.aiVisibility >= 0.6;
          const boxColor = BOX_PALETTE[idx % BOX_PALETTE.length];

          // Floor shadow under shelf furniture
          g.roundRect(sx + 3, sy + 5, shelfW, shelfH, 7).fill({ color: 0x1c1917, alpha: 0.12 });

          if (curPack.engineType === 'space') {
            // === TYPE C: SPACE BOOTHS / GYM STATIONS / SALON MIRRORS ===
            g.roundRect(sx, sy, shelfW, shelfH, 8)
              .fill(0xfdf8f0)
              .stroke({ color: isAiTop ? 0x0284c7 : 0x8c6239, width: 1.8 });
            // Desk / Partitioned Booths
            const seatCount = 3;
            const seatW = (shelfW - 20) / seatCount;
            for (let b = 0; b < seatCount; b++) {
              const bx = sx + 8 + b * (seatW + 2);
              // Desk top
              g.roundRect(bx, sy + 12, seatW - 4, 22, 4).fill(0xd6b892).stroke({ color: 0x785532, width: 1 });
              // Warm study lamp glow
              g.circle(bx + seatW / 2 - 2, sy + 16, 4).fill(0xfef08a).stroke({ color: 0xd97706, width: 0.8 });
              // Chair below desk
              g.roundRect(bx + 6, sy + 37, seatW - 16, 10, 4).fill(isAiTop ? 0x38bdf8 : 0x5f7a61);
            }
          } else if (curPack.engineType === 'kitchen') {
            // === TYPE A: KITCHEN DISPLAY WARMER CASE & SERVING STATION ===
            // Wooden lower cabinet + glass display case top
            g.roundRect(sx, sy + 16, shelfW, shelfH - 16, 6)
              .fill(isWarmStyle ? 0x8c6239 : 0x475569)
              .stroke({ color: 0x1c1917, width: 1.4 });
            // Glass food showcase
            g.roundRect(sx + 4, sy + 4, shelfW - 8, 34, 5)
              .fill(0xfffbeb)
              .stroke({ color: isAiTop ? 0x00b8d9 : 0xd97706, width: isWindow ? 2.2 : 1.4 });
            // Diagonal glass reflection shine
            g.moveTo(sx + 10, sy + 36).lineTo(sx + 22, sy + 6).stroke({ color: 0xffffff, width: 2.5, alpha: 0.7 });

            // Physical food trays / dishes inside showcase (disappear as sold!)
            const shownUnits = Math.min(8, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const ux = sx + 14 + (u % 4) * ((shelfW - 36) / 3.2);
              const uy = sy + 13 + Math.floor(u / 4) * 14;
              // Plate + food mound
              g.ellipse(ux, uy + 3, 9, 4.5).fill(0xf5f5f4).stroke({ color: 0xa8a29e, width: 0.8 });
              g.circle(ux, uy, 5.5).fill(boxColor).stroke({ color: 0x451a03, width: 0.8 });
            }
          } else {
            // === TYPE B: 2.5D WOODEN / METAL RETAIL GONDOLA DISPLAY SHELF ===
            // Backboard + Side wooden uprights
            g.roundRect(sx, sy, shelfW, shelfH, 6)
              .fill(isWarmStyle ? 0x9c6f44 : 0x64748b)
              .stroke({ color: 0x1c1917, width: 1.4 });
            // Two physical wooden shelf planks
            g.rect(sx + 5, sy + 20, shelfW - 10, 5).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);
            g.rect(sx + 5, sy + 41, shelfW - 10, 5).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);

            // Physical colorful product boxes/items standing ON the 2 shelf planks!
            const shownUnits = Math.min(10, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const rowIdx = Math.floor(u / 5);
              const colIdx = u % 5;
              const bx = sx + 10 + colIdx * ((shelfW - 24) / 5);
              const by = rowIdx === 0 ? sy + 7 : sy + 28;
              const bw = Math.max(10, (shelfW - 36) / 5);
              g.roundRect(bx, by, bw, 13, 2)
                .fill(colIdx % 2 === 0 ? boxColor : 0xfbbf24)
                .stroke({ color: 0x1c1917, width: 0.9 });
              // Mini label stripe on box
              g.rect(bx + 2, by + 4, bw - 4, 3).fill({ color: 0xffffff, alpha: 0.7 });
            }
          }

          // Top small spotlight / AI Hologram or Curation Tag
          if (isAiTop) {
            g.roundRect(sx + shelfW - 42, sy - 9, 40, 15, 7).fill(0x0284c7).stroke({ color: 0x7dd3fc, width: 1 });
            const aiTag = new Text({
              text: `AI ${Math.round(item.aiVisibility * 100)}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '800', fill: '#ffffff' }),
            });
            aiTag.position.set(sx + shelfW - 38, sy - 7);
            stockLayer.addChild(aiTag);
          } else if (isCuration) {
            g.roundRect(sx + shelfW - 46, sy - 9, 44, 15, 4).fill(0xfef08a).stroke({ color: 0xd97706, width: 1 });
            const curTag = new Text({
              text: '✍추천',
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '800', fill: '#92400e' }),
            });
            curTag.position.set(sx + shelfW - 41, sy - 7);
            stockLayer.addChild(curTag);
          }

          // Clean diegetic mini price tag strip along bottom edge of furniture
          g.roundRect(sx + 4, sy + shelfH - 18, shelfW - 8, 15, 4).fill({ color: 0x1c1917, alpha: 0.82 });
          const shortName = item.nameKo.length > 9 ? `${item.nameKo.slice(0, 8)}…` : item.nameKo;
          const tagTxt = new Text({
            text:
              curPack.engineType === 'space'
                ? `${shortName} · ₩${(item.playerPrice / 1000).toFixed(0)}k`
                : liveStock <= 0
                  ? `${shortName} · 품절!`
                  : `${shortName} (${liveStock}) ₩${(item.playerPrice / 1000).toFixed(1)}k`,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 9.5,
              fontWeight: '700',
              fill: liveStock <= 0 && curPack.engineType !== 'space' ? '#fca5a5' : '#fef3c7',
            }),
          });
          tagTxt.position.set(sx + 8, sy + shelfH - 16);
          stockLayer.addChild(tagTxt);
        });

        // Kitchen extra cozy dining tables in remaining open floor area (desktop)
        if (curPack.engineType === 'kitchen' && !isCompact && floorH > 190) {
          const tableY = counterY + 12;
          for (let t = 0; t < 2; t++) {
            const tx = padX + 36 + t * 110;
            if (tx + 50 < counterX) {
              g.ellipse(tx, tableY + 4, 24, 14).fill({ color: 0x000000, alpha: 0.1 });
              // Chairs
              g.circle(tx - 24, tableY, 7).fill(0x9c6f44).stroke({ color: 0x451a03, width: 1 });
              g.circle(tx + 24, tableY, 7).fill(0x9c6f44).stroke({ color: 0x451a03, width: 1 });
              // Round cafe/dining table
              g.circle(tx, tableY, 18).fill(0xe7cfa8).stroke({ color: 0x7c5832, width: 1.5 });
            }
          }
        }
      };

      const drawStaticArchitecture = () => {
        sceneLayer.removeChildren();
        const w = app.screen.width;
        const h = app.screen.height;
        const { state: cur, pack: curPack, isDayAnimating: running } = propsRef.current;

        const g = new Graphics();
        sceneLayer.addChild(g);

        const isCompact = w < 640;
        const skyH = isCompact ? 104 : Math.max(84, h * 0.19);
        const roadY = skyH;
        const roadH = Math.max(66, h * 0.16);
        const shopY = roadY + roadH;
        const backWallH = isCompact ? 34 : 44;
        const floorTop = shopY + 18 + backWallH;
        const doorW = Math.min(86, w * 0.15);
        const doorX = (w - doorW) / 2;
        doorPos = { x: w / 2, y: shopY + 12 };
        sidewalkLineY = roadY + roadH * 0.7;

        // 1. Sky + Clouds
        const skyColor =
          cur.weather === 'rainy' ? 0xdbe4ee : cur.weather === 'hype_storm' ? 0xdaf4f9 : 0xf6efe2;
        g.rect(0, 0, w, skyH).fill(skyColor);
        g.ellipse(w * 0.2, 22, 46, 11).fill({ color: 0xffffff, alpha: 0.5 });
        g.ellipse(w * 0.8, 26, 52, 12).fill({ color: 0xffffff, alpha: 0.45 });

        // 2. Neighborhood Buildings & GenRank LED Billboard
        const isHomogenized = cur.cityDiversityIndex < 42;
        const blockW = isCompact ? Math.floor((w - 36) / 2) : Math.min(200, w * 0.24);
        const bldgH = isCompact ? 46 : 58;
        const bldgTop = skyH - bldgH;

        // Left Neighbor
        g.roundRect(12, bldgTop, blockW, bldgH, 6)
          .fill(isHomogenized ? 0xe2e8f0 : 0xf6dccb)
          .stroke({ color: 0x334155, width: 1.5 });
        g.rect(12, bldgTop, blockW, 15).fill(isHomogenized ? 0x00b8d9 : 0xd96b43);
        const leftSign = new Text({
          text: isHomogenized ? 'ALGO CHAIN #12' : '골목 작은 공방',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: isCompact ? 10 : 11, fontWeight: '700', fill: '#ffffff' }),
        });
        leftSign.position.set(18, bldgTop + 1);
        sceneLayer.addChild(leftSign);

        // Center GenRank Billboard
        const boardW = isCompact ? w - 24 : Math.min(340, w * 0.4);
        const boardH = isCompact ? 38 : 46;
        const boardX = (w - boardW) / 2;
        const boardY = isCompact ? 6 : Math.max(6, skyH - 64);
        g.roundRect(boardX, boardY, boardW, boardH, 8)
          .fill(0x0f172a)
          .stroke({ color: 0x00b8d9, width: 2 });
        const topItem = [...cur.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
        const snap = cur.marketSnapshots[curPack.genrankPrimaryKey];
        const b1 = new Text({
          text: `📡 GenRank (${snap?.weekStart ?? '2026-12-20'} · ${snap?.status ?? 'SIM'})`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '700', fill: '#38bdf8' }),
        });
        b1.position.set(boardX + 10, boardY + 4);
        const b2Txt = topItem ? `#1 ${topItem.nameKo} (${Math.round(topItem.aiVisibility * 100)}%)` : curPack.nameKo;
        const b2 = new Text({
          text: isCompact && b2Txt.length > 26 ? `${b2Txt.slice(0, 25)}…` : b2Txt,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: isCompact ? 10.5 : 11.5, fontWeight: '700', fill: '#f8fafc' }),
        });
        b2.position.set(boardX + 10, boardY + (isCompact ? 18 : 22));
        sceneLayer.addChild(b1, b2);

        // Right Rival Shop
        const rightX = w - blockW - 12;
        g.roundRect(rightX, bldgTop, blockW, bldgH, 6).fill(0xe0f2fe).stroke({ color: 0x0284c7, width: 1.6 });
        g.rect(rightX, bldgTop, blockW, 15).fill(0x0284c7);
        const rivalLabel = new Text({
          text: isCompact ? `⚡ ${cur.rival.nameKo}` : `⚡ ${cur.rival.nameKo} (AI 1위 특가)`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: isCompact ? 10 : 11, fontWeight: '700', fill: '#ffffff' }),
        });
        rivalLabel.position.set(rightX + 8, bldgTop + 1);
        sceneLayer.addChild(rivalLabel);

        // 3. Road & Sidewalk
        g.rect(0, roadY, w, roadH * 0.44).fill(0xd6d3cd);
        for (let sx = 12; sx < w; sx += 36) g.rect(sx, roadY + roadH * 0.2, 18, 3).fill(0xf5f5f4);
        g.rect(0, roadY + roadH * 0.44, w, roadH * 0.56).fill(0xe7dfd1);

        // 4. Storefront Awning & Glass Entryway
        const isWarmStyle = cur.algoAlignment < 12;
        const stripeW = 22;
        for (let sx = 0; sx < w; sx += stripeW) {
          if (sx + stripeW > doorX && sx < doorX + doorW) continue;
          const alt = Math.floor(sx / stripeW) % 2 === 0;
          const col =
            cur.startupType === 'franchise'
              ? alt
                ? 0x0284c7
                : 0x38bdf8
              : alt
                ? 0xd96b43
                : 0xfffbeb;
          g.rect(sx, shopY, Math.min(stripeW, w - sx), 14).fill(col);
        }
        // Glass reflection bar & Open/Prep door sign
        g.rect(0, shopY + 14, doorX, 4).fill(0x44403c);
        g.rect(doorX + doorW, shopY + 14, w - (doorX + doorW), 4).fill(0x44403c);
        g.roundRect(doorX + 6, shopY + 2, doorW - 12, 15, 4).fill(running ? 0x16a34a : 0xb45309);
        const doorTxt = new Text({
          text: running ? 'OPEN' : '준비중',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        doorTxt.anchor.set(0.5, 0.5);
        doorTxt.position.set(w / 2, shopY + 9.5);
        sceneLayer.addChild(doorTxt);

        // Shop Signboard above door
        const signW = Math.min(250, w * 0.52);
        g.roundRect((w - signW) / 2, shopY - 22, signW, 22, 6)
          .fill(cur.startupType === 'franchise' ? 0x0369a1 : 0x5c3d2e)
          .stroke({ color: cur.startupType === 'franchise' ? 0x38bdf8 : 0xfbbf24, width: 1.6 });
        const shopTitle = new Text({
          text: `${cur.shopName}  Lv.${cur.shopLevel}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11.5, fontWeight: '800', fill: '#ffffff' }),
        });
        shopTitle.anchor.set(0.5, 0.5);
        shopTitle.position.set(w / 2, shopY - 11);
        sceneLayer.addChild(shopTitle);

        // 5. Interior Architectural Back Wall (Menu Board / Kitchen Appliances / Wall Decorations!)
        const wallY = shopY + 18;
        g.rect(0, wallY, w, backWallH).fill(isWarmStyle ? 0xede0cc : 0xe2eef5);
        g.rect(0, wallY + backWallH - 5, w, 5).fill(isWarmStyle ? 0x8c6239 : 0x64748b); // Baseboard molding

        // Chalkboard Menu / Brand Poster on Back Wall
        const menuW = Math.min(180, w * 0.28);
        const menuX = 24;
        g.roundRect(menuX, wallY + 5, menuW, backWallH - 12, 4)
          .fill(0x1f2937)
          .stroke({ color: 0xb45309, width: 2 });
        const menuTxt = new Text({
          text: `${curPack.nameKo} · ★${cur.reputation.toFixed(1)}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#fef3c7' }),
        });
        menuTxt.position.set(menuX + 8, wallY + (backWallH - 18) / 2);
        sceneLayer.addChild(menuTxt);

        // Equipment Visual Icons mounted along the Back Wall! (Fridge / Fryer / Demo Gear / Machines)
        const eqStartX = w - (isCompact ? 175 : 320);
        const eqSlotW = isCompact ? 54 : 98;
        curPack.equipments.forEach((eq, i) => {
          const lvl = cur.equipmentLevels[eq.id] ?? 1;
          const ex = eqStartX + i * (eqSlotW + 6);
          if (ex > menuX + menuW + 10) {
            g.roundRect(ex, wallY + 4, eqSlotW, backWallH - 9, 4)
              .fill(lvl >= 3 ? 0xfef3c7 : lvl === 2 ? 0xe0f2fe : 0xf5f5f4)
              .stroke({ color: lvl >= 2 ? 0xd97706 : 0x78716c, width: 1.3 });
            const elbl = new Text({
              text: isCompact ? `Lv.${lvl}` : `${eq.nameKo.slice(0, 6)} Lv.${lvl}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '700', fill: '#1c1917' }),
            });
            elbl.position.set(ex + 5, wallY + (backWallH - 16) / 2);
            sceneLayer.addChild(elbl);
          }
        });

        // 6. Warm Wood Plank / Tile Shop Floor
        g.rect(0, floorTop, w, h - floorTop).fill(isWarmStyle ? 0xf3e4cd : 0xeef5fa);
        const plankH = 26;
        for (let ty = floorTop; ty < h; ty += plankH) {
          g.moveTo(0, ty).lineTo(w, ty).stroke({ color: isWarmStyle ? 0xe4d0b2 : 0xdbeafe, width: 1 });
        }
        for (let tx = 0; tx < w; tx += 72) {
          g.moveTo(tx, floorTop).lineTo(tx, h).stroke({ color: isWarmStyle ? 0xe4d0b2 : 0xdbeafe, width: 0.7, alpha: 0.6 });
        }

        // Potted plants grow with trust!
        if (cur.trustOrientation >= 0) {
          drawPottedPlant(g, 18, floorTop + 14);
          if (cur.trustOrientation >= 14) drawPottedPlant(g, w - 18, floorTop + 14);
        }

        // Clickable Curation Pill when visitors are waiting for owner advice
        if (cur.curationQueue.length > 0 && !cur.isUnmannedMode && !running) {
          const pill = new Container();
          pill.eventMode = 'static';
          pill.cursor = 'pointer';
          const pg = new Graphics();
          pg.roundRect(0, 0, 174, 28, 14).fill(0xd96b43).stroke({ color: 0xffffff, width: 2 });
          const pt = new Text({
            text: `💬 고민 손님 ${cur.curationQueue.length}명 추천`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '800', fill: '#ffffff' }),
          });
          pt.position.set(14, 6);
          pill.addChild(pg, pt);
          pill.position.set(w - 188, floorTop + 6);
          pill.on('pointerdown', () => propsRef.current.onClickCurationHint());
          sceneLayer.addChild(pill);
        }
      };

      const spawnAmbientStreet = () => {
        walkerLayer.removeChildren();
        ambientWalkers.length = 0;
        const w = app.screen.width;
        const cur = propsRef.current.state;

        cur.citizens.slice(0, 8).forEach((cit, idx) => {
          const c = drawPersonSprite(cit.archetype, cit.isRegular);
          const startX = (idx / 8) * w;
          const y = sidewalkLineY + (idx % 2) * 8 - 4;
          c.position.set(startX, y);
          walkerLayer.addChild(c);
          ambientWalkers.push({
            container: c,
            x: startX,
            y,
            vx: (idx % 2 === 0 ? 1 : -1) * (0.45 + (idx % 3) * 0.14),
            bobPhase: idx,
            isAiType: cit.archetype === 'ai_devotee' || cit.archetype === 'trend_chaser',
            isRegular: cit.isRegular,
          });
        });
      };

      const spawnShopperFromEvent = (ev: DayTimelineEvent) => {
        const w = app.screen.width;
        const c = drawPersonSprite(ev.archetype, ev.isRegular);
        const carriedBox = new Graphics();
        carriedBox.roundRect(-5, -4, 10, 8, 2).fill(0xd96b43).stroke({ color: 0x1c1917, width: 1 });
        carriedBox.position.set(8, 0);
        carriedBox.visible = false;
        c.addChild(carriedBox);

        const bubbleBg =
          ev.tone === 'positive' ? (ev.isRegular ? 0xfef3c7 : 0xe0f2fe) : ev.tone === 'negative' ? 0xfee2e2 : 0xf1f5f9;
        const bubbleFg =
          ev.tone === 'positive' ? (ev.isRegular ? '#92400e' : '#0369a1') : ev.tone === 'negative' ? '#b91c1c' : '#475569';
        const bubble = makeBubble(ev.bubbleText, bubbleBg, bubbleFg);
        bubble.visible = ev.kind === 'pass_ignored';
        c.addChild(bubble);

        const fromLeft = Math.random() < 0.5;
        const startX = fromLeft ? -14 : w + 14;
        const shelfTarget = shelfCoords[(ev.shelfIndex ?? 0) % Math.max(1, shelfCoords.length)] ?? {
          x: doorPos.x,
          y: doorPos.y + 110,
        };

        c.position.set(startX, sidewalkLineY);
        walkerLayer.addChild(c);

        activeShoppers.push({
          eventId: ev.id,
          container: c,
          bubble,
          carriedBox,
          phase: ev.kind === 'pass_ignored' ? 'pass_by' : 'entering',
          x: startX,
          y: sidewalkLineY,
          targetX: ev.kind === 'pass_ignored' ? (fromLeft ? w + 30 : -30) : doorPos.x,
          targetY: ev.kind === 'pass_ignored' ? sidewalkLineY : doorPos.y + 24,
          shelfX: shelfTarget.x,
          shelfY: shelfTarget.y,
          counterX: registerPos.x,
          counterY: registerPos.y,
          doorX: doorPos.x,
          sidewalkY: sidewalkLineY,
          timer: 0,
          bobPhase: Math.random() * 5,
          event: ev,
        });
      };

      drawStaticArchitecture();
      drawPhysicalDioramaShelves();
      spawnAmbientStreet();

      let lastArchKey = '';
      let lastStockKey = '';

      app.ticker.add((ticker) => {
        const dt = ticker.deltaTime;
        const { state: cur, pack: curPack, isDayAnimating: running, livePlayback: pb, simSpeed: spd } = propsRef.current;
        const w = app.screen.width;
        const h = app.screen.height;

        const archKey = `${cur.day}-${running}-${cur.shopLevel}-${cur.reputation.toFixed(1)}-${cur.trustOrientation}-${cur.algoAlignment}-${cur.curationQueue.length}-${cur.cityDiversityIndex}-${cur.weather}-${Object.values(cur.equipmentLevels).join(',')}-${w}x${h}`;
        if (archKey !== lastArchKey) {
          lastArchKey = archKey;
          drawStaticArchitecture();
          drawPhysicalDioramaShelves();
        }

        const stockSig = pb
          ? Object.values(pb.liveStockByItemId).join(',')
          : cur.items.map((i) => `${i.shelfSlot}:${i.stock}:${i.playerPrice}`).join(',');
        if (stockSig !== lastStockKey) {
          lastStockKey = stockSig;
          drawPhysicalDioramaShelves();
        }

        // Reset event spawn tracking when day finishes
        if (!pb && spawnedEventIds.size > 0) {
          spawnedEventIds.clear();
          while (activeShoppers.length > 0) {
            const s = activeShoppers.pop()!;
            walkerLayer.removeChild(s.container);
            s.container.destroy({ children: true });
          }
        }

        // Spawn REAL timeline shoppers as business hours tick!
        if (pb) {
          for (const ev of pb.dispatchedEvents) {
            if (!spawnedEventIds.has(ev.id)) {
              spawnedEventIds.add(ev.id);
              spawnShopperFromEvent(ev);
            }
          }
        }

        // Ambient sidewalk pedestrians
        for (const aw of ambientWalkers) {
          aw.bobPhase += dt * 0.11;
          aw.x += aw.vx * dt * (running ? 1.1 : 0.7);
          if (aw.x > w + 20) aw.x = -18;
          if (aw.x < -20) aw.x = w + 18;
          aw.container.position.set(aw.x, aw.y + Math.sin(aw.bobPhase) * 1.4);
        }

        // Real timeline shoppers walking Door -> Shelf -> Counter -> Exit!
        const moveSpeed = 2.6 * spd;
        for (let i = activeShoppers.length - 1; i >= 0; i--) {
          const sh = activeShoppers[i];
          sh.bobPhase += dt * 0.2 * spd;

          if (sh.phase === 'browsing' || sh.phase === 'paying') {
            sh.timer -= dt * spd;
            if (sh.timer <= 0) {
              if (sh.phase === 'browsing') {
                if (sh.event.kind === 'buy') {
                  sh.carriedBox.visible = true;
                  sh.phase = 'to_counter';
                  sh.targetX = sh.counterX;
                  sh.targetY = sh.counterY;
                } else {
                  sh.bubble.visible = true;
                  sh.phase = 'exiting';
                  sh.targetX = sh.doorX;
                  sh.targetY = sh.sidewalkY;
                }
              } else {
                // Finished paying at register -> pop floating +₩ & sparkle!
                if (sh.event.price) {
                  spawnFloatingCash(
                    sh.counterX,
                    sh.counterY - 26,
                    sh.event.price,
                    sh.event.isRegular,
                    Boolean(sh.event.wasAiDriven),
                  );
                }
                sh.bubble.visible = true;
                sh.phase = 'exiting';
                sh.targetX = sh.doorX;
                sh.targetY = sh.sidewalkY;
              }
            }
          } else {
            const dx = sh.targetX - sh.x;
            const dy = sh.targetY - sh.y;
            const dist = Math.hypot(dx, dy);
            if (dist <= moveSpeed * dt + 3) {
              sh.x = sh.targetX;
              sh.y = sh.targetY;
              if (sh.phase === 'entering') {
                sh.phase = 'to_shelf';
                sh.targetX = sh.shelfX;
                sh.targetY = sh.shelfY;
              } else if (sh.phase === 'to_shelf') {
                sh.phase = 'browsing';
                sh.timer = 26;
              } else if (sh.phase === 'to_counter') {
                sh.phase = 'paying';
                sh.timer = 18;
              } else {
                // Reached sidewalk / left street -> despawn cleanly
                walkerLayer.removeChild(sh.container);
                sh.container.destroy({ children: true });
                activeShoppers.splice(i, 1);
                continue;
              }
            } else {
              sh.x += (dx / dist) * moveSpeed * dt;
              sh.y += (dy / dist) * moveSpeed * dt;
            }
          }

          sh.container.position.set(sh.x, sh.y + Math.sin(sh.bobPhase) * 1.8);

          // Trail sparkles: Gold for regulars, Cyan AR for AI-driven buyers
          if (Math.random() < 0.08) {
            const dot = new Graphics();
            if (sh.event.isRegular) {
              dot.circle(0, 0, 2.4).fill({ color: 0xf59e0b, alpha: 0.75 });
            } else if (sh.event.wasAiDriven || sh.event.archetype === 'ai_devotee') {
              dot.rect(-2, -2, 4, 4).fill({ color: 0x00b8d9, alpha: 0.6 });
            } else {
              dot.destroy();
              continue;
            }
            dot.position.set(sh.x, sh.y + 8);
            fxLayer.addChild(dot);
            fxList.push({ node: dot, vx: 0, vy: -0.4, life: 24, maxLife: 24 });
          }
        }

        // Kitchen cooking steam wisps during live open hours
        if (curPack.engineType === 'kitchen' && running && Math.random() < 0.14) {
          const puff = new Graphics();
          puff.circle(0, 0, 5).fill({ color: 0xffffff, alpha: 0.45 });
          puff.position.set(w * 0.65 + Math.random() * 90, doorPos.y + 34);
          fxLayer.addChild(puff);
          fxList.push({ node: puff, vx: (Math.random() - 0.5) * 0.3, vy: -0.75, life: 32, maxLife: 32 });
        }

        // Weather particles
        if (cur.weather === 'rainy' && Math.random() < 0.4) {
          const drop = new Graphics();
          drop.moveTo(0, 0).lineTo(-3, 12).stroke({ color: 0x60a5fa, width: 1.2, alpha: 0.5 });
          drop.position.set(Math.random() * w, 0);
          fxLayer.addChild(drop);
          fxList.push({ node: drop, vx: -1.4, vy: 7, life: 36, maxLife: 36 });
        }

        for (let i = fxList.length - 1; i >= 0; i--) {
          const p = fxList[i];
          p.node.x += p.vx * dt;
          p.node.y += p.vy * dt;
          p.life -= dt;
          p.node.alpha = Math.max(0, p.life / p.maxLife);
          if (p.life <= 0) {
            fxLayer.removeChild(p.node);
            if (!p.node.destroyed) p.node.destroy({ children: true });
            fxList.splice(i, 1);
          }
        }

        // Time-of-day atmospheric lighting synced to real clockHour (09:00 -> 17:30 Sunset -> 20:30 Night!)
        moodLayer.clear();
        if (pb) {
          const hr = pb.clockHour;
          if (hr >= 16.5 && hr < 19.5) {
            const sunsetAlpha = Math.sin(((hr - 16.5) / 3.0) * Math.PI) * 0.18;
            moodLayer.rect(0, 0, w, h).fill({ color: 0xf97316, alpha: sunsetAlpha });
            moodLayer.circle(w * 0.3, doorPos.y + 110, 75).fill({ color: 0xfef08a, alpha: sunsetAlpha * 0.9 });
            moodLayer.circle(w * 0.7, doorPos.y + 110, 75).fill({ color: 0xfef08a, alpha: sunsetAlpha * 0.9 });
          } else if (hr >= 19.5) {
            const nightAlpha = Math.min(0.24, ((hr - 19.5) / 2.0) * 0.24);
            moodLayer.rect(0, 0, w, h).fill({ color: 0x0f172a, alpha: nightAlpha });
            moodLayer.circle(w * 0.5, doorPos.y + 120, 120).fill({ color: 0xfde68a, alpha: 0.14 });
          }
        }
      });
    };

    void init();

    return () => {
      destroyed = true;
      if (initialized) {
        try {
          app.destroy(true, { children: true });
        } catch {
          // Ignore teardown race
        }
      }
    };
  }, [pack.id]);

  return (
    <div
      ref={hostRef}
      className="shop-canvas-host"
      aria-label="추천사회 실시간 2.5D 디오라마 상점 및 거리 화면"
    />
  );
}
