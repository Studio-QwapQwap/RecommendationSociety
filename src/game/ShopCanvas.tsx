import { useEffect, useRef } from 'react';
import { Application, Container, Graphics, Text, TextStyle } from 'pixi.js';
import type { DayTimelineEvent, GameState, SectorPack } from '../sim/types.ts';
import type { BuildToolSelection, LiveDayPlayback } from '../store/gameStore.ts';
import { FLOOR_THEMES } from '../sim/decor.ts';

interface ShopCanvasProps {
  state: GameState;
  pack: SectorPack;
  isDayAnimating: boolean;
  livePlayback: LiveDayPlayback | null;
  simSpeed: 1 | 2 | 3;
  buildTool: BuildToolSelection;
  manualCheckoutEnabled: boolean;
  onClickFloorTile: (col: number, row: number) => void;
  onClickCurationHint: () => void;
  onCustomerArriveCounter: (ev: DayTimelineEvent) => void;
  onClickCheckoutCounter: () => void;
}

interface AmbientWalker {
  container: Container;
  x: number;
  y: number;
  vx: number;
  bobPhase: number;
}

interface ActiveShopper {
  eventId: string;
  container: Container;
  bubble: Container;
  carriedBox: Graphics;
  phase: 'entering' | 'to_shelf' | 'browsing' | 'to_counter' | 'waiting_checkout' | 'paying' | 'exiting' | 'pass_by';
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
 * PixiJS v8 Interactive 2.5D Diorama Shop Canvas:
 * - Zero arc() stray-line bugs (uses clean ellipses/rounded primitives!)
 * - Renders player's custom 6x3 grid layout of Shelves, Decor (Monstera, A-Board, AI Holo, Rug, Lamp), and Counter
 * - Interactive clickable tile grid in Build/Decorate Mode (place / move / remove)
 * - Real timeline shoppers walk Door -> Placed Shelf -> Pick Up Item -> Placed Checkout Counter
 * - Clickable [💳 계산하기!] prompt at Checkout Counter for hands-on manual checkout with friendly bonus!
 */
export function ShopCanvas({
  state,
  pack,
  isDayAnimating,
  livePlayback,
  simSpeed,
  buildTool,
  manualCheckoutEnabled,
  onClickFloorTile,
  onClickCurationHint,
  onCustomerArriveCounter,
  onClickCheckoutCounter,
}: ShopCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const propsRef = useRef({
    state,
    pack,
    isDayAnimating,
    livePlayback,
    simSpeed,
    buildTool,
    manualCheckoutEnabled,
    onClickFloorTile,
    onClickCurationHint,
    onCustomerArriveCounter,
    onClickCheckoutCounter,
  });
  propsRef.current = {
    state,
    pack,
    isDayAnimating,
    livePlayback,
    simSpeed,
    buildTool,
    manualCheckoutEnabled,
    onClickFloorTile,
    onClickCurationHint,
    onCustomerArriveCounter,
    onClickCheckoutCounter,
  };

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
      const gridOverlayLayer = new Container();
      const stockLayer = new Container();
      const walkerLayer = new Container();
      const fxLayer = new Container();
      const moodLayer = new Graphics();

      app.stage.addChild(sceneLayer, gridOverlayLayer, stockLayer, walkerLayer, fxLayer, moodLayer);

      const spawnFloatingCash = (x: number, y: number, amount: number, isRegular: boolean, isAi: boolean, isManualBonus = false) => {
        const c = new Container();
        const txt = new Text({
          text: isManualBonus
            ? `💳 +₩${amount.toLocaleString()} ♥`
            : isRegular
              ? `♥ +₩${amount.toLocaleString()}`
              : isAi
                ? `📡 +₩${amount.toLocaleString()}`
                : `+₩${amount.toLocaleString()}`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 13,
            fontWeight: '800',
            fill: isManualBonus ? '#15803d' : isRegular ? '#b45309' : isAi ? '#0284c7' : '#15803d',
            stroke: { color: '#ffffff', width: 3.5 },
          }),
        });
        txt.anchor.set(0.5, 0.5);
        c.addChild(txt);
        c.position.set(x, y);
        fxLayer.addChild(c);
        fxList.push({ node: c, vx: 0, vy: -0.75, life: 56, maxLife: 56 });
      };

      // Clean person sprite (NO g.arc() -> ZERO stray diagonal lines!)
      const drawPersonSprite = (archetype: string, isRegular: boolean): Container => {
        const c = new Container();
        const body = new Graphics();
        const color = ARCHETYPE_COLORS[archetype] ?? 0x64748b;
        body.ellipse(0, 12, 9, 4).fill({ color: 0x000000, alpha: 0.18 });
        body.rect(-4, 4, 3, 7).fill(0x292524);
        body.rect(1, 4, 3, 7).fill(0x292524);
        body.roundRect(-7, -6, 14, 13, 5).fill(color).stroke({ color: 0x1c1917, width: 1 });
        body.circle(0, -13, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
        // Hair cap drawn cleanly with rounded ellipse (never arc!)
        body.ellipse(0, -17.5, 6.5, 3.2).fill(0x292524);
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

      const getGridMetrics = () => {
        const w = app.screen.width;
        const h = app.screen.height;
        const isCompact = w < 640;
        const skyH = isCompact ? 104 : Math.max(84, h * 0.19);
        const roadH = Math.max(66, h * 0.16);
        const shopY = skyH + roadH;
        const backWallH = isCompact ? 34 : 44;
        const floorTop = shopY + 18 + backWallH;
        const padX = Math.max(20, w * 0.04);
        const padY = 12;
        const cols = propsRef.current.state.layout?.cols ?? 6;
        const rows = propsRef.current.state.layout?.rows ?? 3;
        const gridW = w - padX * 2;
        const gridH = Math.max(150, h - floorTop - padY * 2);
        const cellW = gridW / cols;
        const cellH = gridH / rows;
        return { w, h, isCompact, skyH, roadH, shopY, backWallH, floorTop, padX, padY, cols, rows, cellW, cellH };
      };

      const drawDecorSprite = (g: Graphics, defId: string, cx: number, cy: number, cellW: number, cellH: number) => {
        if (defId === 'monstera_plant') {
          g.ellipse(cx, cy + 16, 15, 6).fill({ color: 0x000000, alpha: 0.14 });
          g.roundRect(cx - 12, cy + 2, 24, 16, 4).fill(0xb45309).stroke({ color: 0x78350f, width: 1.2 });
          g.circle(cx - 9, cy - 6, 9).fill(0x4d7c0f);
          g.circle(cx + 9, cy - 6, 9).fill(0x65a30d);
          g.circle(cx, cy - 14, 10).fill(0x3f6212);
        } else if (defId === 'chalk_aboard') {
          g.roundRect(cx - 18, cy - 18, 36, 36, 4).fill(0x7c5832).stroke({ color: 0x1c1917, width: 1.2 });
          g.roundRect(cx - 14, cy - 14, 28, 24, 2).fill(0x1f2937);
          g.rect(cx - 10, cy - 9, 20, 3).fill(0xfef08a);
          g.rect(cx - 10, cy - 2, 14, 3).fill(0xffffff);
        } else if (defId === 'ai_holo_stand') {
          g.ellipse(cx, cy + 16, 16, 6).fill({ color: 0x00b8d9, alpha: 0.25 });
          g.roundRect(cx - 10, cy + 6, 20, 12, 3).fill(0x1e293b).stroke({ color: 0x38bdf8, width: 1.2 });
          g.roundRect(cx - 15, cy - 18, 30, 22, 6).fill({ color: 0x00b8d9, alpha: 0.35 }).stroke({ color: 0x38bdf8, width: 1.6 });
          g.rect(cx - 9, cy - 11, 18, 3).fill(0xe0f2fe);
          g.rect(cx - 9, cy - 4, 12, 3).fill(0x7dd3fc);
        } else if (defId === 'warm_rug') {
          const rw = Math.min(cellW - 14, 96);
          const rh = Math.min(cellH - 14, 52);
          g.roundRect(cx - rw / 2, cy - rh / 2, rw, rh, 10)
            .fill({ color: 0xd96b43, alpha: 0.42 })
            .stroke({ color: 0x9a3412, width: 1.5 });
          g.roundRect(cx - rw / 2 + 6, cy - rh / 2 + 6, rw - 12, rh - 12, 6)
            .fill({ color: 0xfef3c7, alpha: 0.55 });
        } else if (defId === 'neon_lamp') {
          g.circle(cx, cy - 6, 24).fill({ color: 0xfef08a, alpha: 0.28 });
          g.rect(cx - 2, cy - 8, 4, 24).fill(0x57534e);
          g.ellipse(cx, cy + 16, 10, 4).fill(0x44403c);
          g.roundRect(cx - 11, cy - 20, 22, 13, 5).fill(0xfde047).stroke({ color: 0xd97706, width: 1.2 });
        }
      };

      const drawGridOverlay = () => {
        gridOverlayLayer.removeChildren();
        const { buildTool: tool, state: cur, isDayAnimating: running } = propsRef.current;
        if (running || tool.mode === 'none') return;

        const m = getGridMetrics();
        for (let r = 0; r < m.rows; r++) {
          for (let c = 0; c < m.cols; c++) {
            const x = m.padX + c * m.cellW + 4;
            const y = m.floorTop + m.padY + r * m.cellH + 4;
            const cw = m.cellW - 8;
            const ch = m.cellH - 8;
            const occupied = cur.layout.objects.find((o) => o.col === c && o.row === r);
            const isSelectedMoving = Boolean(tool.movingObjectId && occupied?.id === tool.movingObjectId);

            const tile = new Container();
            tile.eventMode = 'static';
            tile.cursor = 'pointer';

            const tg = new Graphics();
            const fillCol = isSelectedMoving
              ? 0xfbbf24
              : tool.mode === 'remove' && occupied
                ? 0xfca5a5
                : !occupied && (tool.mode === 'place' || (tool.mode === 'move' && tool.movingObjectId))
                  ? 0x86efac
                  : 0xffffff;
            tg.roundRect(x, y, cw, ch, 8)
              .fill({ color: fillCol, alpha: isSelectedMoving ? 0.45 : 0.28 })
              .stroke({ color: isSelectedMoving ? 0xd97706 : 0x57534e, width: isSelectedMoving ? 2.4 : 1.2 });
            tile.addChild(tg);

            tile.on('pointerdown', () => propsRef.current.onClickFloorTile(c, r));
            gridOverlayLayer.addChild(tile);
          }
        }
      };

      /**
       * Renders player's custom placed Shelves, Decor, and Checkout Counter onto the 6x3 grid!
       */
      const drawCustomShopFloor = () => {
        stockLayer.removeChildren();
        shelfCoords.length = 0;
        const { state: cur, pack: curPack, livePlayback: pb, manualCheckoutEnabled: isManual } = propsRef.current;
        const m = getGridMetrics();
        const g = new Graphics();
        stockLayer.addChild(g);

        const displayed = cur.items.filter((i) => i.shelfSlot !== 'none');
        const isWarmStyle = cur.layout.floorTheme !== 'cyber_cyan';

        // Draw rugs underneath everything first
        for (const obj of cur.layout.objects) {
          if (obj.kind === 'decor' && obj.defId === 'warm_rug') {
            const cx = m.padX + (obj.col + 0.5) * m.cellW;
            const cy = m.floorTop + m.padY + (obj.row + 0.5) * m.cellH;
            drawDecorSprite(g, obj.defId, cx, cy, m.cellW, m.cellH);
          }
        }

        // Draw placed shelves, decor, and checkout counter
        const sortedShelves = cur.layout.objects
          .filter((o) => o.kind === 'shelf')
          .sort((a, b) => (a.shelfOrder ?? 0) - (b.shelfOrder ?? 0));

        sortedShelves.forEach((obj, idx) => {
          const sx = m.padX + obj.col * m.cellW + 8;
          const sy = m.floorTop + m.padY + obj.row * m.cellH + 8;
          const shelfW = m.cellW - 16;
          const shelfH = m.cellH - 16;
          shelfCoords.push({ x: sx + shelfW / 2, y: sy + shelfH - 4 });

          const item = displayed[idx];
          const liveStock = item ? (pb ? (pb.liveStockByItemId[item.id] ?? item.stock) : item.stock) : 0;
          const isCuration = item ? item.shelfSlot === 'curation' || Boolean(item.isSignatureRecipe) : false;
          const isAiTop = item ? item.aiVisibility >= 0.6 : false;
          const boxColor = BOX_PALETTE[idx % BOX_PALETTE.length];

          // Floor shadow
          g.roundRect(sx + 3, sy + 5, shelfW, shelfH, 7).fill({ color: 0x1c1917, alpha: 0.12 });

          if (curPack.engineType === 'space') {
            g.roundRect(sx, sy, shelfW, shelfH, 8)
              .fill(0xfdf8f0)
              .stroke({ color: isAiTop ? 0x0284c7 : 0x8c6239, width: 1.6 });
            const seats = Math.max(2, Math.min(3, Math.floor(shelfW / 44)));
            const seatW = (shelfW - 16) / seats;
            for (let b = 0; b < seats; b++) {
              const bx = sx + 6 + b * (seatW + 2);
              g.roundRect(bx, sy + 10, seatW - 4, 20, 4).fill(0xd6b892).stroke({ color: 0x785532, width: 1 });
              g.circle(bx + seatW / 2 - 2, sy + 14, 3.5).fill(0xfef08a).stroke({ color: 0xd97706, width: 0.8 });
              g.roundRect(bx + 5, sy + 33, seatW - 14, 9, 3).fill(isAiTop ? 0x38bdf8 : 0x5f7a61);
            }
          } else if (curPack.engineType === 'kitchen') {
            g.roundRect(sx, sy + 14, shelfW, shelfH - 14, 6)
              .fill(isWarmStyle ? 0x8c6239 : 0x475569)
              .stroke({ color: 0x1c1917, width: 1.3 });
            g.roundRect(sx + 4, sy + 4, shelfW - 8, Math.max(26, shelfH - 36), 5)
              .fill(0xfffbeb)
              .stroke({ color: isAiTop ? 0x00b8d9 : 0xd97706, width: 1.5 });
            const shownUnits = Math.min(8, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const ux = sx + 14 + (u % 4) * ((shelfW - 28) / 3.4);
              const uy = sy + 12 + Math.floor(u / 4) * 12;
              g.ellipse(ux, uy + 2.5, 7.5, 3.5).fill(0xf5f5f4).stroke({ color: 0xa8a29e, width: 0.7 });
              g.circle(ux, uy, 4.5).fill(boxColor).stroke({ color: 0x451a03, width: 0.7 });
            }
          } else {
            g.roundRect(sx, sy, shelfW, shelfH, 6)
              .fill(isWarmStyle ? 0x9c6f44 : 0x64748b)
              .stroke({ color: 0x1c1917, width: 1.3 });
            g.rect(sx + 5, sy + shelfH * 0.34, shelfW - 10, 4).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);
            g.rect(sx + 5, sy + shelfH * 0.62, shelfW - 10, 4).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);
            const shownUnits = Math.min(10, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const rIdx = Math.floor(u / 5);
              const cIdx = u % 5;
              const bw = Math.max(8, (shelfW - 30) / 5);
              const bx = sx + 8 + cIdx * ((shelfW - 18) / 5);
              const by = rIdx === 0 ? sy + shelfH * 0.34 - 12 : sy + shelfH * 0.62 - 12;
              g.roundRect(bx, by, bw, 11, 2)
                .fill(cIdx % 2 === 0 ? boxColor : 0xfbbf24)
                .stroke({ color: 0x1c1917, width: 0.8 });
            }
          }

          // Top status tag
          if (item && isAiTop) {
            g.roundRect(sx + shelfW - 38, sy - 7, 36, 14, 6).fill(0x0284c7).stroke({ color: 0x7dd3fc, width: 1 });
            const aiTag = new Text({
              text: `AI ${Math.round(item.aiVisibility * 100)}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 8.5, fontWeight: '800', fill: '#ffffff' }),
            });
            aiTag.position.set(sx + shelfW - 34, sy - 5);
            stockLayer.addChild(aiTag);
          } else if (item && isCuration) {
            g.roundRect(sx + shelfW - 40, sy - 7, 38, 14, 4).fill(0xfef08a).stroke({ color: 0xd97706, width: 1 });
            const curTag = new Text({
              text: '✍추천',
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 8.5, fontWeight: '800', fill: '#92400e' }),
            });
            curTag.position.set(sx + shelfW - 36, sy - 5);
            stockLayer.addChild(curTag);
          }

          // Mini diegetic price strip
          g.roundRect(sx + 4, sy + shelfH - 16, shelfW - 8, 14, 4).fill({ color: 0x1c1917, alpha: 0.84 });
          const labelStr = !item
            ? '빈 매대 (진열 가능)'
            : curPack.engineType === 'space'
              ? `${item.nameKo.slice(0, 7)} ₩${(item.playerPrice / 1000).toFixed(0)}k`
              : liveStock <= 0
                ? `${item.nameKo.slice(0, 7)} 품절!`
                : `${item.nameKo.slice(0, 7)} (${liveStock})`;
          const tagTxt = new Text({
            text: labelStr,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 9,
              fontWeight: '700',
              fill: !item ? '#a8a29e' : liveStock <= 0 && curPack.engineType !== 'space' ? '#fca5a5' : '#fef3c7',
            }),
          });
          tagTxt.position.set(sx + 7, sy + shelfH - 14);
          stockLayer.addChild(tagTxt);
        });

        // Draw other placed Decor items
        for (const obj of cur.layout.objects) {
          if (obj.kind === 'decor' && obj.defId !== 'warm_rug') {
            const cx = m.padX + (obj.col + 0.5) * m.cellW;
            const cy = m.floorTop + m.padY + (obj.row + 0.5) * m.cellH;
            drawDecorSprite(g, obj.defId, cx, cy, m.cellW, m.cellH);
          }
        }

        // Draw Placed Checkout Counter + Owner (NO g.arc()!) + Interactive Manual Checkout Button!
        const counterObj = cur.layout.objects.find((o) => o.kind === 'counter') ?? { col: 5, row: 2 };
        const counterX = m.padX + counterObj.col * m.cellW + 8;
        const counterY = m.floorTop + m.padY + counterObj.row * m.cellH + 14;
        const counterW = m.cellW - 16;
        const counterH = Math.max(42, m.cellH - 24);
        registerPos = { x: counterX + counterW * 0.5, y: counterY - 8 };

        g.roundRect(counterX + 4, counterY + 6, counterW, counterH, 8).fill({ color: 0x1c1917, alpha: 0.15 });
        g.roundRect(counterX, counterY, counterW, counterH, 8)
          .fill(isWarmStyle ? 0x7c5832 : 0x334155)
          .stroke({ color: 0x1c1917, width: 1.5 });
        g.roundRect(counterX - 3, counterY - 4, counterW + 6, 14, 5)
          .fill(isWarmStyle ? 0xc29563 : 0x94a3b8)
          .stroke({ color: 0x1c1917, width: 1.2 });
        // POS screen
        g.roundRect(counterX + 10, counterY - 12, 24, 15, 3).fill(0x1e293b).stroke({ color: 0x38bdf8, width: 1.2 });
        g.rect(counterX + 13, counterY - 9, 18, 8).fill(0x38bdf8);

        // Owner Sprite behind counter (clean ellipse hair — ZERO stray line!)
        if (!cur.isUnmannedMode) {
          const ox = counterX + counterW * 0.58;
          const oy = counterY + 18;
          g.roundRect(ox - 7, oy - 2, 14, 12, 4).fill(0xd96b43).stroke({ color: 0x1c1917, width: 1 });
          g.circle(ox, oy - 9, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
          g.ellipse(ox, oy - 13.5, 6.5, 3).fill(0x451a03);
        }

        const regLbl = new Text({
          text: cur.isUnmannedMode ? '🤖 무인 POS' : '💳 계산대',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        regLbl.position.set(counterX + 8, counterY + counterH - 15);
        stockLayer.addChild(regLbl);

        // Interactive Clickable [💳 계산하기!] button right over counter when shoppers are waiting!
        const waitingCount = pb?.pendingCheckoutQueue.length ?? 0;
        if (waitingCount > 0 && isManual && !cur.isUnmannedMode) {
          const btn = new Container();
          btn.eventMode = 'static';
          btn.cursor = 'pointer';
          const bg = new Graphics();
          bg.roundRect(-62, -16, 124, 30, 15).fill(0x16a34a).stroke({ color: 0xffffff, width: 2.2 });
          const bt = new Text({
            text: `💳 계산하기! (${waitingCount})`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '800', fill: '#ffffff' }),
          });
          bt.anchor.set(0.5, 0.5);
          bt.position.set(0, -1);
          btn.addChild(bg, bt);
          btn.position.set(counterX + counterW / 2, counterY - 22);
          btn.on('pointerdown', () => propsRef.current.onClickCheckoutCounter());
          stockLayer.addChild(btn);
        }
      };

      const drawStaticArchitecture = () => {
        sceneLayer.removeChildren();
        const { state: cur, pack: curPack, isDayAnimating: running } = propsRef.current;
        const m = getGridMetrics();
        const g = new Graphics();
        sceneLayer.addChild(g);

        const theme = FLOOR_THEMES.find((t) => t.id === cur.layout.floorTheme) ?? FLOOR_THEMES[0];
        const roadY = m.skyH;
        const doorW = Math.min(86, m.w * 0.15);
        const doorX = (m.w - doorW) / 2;
        doorPos = { x: m.w / 2, y: m.shopY + 12 };
        sidewalkLineY = roadY + m.roadH * 0.7;

        // 1. Sky
        const skyColor =
          cur.weather === 'rainy' ? 0xdbe4ee : cur.weather === 'hype_storm' ? 0xdaf4f9 : 0xf6efe2;
        g.rect(0, 0, m.w, m.skyH).fill(skyColor);
        g.ellipse(m.w * 0.2, 22, 46, 11).fill({ color: 0xffffff, alpha: 0.5 });
        g.ellipse(m.w * 0.8, 26, 52, 12).fill({ color: 0xffffff, alpha: 0.45 });

        // 2. Across-the-street Neighborhood & GenRank Billboard
        const isHomogenized = cur.cityDiversityIndex < 42;
        const blockW = m.isCompact ? Math.floor((m.w - 36) / 2) : Math.min(200, m.w * 0.24);
        const bldgH = m.isCompact ? 46 : 58;
        const bldgTop = m.skyH - bldgH;

        g.roundRect(12, bldgTop, blockW, bldgH, 6)
          .fill(isHomogenized ? 0xe2e8f0 : 0xf6dccb)
          .stroke({ color: 0x334155, width: 1.5 });
        g.rect(12, bldgTop, blockW, 15).fill(isHomogenized ? 0x00b8d9 : 0xd96b43);
        const leftSign = new Text({
          text: isHomogenized ? 'ALGO CHAIN #12' : '골목 작은 공방',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: m.isCompact ? 10 : 11, fontWeight: '700', fill: '#ffffff' }),
        });
        leftSign.position.set(18, bldgTop + 1);
        sceneLayer.addChild(leftSign);

        const boardW = m.isCompact ? m.w - 24 : Math.min(340, m.w * 0.4);
        const boardH = m.isCompact ? 38 : 46;
        const boardX = (m.w - boardW) / 2;
        const boardY = m.isCompact ? 6 : Math.max(6, m.skyH - 64);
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
          text: m.isCompact && b2Txt.length > 26 ? `${b2Txt.slice(0, 25)}…` : b2Txt,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: m.isCompact ? 10.5 : 11.5, fontWeight: '700', fill: '#f8fafc' }),
        });
        b2.position.set(boardX + 10, boardY + (m.isCompact ? 18 : 22));
        sceneLayer.addChild(b1, b2);

        const rightX = m.w - blockW - 12;
        g.roundRect(rightX, bldgTop, blockW, bldgH, 6).fill(0xe0f2fe).stroke({ color: 0x0284c7, width: 1.6 });
        g.rect(rightX, bldgTop, blockW, 15).fill(0x0284c7);
        const rivalLabel = new Text({
          text: m.isCompact ? `⚡ ${cur.rival.nameKo}` : `⚡ ${cur.rival.nameKo} (AI 1위 특가)`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: m.isCompact ? 10 : 11, fontWeight: '700', fill: '#ffffff' }),
        });
        rivalLabel.position.set(rightX + 8, bldgTop + 1);
        sceneLayer.addChild(rivalLabel);

        // 3. Road & Sidewalk
        g.rect(0, roadY, m.w, m.roadH * 0.44).fill(0xd6d3cd);
        for (let sx = 12; sx < m.w; sx += 36) g.rect(sx, roadY + m.roadH * 0.2, 18, 3).fill(0xf5f5f4);
        g.rect(0, roadY + m.roadH * 0.44, m.w, m.roadH * 0.56).fill(0xe7dfd1);

        // 4. Storefront Awning & Door
        const stripeW = 22;
        for (let sx = 0; sx < m.w; sx += stripeW) {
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
          g.rect(sx, m.shopY, Math.min(stripeW, m.w - sx), 14).fill(col);
        }
        g.rect(0, m.shopY + 14, doorX, 4).fill(0x44403c);
        g.rect(doorX + doorW, m.shopY + 14, m.w - (doorX + doorW), 4).fill(0x44403c);
        g.roundRect(doorX + 6, m.shopY + 2, doorW - 12, 15, 4).fill(running ? 0x16a34a : 0xb45309);
        const doorTxt = new Text({
          text: running ? 'OPEN' : '준비중',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        doorTxt.anchor.set(0.5, 0.5);
        doorTxt.position.set(m.w / 2, m.shopY + 9.5);
        sceneLayer.addChild(doorTxt);

        const signW = Math.min(250, m.w * 0.52);
        g.roundRect((m.w - signW) / 2, m.shopY - 22, signW, 22, 6)
          .fill(cur.startupType === 'franchise' ? 0x0369a1 : 0x5c3d2e)
          .stroke({ color: cur.startupType === 'franchise' ? 0x38bdf8 : 0xfbbf24, width: 1.6 });
        const shopTitle = new Text({
          text: `${cur.shopName}  Lv.${cur.shopLevel}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11.5, fontWeight: '800', fill: '#ffffff' }),
        });
        shopTitle.anchor.set(0.5, 0.5);
        shopTitle.position.set(m.w / 2, m.shopY - 11);
        sceneLayer.addChild(shopTitle);

        // 5. Interior Back Wall + Menu Board + Wall Equipment
        const wallY = m.shopY + 18;
        g.rect(0, wallY, m.w, m.backWallH).fill(theme.wallColor);
        g.rect(0, wallY + m.backWallH - 5, m.w, 5).fill(0x8c6239);

        const menuW = Math.min(185, m.w * 0.28);
        g.roundRect(22, wallY + 5, menuW, m.backWallH - 12, 4)
          .fill(0x1f2937)
          .stroke({ color: 0xb45309, width: 2 });
        const menuTxt = new Text({
          text: `${curPack.nameKo} · ★${cur.reputation.toFixed(1)}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#fef3c7' }),
        });
        menuTxt.position.set(30, wallY + (m.backWallH - 18) / 2);
        sceneLayer.addChild(menuTxt);

        const eqStartX = m.w - (m.isCompact ? 175 : 320);
        const eqSlotW = m.isCompact ? 54 : 98;
        curPack.equipments.forEach((eq, i) => {
          const lvl = cur.equipmentLevels[eq.id] ?? 1;
          const ex = eqStartX + i * (eqSlotW + 6);
          if (ex > 22 + menuW + 10) {
            g.roundRect(ex, wallY + 4, eqSlotW, m.backWallH - 9, 4)
              .fill(lvl >= 3 ? 0xfef3c7 : lvl === 2 ? 0xe0f2fe : 0xf5f5f4)
              .stroke({ color: lvl >= 2 ? 0xd97706 : 0x78716c, width: 1.3 });
            const elbl = new Text({
              text: m.isCompact ? `Lv.${lvl}` : `${eq.nameKo.slice(0, 6)} Lv.${lvl}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '700', fill: '#1c1917' }),
            });
            elbl.position.set(ex + 5, wallY + (m.backWallH - 16) / 2);
            sceneLayer.addChild(elbl);
          }
        });

        // 6. Custom Theme Interior Floor
        g.rect(0, m.floorTop, m.w, m.h - m.floorTop).fill(theme.floorColor);
        const plankH = 26;
        for (let ty = m.floorTop; ty < m.h; ty += plankH) {
          g.moveTo(0, ty).lineTo(m.w, ty).stroke({ color: theme.plankColor, width: 1 });
        }
        for (let tx = 0; tx < m.w; tx += 72) {
          g.moveTo(tx, m.floorTop).lineTo(tx, m.h).stroke({ color: theme.plankColor, width: 0.7, alpha: 0.6 });
        }

        // Clickable Curation Pill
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
          pill.position.set(m.w - 188, m.floorTop + 6);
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
      drawCustomShopFloor();
      drawGridOverlay();
      spawnAmbientStreet();

      let lastArchKey = '';
      let lastFloorKey = '';
      let lastBuildKey = '';

      app.ticker.add((ticker) => {
        const dt = ticker.deltaTime;
        const {
          state: cur,
          pack: curPack,
          isDayAnimating: running,
          livePlayback: pb,
          simSpeed: spd,
          buildTool: tool,
          manualCheckoutEnabled: isManual,
        } = propsRef.current;
        const w = app.screen.width;
        const h = app.screen.height;

        const archKey = `${cur.day}-${running}-${cur.shopLevel}-${cur.reputation.toFixed(1)}-${cur.layout.floorTheme}-${cur.curationQueue.length}-${cur.cityDiversityIndex}-${cur.weather}-${Object.values(cur.equipmentLevels).join(',')}-${w}x${h}`;
        if (archKey !== lastArchKey) {
          lastArchKey = archKey;
          drawStaticArchitecture();
          drawCustomShopFloor();
          drawGridOverlay();
        }

        const floorKey = `${cur.layout.objects.map((o) => `${o.id}@${o.col},${o.row}`).join('|')}-${pb ? Object.values(pb.liveStockByItemId).join(',') : cur.items.map((i) => `${i.shelfSlot}:${i.stock}`).join(',')}-${pb?.pendingCheckoutQueue.length ?? 0}-${isManual}`;
        if (floorKey !== lastFloorKey) {
          lastFloorKey = floorKey;
          drawCustomShopFloor();
          drawGridOverlay();
        }

        const buildKey = `${tool.mode}-${tool.defId ?? ''}-${tool.movingObjectId ?? ''}-${running}`;
        if (buildKey !== lastBuildKey) {
          lastBuildKey = buildKey;
          drawGridOverlay();
        }

        if (!pb && spawnedEventIds.size > 0) {
          spawnedEventIds.clear();
          while (activeShoppers.length > 0) {
            const s = activeShoppers.pop()!;
            walkerLayer.removeChild(s.container);
            s.container.destroy({ children: true });
          }
        }

        if (pb) {
          for (const ev of pb.dispatchedEvents) {
            if (!spawnedEventIds.has(ev.id)) {
              spawnedEventIds.add(ev.id);
              spawnShopperFromEvent(ev);
            }
          }
        }

        for (const aw of ambientWalkers) {
          aw.bobPhase += dt * 0.11;
          aw.x += aw.vx * dt * (running ? 1.1 : 0.7);
          if (aw.x > w + 20) aw.x = -18;
          if (aw.x < -20) aw.x = w + 18;
          aw.container.position.set(aw.x, aw.y + Math.sin(aw.bobPhase) * 1.4);
        }

        const moveSpeed = 2.6 * spd;
        for (let i = activeShoppers.length - 1; i >= 0; i--) {
          const sh = activeShoppers[i];
          sh.bobPhase += dt * 0.2 * spd;

          if (sh.phase === 'waiting_checkout') {
            // Waiting at Checkout Counter for manual click/Space! Auto-completes cleanly if player switches to auto or waits 4.5s.
            const completed = pb?.completedCheckoutIds.includes(sh.eventId);
            sh.timer -= dt;
            if (completed || !isManual || cur.isUnmannedMode || sh.timer <= 0) {
              if (!completed && pb) {
                // Auto-ring if timer expired so queue never jams
                propsRef.current.onClickCheckoutCounter();
              }
              if (sh.event.price) {
                spawnFloatingCash(
                  sh.counterX,
                  sh.counterY - 26,
                  sh.event.price,
                  sh.event.isRegular,
                  Boolean(sh.event.wasAiDriven),
                  Boolean(completed),
                );
              }
              sh.bubble.visible = true;
              sh.phase = 'exiting';
              sh.targetX = sh.doorX;
              sh.targetY = sh.sidewalkY;
            }
          } else if (sh.phase === 'browsing' || sh.phase === 'paying') {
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
                sh.timer = 24;
              } else if (sh.phase === 'to_counter') {
                if (isManual && !cur.isUnmannedMode) {
                  sh.phase = 'waiting_checkout';
                  sh.timer = 220; // ~3.7s friendly window to click/Space!
                  propsRef.current.onCustomerArriveCounter(sh.event);
                } else {
                  sh.phase = 'paying';
                  sh.timer = 16;
                }
              } else {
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

        if (curPack.engineType === 'kitchen' && running && Math.random() < 0.14) {
          const puff = new Graphics();
          puff.circle(0, 0, 5).fill({ color: 0xffffff, alpha: 0.45 });
          puff.position.set(w * 0.65 + Math.random() * 90, doorPos.y + 34);
          fxLayer.addChild(puff);
          fxList.push({ node: puff, vx: (Math.random() - 0.5) * 0.3, vy: -0.75, life: 32, maxLife: 32 });
        }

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
