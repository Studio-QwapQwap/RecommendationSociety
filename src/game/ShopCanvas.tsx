import { useEffect, useRef, useState } from 'react';
import { Application, Container, Graphics, Text, TextStyle } from 'pixi.js';
import type { DayTimelineEvent, GameState, SectorPack } from '../sim/types.ts';
import type { BuildToolSelection, LiveDayPlayback } from '../store/gameStore.ts';
import { FLOOR_THEMES } from '../sim/decor.ts';

export interface ShopCanvasProps {
  state: GameState;
  pack: SectorPack;
  isDayAnimating: boolean;
  livePlayback: LiveDayPlayback | null;
  simSpeed: 1 | 2 | 3;
  buildTool: BuildToolSelection;
  carryingBoxId: string | null;
  modalOpen: boolean;
  onClickFloorTile: (col: number, row: number) => void;
  onOpenOfficePc: () => void;
  onPickupDeliveryBox: () => void;
  onStockCarriedBox: () => void;
  onAutoStockByStaff: () => void;
  onOpenCheckoutRegister: () => void;
  onTriggerConsult: () => void;
  onOpenBusinessDay: () => void;
  onCustomerArriveCounter: (ev: DayTimelineEvent) => void;
  onNearbyPromptChange: (prompt: string | null) => void;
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
  node: Container;
  vy: number;
  life: number;
  maxLife: number;
}

interface ColliderRect {
  x: number;
  y: number;
  w: number;
  h: number;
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

function computeGridMetrics(w: number, h: number, cols: number, rows: number) {
  const isCompact = w < 680;
  const skyH = isCompact ? 92 : Math.max(78, h * 0.15);
  const roadH = Math.max(58, h * 0.13);
  const shopY = skyH + roadH;
  const backWallH = isCompact ? 42 : 52;
  const aisleTopBuffer = 44;
  const floorTop = shopY + 16 + backWallH;
  const gridTop = floorTop + aisleTopBuffer;
  const padX = Math.max(24, w * 0.045);
  const padBottom = 38;
  const gridW = w - padX * 2;
  const gridH = Math.max(160, h - gridTop - padBottom);
  const cellW = gridW / cols;
  const cellH = gridH / rows;
  return {
    w,
    h,
    isCompact,
    skyH,
    roadH,
    shopY,
    backWallH,
    floorTop,
    gridTop,
    padX,
    padBottom,
    cols,
    rows,
    cellW,
    cellH,
  };
}

/**
 * Playable 2D Top-Down Shop Tycoon World (PixiJS v8):
 * - Direct player movement (WASD / Arrow keys / Click-to-move) with AABB furniture collision & Y-sorting
 * - Physical Delivery Boxes outside the entrance -> pick up [E] -> carry to shelf -> stock [E]
 * - Backroom Office PC [E] for wholesale orders, pricing, GenRank history, staff, decor
 * - Interactive Build Mode [B] directly on the 6x3 floor grid (move/place/remove shelves & decor)
 * - In-world Consulting Customer (💬) & Checkout Counter (💳) with [E] or click interaction
 * - Zero Graphics.arc() usage to guarantee clean rendering in PixiJS v8
 */
export function ShopCanvas(props: ShopCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const [hostSize, setHostSize] = useState({ w: 0, h: 0 });
  const propsRef = useRef(props);
  propsRef.current = props;

  useEffect(() => {
    const el = hostRef.current;
    if (!el) return;
    const sync = () => setHostSize({ w: el.clientWidth, h: el.clientHeight });
    sync();
    const sizeRo = new ResizeObserver(sync);
    sizeRo.observe(el);
    return () => sizeRo.disconnect();
  }, []);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    let destroyed = false;
    let initialized = false;
    let ro: ResizeObserver | null = null;
    const app = new Application();

    const ambientWalkers: AmbientWalker[] = [];
    const activeShoppers: ActiveShopper[] = [];
    const spawnedEventIds = new Set<string>();
    const fxList: FloatingFx[] = [];
    const shelfCoords: Array<{ x: number; y: number }> = [];
    const colliders: ColliderRect[] = [];

    const keysDown = new Set<string>();
    const player = {
      x: 340,
      y: 340,
      targetX: null as number | null,
      targetY: null as number | null,
      facing: 1,
      bob: 0,
      initializedPos: false,
    };

    let registerPos = { x: 460, y: 380 };
    let doorPos = { x: 320, y: 200 };
    let officePcPos = { x: 560, y: 235 };
    let deliveryZonePos = { x: 140, y: 235 };
    let consultNpcPos = { x: 320, y: 300 };
    let sidewalkLineY = 165;
    let floorBounds = { minX: 28, maxX: 600, minY: 215, maxY: 460 };

    let activeInteractAction: (() => void) | null = null;
    let lastReportedPrompt: string | null = null;
    let stockerCooldown = 180;

    const onKeyDown = (e: KeyboardEvent) => {
      if (document.activeElement?.tagName === 'INPUT' || document.activeElement?.tagName === 'TEXTAREA') return;
      const code = e.code;
      if (['KeyW', 'KeyA', 'KeyS', 'KeyD', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(code)) {
        if (!propsRef.current.modalOpen) {
          keysDown.add(code);
          player.targetX = null;
          player.targetY = null;
        }
      }
      if (code === 'KeyE' && !propsRef.current.modalOpen && propsRef.current.buildTool.mode === 'none') {
        if (activeInteractAction) {
          e.preventDefault();
          activeInteractAction();
        }
      }
    };

    const onKeyUp = (e: KeyboardEvent) => {
      keysDown.delete(e.code);
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);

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

      ro = new ResizeObserver(() => {
        if (!destroyed && initialized) {
          app.resize();
        }
      });
      ro.observe(host);

      const sceneLayer = new Container();
      const floorClickLayer = new Container();
      const rugLayer = new Container();
      const worldLayer = new Container();
      worldLayer.sortableChildren = true;
      const gridOverlayLayer = new Container();
      const streetWalkerLayer = new Container();
      const fxLayer = new Container();
      const moodLayer = new Graphics();

      app.stage.addChild(
        sceneLayer,
        floorClickLayer,
        rugLayer,
        streetWalkerLayer,
        worldLayer,
        gridOverlayLayer,
        fxLayer,
        moodLayer,
      );

      // Persistent Player Sprite inside Y-sorted worldLayer
      const playerContainer = new Container();
      const playerBody = new Graphics();
      const playerCarryBox = new Container();
      const carryBoxG = new Graphics();
      carryBoxG.roundRect(-11, -9, 22, 16, 3).fill(0xd99b52).stroke({ color: 0x78350f, width: 1.5 });
      carryBoxG.moveTo(-11, -1).lineTo(11, -1).stroke({ color: 0x92400e, width: 1.2 });
      const carryBoxLbl = new Text({
        text: '📦',
        style: new TextStyle({ fontSize: 10, fill: '#ffffff' }),
      });
      carryBoxLbl.anchor.set(0.5, 0.5);
      carryBoxLbl.position.set(0, -1);
      playerCarryBox.addChild(carryBoxG, carryBoxLbl);
      playerCarryBox.position.set(0, -24);
      playerCarryBox.visible = false;

      const playerTag = new Text({
        text: '나 (사장님)',
        style: new TextStyle({
          fontFamily: 'Pretendard, sans-serif',
          fontSize: 9.5,
          fontWeight: '800',
          fill: '#ffffff',
          stroke: { color: '#7c2d12', width: 3 },
        }),
      });
      playerTag.anchor.set(0.5, 0.5);
      playerTag.position.set(0, 22);

      // Draw shopkeeper avatar cleanly (no arc()!)
      playerBody.ellipse(0, 12, 10, 4.5).fill({ color: 0x000000, alpha: 0.22 });
      playerBody.rect(-5, 4, 4, 8).fill(0x292524);
      playerBody.rect(1, 4, 4, 8).fill(0x292524);
      playerBody.roundRect(-9, -8, 18, 15, 5).fill(0xd96b43).stroke({ color: 0x1c1917, width: 1.3 });
      // White apron front
      playerBody.roundRect(-5, -4, 10, 10, 2).fill(0xfffbeb);
      playerBody.circle(0, -15, 8).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.3 });
      playerBody.ellipse(0, -20, 7.5, 3.6).fill(0x451a03);
      playerBody.circle(-2.5, -15, 1.2).fill(0x1c1917);
      playerBody.circle(2.5, -15, 1.2).fill(0x1c1917);

      playerContainer.addChild(playerBody, playerCarryBox, playerTag);
      worldLayer.addChild(playerContainer);

      // Consulting Customer Sprite (shown when livePlayback.consultReady is true)
      const consultContainer = new Container();
      consultContainer.eventMode = 'static';
      consultContainer.cursor = 'pointer';
      consultContainer.visible = false;
      const consultG = new Graphics();
      consultG.ellipse(0, 12, 10, 4.5).fill({ color: 0x000000, alpha: 0.2 });
      consultG.rect(-4, 4, 3.5, 7).fill(0x1e293b);
      consultG.rect(1, 4, 3.5, 7).fill(0x1e293b);
      consultG.roundRect(-8, -7, 16, 14, 5).fill(0x0284c7).stroke({ color: 0x0f172a, width: 1.2 });
      consultG.circle(0, -14, 7.5).fill(0xfde68a).stroke({ color: 0x0f172a, width: 1.2 });
      consultG.ellipse(0, -19, 7, 3.4).fill(0x1e293b);
      const consultBubbleBg = new Graphics();
      consultBubbleBg.roundRect(-64, -50, 128, 22, 10).fill(0x0ea5e9).stroke({ color: 0xffffff, width: 2 });
      const consultBubbleTxt = new Text({
        text: '💬 [E] 상품 문의 있어요!',
        style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '800', fill: '#ffffff' }),
      });
      consultBubbleTxt.anchor.set(0.5, 0.5);
      consultBubbleTxt.position.set(0, -39);
      consultContainer.addChild(consultG, consultBubbleBg, consultBubbleTxt);
      consultContainer.on('pointerdown', (ev) => {
        ev.stopPropagation();
        propsRef.current.onTriggerConsult();
      });
      worldLayer.addChild(consultContainer);

      // Hired Stocker Sprite
      const stockerContainer = new Container();
      stockerContainer.visible = false;
      const stockerG = new Graphics();
      stockerG.ellipse(0, 11, 8, 4).fill({ color: 0x000000, alpha: 0.18 });
      stockerG.roundRect(-7, -6, 14, 13, 4).fill(0x15803d).stroke({ color: 0x1c1917, width: 1 });
      stockerG.circle(0, -13, 6.5).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1 });
      stockerG.ellipse(0, -17.5, 6.5, 3).fill(0x14532d);
      const stockerLbl = new Text({
        text: '👷 진열직원',
        style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 8.5, fontWeight: '800', fill: '#14532d', stroke: { color: '#ffffff', width: 2.5 } }),
      });
      stockerLbl.anchor.set(0.5, 0.5);
      stockerLbl.position.set(0, 19);
      stockerContainer.addChild(stockerG, stockerLbl);
      worldLayer.addChild(stockerContainer);

      // Dynamic furniture container inside worldLayer so shelves/decor can be rebuilt cleanly
      const furnitureNodes: Container[] = [];
      const clearFurnitureNodes = () => {
        for (const n of furnitureNodes) {
          worldLayer.removeChild(n);
          n.destroy({ children: true });
        }
        furnitureNodes.length = 0;
      };

      const spawnFloatingText = (x: number, y: number, text: string, color = '#15803d') => {
        const c = new Container();
        const txt = new Text({
          text,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 13,
            fontWeight: '800',
            fill: color,
            stroke: { color: '#ffffff', width: 3.5 },
          }),
        });
        txt.anchor.set(0.5, 0.5);
        c.addChild(txt);
        c.position.set(x, y);
        fxLayer.addChild(c);
        fxList.push({ node: c, vy: -0.75, life: 56, maxLife: 56 });
      };

      const drawPersonSprite = (archetype: string, isRegular: boolean): Container => {
        const c = new Container();
        const body = new Graphics();
        const color = ARCHETYPE_COLORS[archetype] ?? 0x64748b;
        body.ellipse(0, 12, 9, 4).fill({ color: 0x000000, alpha: 0.18 });
        body.rect(-4, 4, 3, 7).fill(0x292524);
        body.rect(1, 4, 3, 7).fill(0x292524);
        body.roundRect(-7, -6, 14, 13, 5).fill(color).stroke({ color: 0x1c1917, width: 1 });
        body.circle(0, -13, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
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
        const bw = Math.max(54, txt.width + 14);
        const bgG = new Graphics();
        bgG.roundRect(-bw / 2, -10, bw, 20, 8).fill(bg).stroke({ color: 0x1c1917, width: 1 });
        bubble.addChild(bgG, txt);
        bubble.position.set(0, -34);
        return bubble;
      };

      const getGridMetrics = () =>
        computeGridMetrics(
          app.screen.width,
          app.screen.height,
          propsRef.current.state.layout?.cols ?? 6,
          propsRef.current.state.layout?.rows ?? 3,
        );

      const drawDecorGraphic = (g: Graphics, defId: string, cellW: number, cellH: number) => {
        if (defId === 'monstera_plant') {
          g.ellipse(0, 14, 15, 6).fill({ color: 0x000000, alpha: 0.14 });
          g.roundRect(-12, 0, 24, 16, 4).fill(0xb45309).stroke({ color: 0x78350f, width: 1.2 });
          g.circle(-9, -8, 9).fill(0x4d7c0f);
          g.circle(9, -8, 9).fill(0x65a30d);
          g.circle(0, -16, 10).fill(0x3f6212);
        } else if (defId === 'chalk_aboard') {
          g.roundRect(-18, -18, 36, 36, 4).fill(0x7c5832).stroke({ color: 0x1c1917, width: 1.2 });
          g.roundRect(-14, -14, 28, 24, 2).fill(0x1f2937);
          g.rect(-10, -9, 20, 3).fill(0xfef08a);
          g.rect(-10, -2, 14, 3).fill(0xffffff);
        } else if (defId === 'ai_holo_stand') {
          g.ellipse(0, 14, 16, 6).fill({ color: 0x00b8d9, alpha: 0.25 });
          g.roundRect(-10, 4, 20, 12, 3).fill(0x1e293b).stroke({ color: 0x38bdf8, width: 1.2 });
          g.roundRect(-15, -20, 30, 22, 6)
            .fill({ color: 0x00b8d9, alpha: 0.35 })
            .stroke({ color: 0x38bdf8, width: 1.6 });
          g.rect(-9, -13, 18, 3).fill(0xe0f2fe);
          g.rect(-9, -6, 12, 3).fill(0x7dd3fc);
        } else if (defId === 'warm_rug') {
          const rw = Math.min(cellW - 14, 96);
          const rh = Math.min(cellH - 14, 52);
          g.roundRect(-rw / 2, -rh / 2, rw, rh, 10)
            .fill({ color: 0xd96b43, alpha: 0.42 })
            .stroke({ color: 0x9a3412, width: 1.5 });
          g.roundRect(-rw / 2 + 6, -rh / 2 + 6, rw - 12, rh - 12, 6).fill({ color: 0xfef3c7, alpha: 0.55 });
        } else if (defId === 'neon_lamp') {
          g.circle(0, -6, 24).fill({ color: 0xfef08a, alpha: 0.28 });
          g.rect(-2, -8, 4, 24).fill(0x57534e);
          g.ellipse(0, 14, 10, 4).fill(0x44403c);
          g.roundRect(-11, -20, 22, 13, 5).fill(0xfde047).stroke({ color: 0xd97706, width: 1.2 });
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
            const y = m.gridTop + r * m.cellH + 4;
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
              .fill({ color: fillCol, alpha: isSelectedMoving ? 0.5 : 0.3 })
              .stroke({ color: isSelectedMoving ? 0xd97706 : 0x57534e, width: isSelectedMoving ? 2.6 : 1.4 });
            tile.addChild(tg);

            const coordTxt = new Text({
              text: `${c + 1},${r + 1}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '700', fill: '#44403c' }),
            });
            coordTxt.position.set(x + 6, y + 4);
            tile.addChild(coordTxt);

            tile.on('pointerdown', (ev) => {
              ev.stopPropagation();
              // Handled reliably by DOM onClick handler on hostRef (prevents double-firing!)
            });
            gridOverlayLayer.addChild(tile);
          }
        }
      };

      const drawWorldFurniture = () => {
        clearFurnitureNodes();
        rugLayer.removeChildren();
        shelfCoords.length = 0;
        colliders.length = 0;

        const { state: cur, pack: curPack, livePlayback: pb, carryingBoxId: holding } = propsRef.current;
        const m = getGridMetrics();
        const isWarmStyle = cur.layout.floorTheme !== 'cyber_cyan';
        const displayed = cur.items.filter((i) => i.shelfSlot !== 'none');

        // Floor click-to-move catcher
        floorClickLayer.removeChildren();
        const clickArea = new Graphics();
        clickArea.rect(0, m.floorTop, m.w, m.h - m.floorTop).fill({ color: 0xffffff, alpha: 0.001 });
        clickArea.eventMode = 'static';
        clickArea.on('pointerdown', (ev) => {
          if (propsRef.current.buildTool.mode !== 'none' || propsRef.current.modalOpen) return;
          const pos = ev.global;
          player.targetX = Math.max(floorBounds.minX, Math.min(floorBounds.maxX, pos.x));
          player.targetY = Math.max(floorBounds.minY, Math.min(floorBounds.maxY, pos.y));
        });
        floorClickLayer.addChild(clickArea);

        // 1. Delivery Drop Zone (top-left inside/by door)
        deliveryZonePos = { x: m.padX + 64, y: m.floorTop + 22 };
        const delNode = new Container();
        delNode.eventMode = 'static';
        delNode.cursor = 'pointer';
        delNode.zIndex = m.floorTop + 10;
        const dg = new Graphics();
        dg.roundRect(-56, -16, 112, 34, 8)
          .fill({ color: cur.deliveryBoxes.length > 0 ? 0xfef3c7 : 0xe7dfd1, alpha: 0.92 })
          .stroke({ color: cur.deliveryBoxes.length > 0 ? 0xd97706 : 0xa8a29e, width: cur.deliveryBoxes.length > 0 ? 2 : 1.2 });
        // Render physical cardboard boxes!
        const boxCount = Math.min(4, cur.deliveryBoxes.length);
        for (let b = 0; b < boxCount; b++) {
          const bx = -44 + b * 24;
          dg.roundRect(bx, -11, 20, 18, 3).fill(0xd99b52).stroke({ color: 0x78350f, width: 1.3 });
          dg.moveTo(bx, -2).lineTo(bx + 20, -2).stroke({ color: 0x92400e, width: 1 });
        }
        delNode.addChild(dg);
        const delTxt = new Text({
          text:
            cur.deliveryBoxes.length > 0
              ? `📦 배송박스 ${cur.deliveryBoxes.length}개 [E]`
              : '📦 배송 구역 (비어있음)',
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 9.5,
            fontWeight: '800',
            fill: cur.deliveryBoxes.length > 0 ? '#92400e' : '#57534e',
          }),
        });
        delTxt.anchor.set(0.5, 0.5);
        delTxt.position.set(0, 10);
        delNode.addChild(delTxt);
        delNode.position.set(deliveryZonePos.x, deliveryZonePos.y);
        delNode.on('pointerdown', (ev) => {
          ev.stopPropagation();
          if (propsRef.current.buildTool.mode === 'none') {
            propsRef.current.onPickupDeliveryBox();
          }
        });
        worldLayer.addChild(delNode);
        furnitureNodes.push(delNode);

        // 2. Backroom Office PC Desk (top-right inside)
        officePcPos = { x: m.w - m.padX - 66, y: m.floorTop + 22 };
        const pcNode = new Container();
        pcNode.eventMode = 'static';
        pcNode.cursor = 'pointer';
        pcNode.zIndex = m.floorTop + 12;
        const pcg = new Graphics();
        pcg.roundRect(-54, -16, 108, 34, 7).fill(0x7c5832).stroke({ color: 0x1c1917, width: 1.5 });
        pcg.roundRect(-24, -13, 30, 18, 3).fill(0x0f172a).stroke({ color: 0x38bdf8, width: 1.6 });
        pcg.rect(-20, -9, 22, 10).fill(0x0ea5e9);
        pcg.roundRect(12, -10, 26, 14, 3).fill(0xfef3c7).stroke({ color: 0x78350f, width: 1 });
        pcNode.addChild(pcg);
        const pcTxt = new Text({
          text: '💻 사무실 PC [E]',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        pcTxt.anchor.set(0.5, 0.5);
        pcTxt.position.set(0, 11);
        pcNode.addChild(pcTxt);
        pcNode.position.set(officePcPos.x, officePcPos.y);
        pcNode.on('pointerdown', (ev) => {
          ev.stopPropagation();
          if (propsRef.current.buildTool.mode === 'none') {
            propsRef.current.onOpenOfficePc();
          }
        });
        worldLayer.addChild(pcNode);
        furnitureNodes.push(pcNode);

        // 3. Rugs underneath everything
        for (const obj of cur.layout.objects) {
          if (obj.kind === 'decor' && obj.defId === 'warm_rug') {
            const cx = m.padX + (obj.col + 0.5) * m.cellW;
            const cy = m.gridTop + (obj.row + 0.5) * m.cellH;
            const rg = new Graphics();
            drawDecorGraphic(rg, obj.defId, m.cellW, m.cellH);
            rg.position.set(cx, cy);
            rugLayer.addChild(rg);
          }
        }

        // 4. Placed Shelves (with live stock visual & click/E stocking!)
        const sortedShelves = cur.layout.objects
          .filter((o) => o.kind === 'shelf')
          .sort((a, b) => (a.shelfOrder ?? 0) - (b.shelfOrder ?? 0));

        sortedShelves.forEach((obj, idx) => {
          const sx = m.padX + obj.col * m.cellW + 10;
          const sy = m.gridTop + obj.row * m.cellH + 10;
          const shelfW = m.cellW - 20;
          const shelfH = m.cellH - 20;
          const cx = sx + shelfW / 2;
          shelfCoords.push({ x: cx, y: sy + shelfH + 2 });

          // Leave aisle margin around shelf for smooth player walking
          colliders.push({ x: sx + 4, y: sy + 4, w: shelfW - 8, h: shelfH - 12 });

          const item = displayed[idx];
          const liveStock = item ? (pb ? (pb.liveStockByItemId[item.id] ?? item.stock) : item.stock) : 0;
          const isCuration = item ? item.shelfSlot === 'curation' || Boolean(item.isSignatureRecipe) : false;
          const isAiTop = item ? item.aiVisibility >= 0.6 : false;
          const boxColor = BOX_PALETTE[idx % BOX_PALETTE.length];

          const node = new Container();
          node.position.set(sx, sy);
          node.zIndex = sy + shelfH;
          node.eventMode = 'static';
          node.cursor = holding ? 'pointer' : 'default';

          const g = new Graphics();
          g.roundRect(3, 5, shelfW, shelfH, 7).fill({ color: 0x1c1917, alpha: 0.14 });

          if (holding) {
            // Glow border while player is carrying a box!
            g.roundRect(-3, -3, shelfW + 6, shelfH + 6, 9)
              .fill({ color: 0x22c55e, alpha: 0.22 })
              .stroke({ color: 0x16a34a, width: 2.2 });
          }

          if (curPack.engineType === 'space') {
            g.roundRect(0, 0, shelfW, shelfH, 8)
              .fill(0xfdf8f0)
              .stroke({ color: isAiTop ? 0x0284c7 : 0x8c6239, width: 1.6 });
            const seats = Math.max(2, Math.min(3, Math.floor(shelfW / 44)));
            const seatW = (shelfW - 16) / seats;
            for (let b = 0; b < seats; b++) {
              const bx = 6 + b * (seatW + 2);
              g.roundRect(bx, 10, seatW - 4, 20, 4).fill(0xd6b892).stroke({ color: 0x785532, width: 1 });
              g.circle(bx + seatW / 2 - 2, 14, 3.5).fill(0xfef08a).stroke({ color: 0xd97706, width: 0.8 });
              g.roundRect(bx + 5, 33, seatW - 14, 9, 3).fill(isAiTop ? 0x38bdf8 : 0x5f7a61);
            }
          } else if (curPack.engineType === 'kitchen') {
            g.roundRect(0, 14, shelfW, shelfH - 14, 6)
              .fill(isWarmStyle ? 0x8c6239 : 0x475569)
              .stroke({ color: 0x1c1917, width: 1.3 });
            g.roundRect(4, 4, shelfW - 8, Math.max(26, shelfH - 34), 5)
              .fill(0xfffbeb)
              .stroke({ color: isAiTop ? 0x00b8d9 : 0xd97706, width: 1.5 });
            const shownUnits = Math.min(8, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const ux = 14 + (u % 4) * ((shelfW - 28) / 3.4);
              const uy = 12 + Math.floor(u / 4) * 12;
              g.ellipse(ux, uy + 2.5, 7.5, 3.5).fill(0xf5f5f4).stroke({ color: 0xa8a29e, width: 0.7 });
              g.circle(ux, uy, 4.5).fill(boxColor).stroke({ color: 0x451a03, width: 0.7 });
            }
          } else {
            g.roundRect(0, 0, shelfW, shelfH, 6)
              .fill(isWarmStyle ? 0x9c6f44 : 0x64748b)
              .stroke({ color: 0x1c1917, width: 1.3 });
            g.rect(5, shelfH * 0.34, shelfW - 10, 4).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);
            g.rect(5, shelfH * 0.62, shelfW - 10, 4).fill(isWarmStyle ? 0xd6b892 : 0xcbd5e1);
            const shownUnits = Math.min(10, liveStock);
            for (let u = 0; u < shownUnits; u++) {
              const rIdx = Math.floor(u / 5);
              const cIdx = u % 5;
              const bw = Math.max(8, (shelfW - 30) / 5);
              const bx = 8 + cIdx * ((shelfW - 18) / 5);
              const by = rIdx === 0 ? shelfH * 0.34 - 12 : shelfH * 0.62 - 12;
              g.roundRect(bx, by, bw, 11, 2)
                .fill(cIdx % 2 === 0 ? boxColor : 0xfbbf24)
                .stroke({ color: 0x1c1917, width: 0.8 });
            }
          }

          node.addChild(g);

          if (item && isAiTop) {
            const bg = new Graphics();
            bg.roundRect(shelfW - 42, -7, 40, 15, 6).fill(0x0284c7).stroke({ color: 0x7dd3fc, width: 1 });
            const aiTag = new Text({
              text: `AI ${Math.round(item.aiVisibility * 100)}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 8.5, fontWeight: '800', fill: '#ffffff' }),
            });
            aiTag.position.set(shelfW - 38, -5);
            node.addChild(bg, aiTag);
          } else if (item && isCuration) {
            const bg = new Graphics();
            bg.roundRect(shelfW - 42, -7, 40, 15, 4).fill(0xfef08a).stroke({ color: 0xd97706, width: 1 });
            const curTag = new Text({
              text: '✍추천',
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 8.5, fontWeight: '800', fill: '#92400e' }),
            });
            curTag.position.set(shelfW - 38, -5);
            node.addChild(bg, curTag);
          }

          const strip = new Graphics();
          strip.roundRect(4, shelfH - 16, shelfW - 8, 14, 4).fill({ color: 0x1c1917, alpha: 0.86 });
          const labelStr = !item
            ? '빈 매대 (진열 가능)'
            : curPack.engineType === 'space'
              ? `${item.nameKo.slice(0, 7)} ₩${(item.playerPrice / 1000).toFixed(0)}k`
              : liveStock <= 0
                ? `${item.nameKo.slice(0, 7)} 품절!`
                : `${item.nameKo.slice(0, 7)} (${liveStock}개)`;
          const tagTxt = new Text({
            text: labelStr,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 9,
              fontWeight: '700',
              fill: !item ? '#a8a29e' : liveStock <= 0 && curPack.engineType !== 'space' ? '#fca5a5' : '#fef3c7',
            }),
          });
          tagTxt.position.set(7, shelfH - 14);
          node.addChild(strip, tagTxt);

          node.on('pointerdown', (ev) => {
            if (propsRef.current.buildTool.mode !== 'none') return;
            ev.stopPropagation();
            if (propsRef.current.carryingBoxId) {
              propsRef.current.onStockCarriedBox();
              spawnFloatingText(cx, sy, '📦 +진열 완료!', '#15803d');
            } else {
              player.targetX = cx;
              player.targetY = sy + shelfH + 14;
            }
          });

          worldLayer.addChild(node);
          furnitureNodes.push(node);
        });

        // 5. Other Decor objects
        for (const obj of cur.layout.objects) {
          if (obj.kind === 'decor' && obj.defId !== 'warm_rug') {
            const cx = m.padX + (obj.col + 0.5) * m.cellW;
            const cy = m.gridTop + (obj.row + 0.5) * m.cellH;
            const dn = new Container();
            const dg2 = new Graphics();
            drawDecorGraphic(dg2, obj.defId, m.cellW, m.cellH);
            dn.addChild(dg2);
            dn.position.set(cx, cy);
            dn.zIndex = cy + 14;
            worldLayer.addChild(dn);
            furnitureNodes.push(dn);
          }
        }

        // 6. Placed Checkout Counter + Cashier (if hired) + Interactive Register Prompt
        const counterObj = cur.layout.objects.find((o) => o.kind === 'counter') ?? { col: 5, row: 2 };
        const counterX = m.padX + counterObj.col * m.cellW + 8;
        const counterY = m.gridTop + counterObj.row * m.cellH + 14;
        const counterW = m.cellW - 16;
        const counterH = Math.max(44, m.cellH - 26);
        registerPos = { x: counterX + counterW * 0.5, y: counterY - 12 };
        colliders.push({ x: counterX + 4, y: counterY + 4, w: counterW - 8, h: counterH - 8 });

        const cNode = new Container();
        cNode.position.set(counterX, counterY);
        cNode.zIndex = counterY + counterH;
        cNode.eventMode = 'static';
        cNode.cursor = 'pointer';

        const cg = new Graphics();
        cg.roundRect(4, 6, counterW, counterH, 8).fill({ color: 0x1c1917, alpha: 0.16 });
        cg.roundRect(0, 0, counterW, counterH, 8)
          .fill(isWarmStyle ? 0x7c5832 : 0x334155)
          .stroke({ color: 0x1c1917, width: 1.5 });
        cg.roundRect(-3, -4, counterW + 6, 14, 5)
          .fill(isWarmStyle ? 0xc29563 : 0x94a3b8)
          .stroke({ color: 0x1c1917, width: 1.2 });
        // POS Monitor
        cg.roundRect(10, -12, 24, 15, 3).fill(0x1e293b).stroke({ color: 0x38bdf8, width: 1.2 });
        cg.rect(13, -9, 18, 8).fill(0x38bdf8);

        // Hired Cashier behind counter
        const cashier = cur.staff.find((s) => s.role === 'cashier');
        if (cashier) {
          const cx = counterW * 0.65;
          const cy = 16;
          cg.roundRect(cx - 7, cy - 2, 14, 12, 4).fill(0x0284c7).stroke({ color: 0x1c1917, width: 1 });
          cg.circle(cx, cy - 9, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
          cg.ellipse(cx, cy - 13.5, 6.5, 3).fill(0x1e293b);
        }
        cNode.addChild(cg);

        const regLbl = new Text({
          text: cur.isUnmannedMode
            ? '🤖 무인 POS'
            : cashier
              ? `🧑‍💼 ${cashier.name} · 계산대`
              : '💳 계산대 [E]',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        regLbl.position.set(8, counterH - 15);
        cNode.addChild(regLbl);

        const waitingCount = pb?.pendingCheckoutQueue.length ?? 0;
        if (waitingCount > 0 && !cur.isUnmannedMode) {
          const badge = new Graphics();
          badge.roundRect(counterW / 2 - 66, -34, 132, 26, 13).fill(0x16a34a).stroke({ color: 0xffffff, width: 2.2 });
          const bt = new Text({
            text: `💳 바코드 계산! (${waitingCount}명)`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10.5, fontWeight: '800', fill: '#ffffff' }),
          });
          bt.anchor.set(0.5, 0.5);
          bt.position.set(counterW / 2, -21);
          cNode.addChild(badge, bt);
        }

        cNode.on('pointerdown', (ev) => {
          if (propsRef.current.buildTool.mode !== 'none') return;
          ev.stopPropagation();
          if ((propsRef.current.livePlayback?.pendingCheckoutQueue.length ?? 0) > 0) {
            propsRef.current.onOpenCheckoutRegister();
          } else {
            player.targetX = registerPos.x;
            player.targetY = registerPos.y - 6;
          }
        });

        worldLayer.addChild(cNode);
        furnitureNodes.push(cNode);
      };

      const drawStaticArchitecture = () => {
        sceneLayer.removeChildren();
        const { state: cur, pack: curPack, isDayAnimating: running } = propsRef.current;
        const m = getGridMetrics();
        const g = new Graphics();
        sceneLayer.addChild(g);

        const theme = FLOOR_THEMES.find((t) => t.id === cur.layout.floorTheme) ?? FLOOR_THEMES[0];
        const roadY = m.skyH;
        const doorW = Math.min(108, m.w * 0.16);
        const doorX = (m.w - doorW) / 2;
        doorPos = { x: m.w / 2, y: m.floorTop + 8 };
        sidewalkLineY = roadY + m.roadH * 0.7;
        floorBounds = {
          minX: m.padX + 8,
          maxX: m.w - m.padX - 8,
          minY: m.floorTop + 18,
          maxY: m.h - 24,
        };
        consultNpcPos = { x: m.w * 0.5, y: m.gridTop + m.cellH * 0.45 };

        if (!player.initializedPos) {
          player.x = m.w * 0.5;
          player.y = m.floorTop + 26;
          player.initializedPos = true;
        }

        // 1. Sky
        const skyColor =
          cur.weather === 'rainy' ? 0xdbe4ee : cur.weather === 'hype_storm' ? 0xdaf4f9 : 0xf6efe2;
        g.rect(0, 0, m.w, m.skyH).fill(skyColor);
        g.ellipse(m.w * 0.18, 20, 44, 10).fill({ color: 0xffffff, alpha: 0.5 });
        g.ellipse(m.w * 0.82, 24, 50, 11).fill({ color: 0xffffff, alpha: 0.45 });

        // 2. Neighborhood Buildings & GenRank Live/Historical Billboard
        const isHomogenized = cur.cityDiversityIndex < 42;
        const blockW = m.isCompact ? Math.floor((m.w - 36) / 2) : Math.min(196, m.w * 0.22);
        const bldgH = m.isCompact ? 42 : 54;
        const bldgTop = m.skyH - bldgH;

        g.roundRect(12, bldgTop, blockW, bldgH, 6)
          .fill(isHomogenized ? 0xe2e8f0 : 0xf6dccb)
          .stroke({ color: 0x334155, width: 1.5 });
        g.rect(12, bldgTop, blockW, 14).fill(isHomogenized ? 0x00b8d9 : 0xd96b43);
        const leftSign = new Text({
          text: isHomogenized ? 'ALGO CHAIN #12' : '골목 작은 공방',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#ffffff' }),
        });
        leftSign.position.set(18, bldgTop + 1);
        sceneLayer.addChild(leftSign);

        const boardW = m.isCompact ? m.w - 24 : Math.min(390, m.w * 0.44);
        const boardH = m.isCompact ? 38 : 48;
        const boardX = (m.w - boardW) / 2;
        const boardY = m.isCompact ? 4 : Math.max(6, m.skyH - 60);
        g.roundRect(boardX, boardY, boardW, boardH, 8)
          .fill(0x0f172a)
          .stroke({ color: 0x00b8d9, width: 2 });
        const topItem = [...cur.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
        const snap = cur.marketSnapshots[curPack.genrankPrimaryKey];
        const b1 = new Text({
          text: `📡 GenRank (${cur.activeEditionWeek} · ${snap?.status === 'LIVE' ? 'LIVE' : 'TEST'}) · Day ${cur.day} 트렌드 고정`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '700', fill: '#38bdf8' }),
        });
        b1.position.set(boardX + 10, boardY + 5);
        const b2Txt = topItem
          ? `#1 ${topItem.nameKo} (AI ${Math.round(topItem.aiVisibility * 100)}%)`
          : curPack.nameKo;
        const b2 = new Text({
          text: b2Txt,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11.5, fontWeight: '800', fill: '#f8fafc' }),
        });
        b2.position.set(boardX + 10, boardY + 23);
        sceneLayer.addChild(b1, b2);

        const rightX = m.w - blockW - 12;
        g.roundRect(rightX, bldgTop, blockW, bldgH, 6).fill(0xe0f2fe).stroke({ color: 0x0284c7, width: 1.6 });
        g.rect(rightX, bldgTop, blockW, 14).fill(0x0284c7);
        const rivalLabel = new Text({
          text: `⚡ ${cur.rival.nameKo}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#ffffff' }),
        });
        rivalLabel.position.set(rightX + 8, bldgTop + 1);
        sceneLayer.addChild(rivalLabel);

        // 3. Road & Sidewalk
        g.rect(0, roadY, m.w, m.roadH * 0.44).fill(0xd6d3cd);
        for (let sx = 12; sx < m.w; sx += 36) g.rect(sx, roadY + m.roadH * 0.2, 18, 3).fill(0xf5f5f4);
        g.rect(0, roadY + m.roadH * 0.44, m.w, m.roadH * 0.56).fill(0xe7dfd1);

        // 4. Storefront Awning & Interactive Door Sign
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
          g.rect(sx, m.shopY, Math.min(stripeW, m.w - sx), 13).fill(col);
        }
        g.rect(0, m.shopY + 13, doorX, 3).fill(0x44403c);
        g.rect(doorX + doorW, m.shopY + 13, m.w - (doorX + doorW), 3).fill(0x44403c);

        const doorBtn = new Container();
        doorBtn.eventMode = 'static';
        doorBtn.cursor = 'pointer';
        const dbg = new Graphics();
        dbg.roundRect(doorX + 4, m.shopY - 2, doorW - 8, 19, 5)
          .fill(running ? 0x16a34a : 0xd97706)
          .stroke({ color: 0xffffff, width: 1.5 });
        const doorTxt = new Text({
          text: running ? '🟢 OPEN' : '☀️ [E] 개점하기',
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9.5, fontWeight: '800', fill: '#ffffff' }),
        });
        doorTxt.anchor.set(0.5, 0.5);
        doorTxt.position.set(m.w / 2, m.shopY + 7.5);
        doorBtn.addChild(dbg, doorTxt);
        doorBtn.on('pointerdown', (ev) => {
          ev.stopPropagation();
          if (!propsRef.current.isDayAnimating) propsRef.current.onOpenBusinessDay();
        });
        sceneLayer.addChild(doorBtn);

        const signW = Math.min(250, m.w * 0.5);
        g.roundRect((m.w - signW) / 2, m.shopY - 25, signW, 21, 6)
          .fill(cur.startupType === 'franchise' ? 0x0369a1 : 0x5c3d2e)
          .stroke({ color: cur.startupType === 'franchise' ? 0x38bdf8 : 0xfbbf24, width: 1.6 });
        const shopTitle = new Text({
          text: `${cur.shopName}  Lv.${cur.shopLevel}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '800', fill: '#ffffff' }),
        });
        shopTitle.anchor.set(0.5, 0.5);
        shopTitle.position.set(m.w / 2, m.shopY - 14.5);
        sceneLayer.addChild(shopTitle);

        // 5. Interior Back Wall + Menu Board + Wall Equipment
        const wallY = m.shopY + 16;
        g.rect(0, wallY, m.w, m.backWallH).fill(theme.wallColor);
        g.rect(0, wallY + m.backWallH - 5, m.w, 5).fill(0x8c6239);

        const menuW = Math.min(185, m.w * 0.28);
        g.roundRect(22, wallY + 7, menuW, m.backWallH - 16, 4)
          .fill(0x1f2937)
          .stroke({ color: 0xb45309, width: 2 });
        const menuTxt = new Text({
          text: `${curPack.nameKo} · ★${cur.reputation.toFixed(1)}`,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#fef3c7' }),
        });
        menuTxt.position.set(30, wallY + (m.backWallH - 16) / 2);
        sceneLayer.addChild(menuTxt);

        const eqStartX = m.w - (m.isCompact ? 175 : 320);
        const eqSlotW = m.isCompact ? 54 : 98;
        curPack.equipments.forEach((eq, i) => {
          const lvl = cur.equipmentLevels[eq.id] ?? 1;
          const ex = eqStartX + i * (eqSlotW + 6);
          if (ex > 22 + menuW + 10) {
            g.roundRect(ex, wallY + 7, eqSlotW, m.backWallH - 15, 4)
              .fill(lvl >= 3 ? 0xfef3c7 : lvl === 2 ? 0xe0f2fe : 0xf5f5f4)
              .stroke({ color: lvl >= 2 ? 0xd97706 : 0x78716c, width: 1.3 });
            const elbl = new Text({
              text: m.isCompact ? `Lv.${lvl}` : `${eq.nameKo.slice(0, 6)} Lv.${lvl}`,
              style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 9, fontWeight: '700', fill: '#1c1917' }),
            });
            elbl.position.set(ex + 5, wallY + (m.backWallH - 14) / 2);
            sceneLayer.addChild(elbl);
          }
        });

        // 6. Custom Theme Interior Floor + Entrance Welcome Mat
        g.rect(0, m.floorTop, m.w, m.h - m.floorTop).fill(theme.floorColor);
        const plankH = 26;
        for (let ty = m.floorTop; ty < m.h; ty += plankH) {
          g.moveTo(0, ty).lineTo(m.w, ty).stroke({ color: theme.plankColor, width: 1 });
        }
        for (let tx = 0; tx < m.w; tx += 72) {
          g.moveTo(tx, m.floorTop).lineTo(tx, m.h).stroke({ color: theme.plankColor, width: 0.7, alpha: 0.6 });
        }
        g.roundRect(m.w / 2 - 42, m.floorTop + 2, 84, 18, 4)
          .fill(0x8c6239)
          .stroke({ color: 0xfef3c7, width: 1 });
      };

      const spawnAmbientStreet = () => {
        streetWalkerLayer.removeChildren();
        ambientWalkers.length = 0;
        const w = app.screen.width;
        const cur = propsRef.current.state;

        cur.citizens.slice(0, 7).forEach((cit, idx) => {
          const c = drawPersonSprite(cit.archetype, cit.isRegular);
          const startX = (idx / 7) * w;
          const y = sidewalkLineY + (idx % 2) * 7 - 3;
          c.position.set(startX, y);
          streetWalkerLayer.addChild(c);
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
        if (ev.kind === 'pass_ignored') {
          streetWalkerLayer.addChild(c);
        } else {
          c.zIndex = sidewalkLineY;
          worldLayer.addChild(c);
        }

        activeShoppers.push({
          eventId: ev.id,
          container: c,
          bubble,
          carriedBox,
          phase: ev.kind === 'pass_ignored' ? 'pass_by' : 'entering',
          x: startX,
          y: sidewalkLineY,
          targetX: ev.kind === 'pass_ignored' ? (fromLeft ? w + 30 : -30) : doorPos.x,
          targetY: ev.kind === 'pass_ignored' ? sidewalkLineY : doorPos.y + 12,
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

      const collidesWithFurniture = (nx: number, ny: number): boolean => {
        const pr = 9;
        for (const r of colliders) {
          if (nx + pr > r.x && nx - pr < r.x + r.w && ny + pr > r.y && ny - pr < r.y + r.h) {
            return true;
          }
        }
        return false;
      };

      drawStaticArchitecture();
      drawWorldFurniture();
      drawGridOverlay();
      spawnAmbientStreet();

      let lastArchKey = '';
      let lastFurnKey = '';
      let lastBuildKey = '';
      let stockerPhase = 0;

      app.ticker.add((ticker) => {
        const dt = ticker.deltaTime;
        const {
          state: cur,
          isDayAnimating: running,
          livePlayback: pb,
          simSpeed: spd,
          buildTool: tool,
          carryingBoxId: holding,
          modalOpen,
        } = propsRef.current;
        const w = app.screen.width;
        const h = app.screen.height;

        const archKey = `${cur.day}-${cur.activeEditionWeek}-${running}-${cur.shopLevel}-${cur.reputation.toFixed(1)}-${cur.layout.floorTheme}-${cur.cityDiversityIndex}-${cur.weather}-${Object.values(cur.equipmentLevels).join(',')}-${cur.items.map((i) => Math.round(i.aiVisibility * 100)).join(',')}-${w}x${h}`;
        if (archKey !== lastArchKey) {
          lastArchKey = archKey;
          drawStaticArchitecture();
          drawWorldFurniture();
          drawGridOverlay();
        }

        const stockSig = pb
          ? Object.values(pb.liveStockByItemId).join(',') + `|q${pb.pendingCheckoutQueue.length}`
          : cur.items.map((i) => `${i.stock}:${i.shelfSlot}:${i.playerPrice}`).join(',');
        const layoutSig = cur.layout.objects.map((o) => `${o.id}@${o.col},${o.row}`).join('|');
        const furnKey = `${stockSig}|${layoutSig}|boxes${cur.deliveryBoxes.length}|hold:${holding ?? ''}|staff:${cur.staff.length}`;
        if (furnKey !== lastFurnKey) {
          lastFurnKey = furnKey;
          drawWorldFurniture();
        }

        const buildKey = `${running}-${tool.mode}-${tool.defId ?? ''}-${tool.movingObjectId ?? ''}-${layoutSig}`;
        if (buildKey !== lastBuildKey) {
          lastBuildKey = buildKey;
          drawGridOverlay();
        }

        // Player Movement (WASD / Arrows + Click-to-Move)
        let dx = 0;
        let dy = 0;
        if (!modalOpen && tool.mode === 'none') {
          if (keysDown.has('KeyW') || keysDown.has('ArrowUp')) dy -= 1;
          if (keysDown.has('KeyS') || keysDown.has('ArrowDown')) dy += 1;
          if (keysDown.has('KeyA') || keysDown.has('ArrowLeft')) dx -= 1;
          if (keysDown.has('KeyD') || keysDown.has('ArrowRight')) dx += 1;

          if (dx === 0 && dy === 0 && player.targetX !== null && player.targetY !== null) {
            const tx = player.targetX - player.x;
            const ty = player.targetY - player.y;
            const dist = Math.hypot(tx, ty);
            if (dist > 6) {
              dx = tx / dist;
              dy = ty / dist;
            } else {
              player.targetX = null;
              player.targetY = null;
            }
          } else if (dx !== 0 || dy !== 0) {
            const len = Math.hypot(dx, dy);
            dx /= len;
            dy /= len;
          }
        }

        const speed = 3.1 * dt;
        if (dx !== 0 || dy !== 0) {
          if (dx !== 0) player.facing = dx > 0 ? 1 : -1;
          const tryX = Math.max(floorBounds.minX, Math.min(floorBounds.maxX, player.x + dx * speed));
          if (!collidesWithFurniture(tryX, player.y)) player.x = tryX;
          const tryY = Math.max(floorBounds.minY, Math.min(floorBounds.maxY, player.y + dy * speed));
          if (!collidesWithFurniture(player.x, tryY)) player.y = tryY;
          player.bob += 0.24 * dt;
        }

        playerCarryBox.visible = Boolean(holding);
        playerContainer.position.set(player.x, player.y + (dx !== 0 || dy !== 0 ? Math.sin(player.bob) * 2.2 : 0));
        playerContainer.zIndex = player.y + 8;

        // Consulting Customer visibility
        const showConsult = Boolean(pb && pb.consultReady && !cur.isUnmannedMode);
        consultContainer.visible = showConsult;
        if (showConsult) {
          consultContainer.position.set(consultNpcPos.x, consultNpcPos.y + Math.sin(Date.now() / 220) * 2);
          consultContainer.zIndex = consultNpcPos.y + 8;
        }

        // Hired Stocker NPC animation & auto-stocking
        const hasStocker = cur.staff.some((s) => s.role === 'stocker');
        stockerContainer.visible = hasStocker;
        if (hasStocker) {
          stockerPhase += 0.02 * dt;
          const sx = deliveryZonePos.x + 28 + Math.sin(stockerPhase) * 44;
          const sy = deliveryZonePos.y + 28 + Math.cos(stockerPhase * 0.7) * 18;
          stockerContainer.position.set(sx, sy);
          stockerContainer.zIndex = sy + 6;
          if (!running && cur.deliveryBoxes.length > 0 && !holding) {
            stockerCooldown -= dt;
            if (stockerCooldown <= 0) {
              stockerCooldown = 160;
              propsRef.current.onAutoStockByStaff();
              spawnFloatingText(sx, sy - 16, '👷 자동 입고!', '#15803d');
            }
          }
        }

        // Determine nearest contextual [E] interaction!
        let nextPrompt: string | null = null;
        let nextAction: (() => void) | null = null;
        if (!modalOpen && tool.mode === 'none') {
          const distTo = (pt: { x: number; y: number }) => Math.hypot(player.x - pt.x, player.y - pt.y);

          if (showConsult && distTo(consultNpcPos) < 76) {
            nextPrompt = '[E] 💬 손님 상담하기 (상품 추천 대화)';
            nextAction = () => propsRef.current.onTriggerConsult();
          } else if (pb && pb.pendingCheckoutQueue.length > 0 && !cur.isUnmannedMode && distTo(registerPos) < 92) {
            nextPrompt = `[E] 💳 바코드 계산대 열기 (${pb.pendingCheckoutQueue.length}명 대기)`;
            nextAction = () => propsRef.current.onOpenCheckoutRegister();
          } else if (holding) {
            const nearShelf = shelfCoords.find((sc) => distTo(sc) < 88);
            if (nearShelf) {
              nextPrompt = '[E] 📦 들고 있는 박스 선반에 진열하기';
              nextAction = () => {
                propsRef.current.onStockCarriedBox();
                spawnFloatingText(nearShelf.x, nearShelf.y - 24, '📦 +진열 완료!', '#15803d');
              };
            } else {
              nextPrompt = '📦 박스를 들고 있습니다 — 선반 근처로 이동해 [E]를 누르세요!';
              nextAction = null;
            }
          } else if (!running && cur.deliveryBoxes.length > 0 && distTo(deliveryZonePos) < 86) {
            nextPrompt = `[E] 📦 배송 박스 들기 (${cur.deliveryBoxes.length}개 대기)`;
            nextAction = () => propsRef.current.onPickupDeliveryBox();
          } else if (!running && distTo(officePcPos) < 86) {
            nextPrompt = '[E] 💻 사무실 PC 열기 (발주·가격·시장·직원)';
            nextAction = () => propsRef.current.onOpenOfficePc();
          } else if (!running && distTo(doorPos) < 72) {
            nextPrompt = '[E] ☀️ 가게 문 열고 영업 시작!';
            nextAction = () => propsRef.current.onOpenBusinessDay();
          }
        }

        activeInteractAction = nextAction;
        if (nextPrompt !== lastReportedPrompt) {
          lastReportedPrompt = nextPrompt;
          propsRef.current.onNearbyPromptChange(nextPrompt);
        }

        // Ambient sidewalk pedestrians
        for (const aw of ambientWalkers) {
          aw.x += aw.vx * dt * (running ? 1.15 : 0.75);
          aw.bobPhase += 0.12 * dt;
          if (aw.x > w + 24) aw.x = -20;
          if (aw.x < -24) aw.x = w + 20;
          aw.container.position.set(aw.x, aw.y + Math.sin(aw.bobPhase) * 1.4);
        }

        // Reset active shoppers when playback stops
        if (!pb) {
          if (activeShoppers.length > 0) {
            for (const sp of activeShoppers) {
              sp.container.parent?.removeChild(sp.container);
              sp.container.destroy({ children: true });
            }
            activeShoppers.length = 0;
            spawnedEventIds.clear();
          }
        } else {
          // Spawn new shoppers from live playback timeline
          for (const ev of pb.dispatchedEvents) {
            if (!spawnedEventIds.has(ev.id)) {
              spawnedEventIds.add(ev.id);
              spawnShopperFromEvent(ev);
            }
          }

          const hasCashier = cur.staff.some((s) => s.role === 'cashier') || cur.isUnmannedMode;
          const moveSpeed = 3.5 * spd * dt;

          for (let i = activeShoppers.length - 1; i >= 0; i--) {
            const sp = activeShoppers[i];
            sp.bobPhase += 0.2 * dt;

            if (sp.phase === 'browsing') {
              sp.timer -= dt * spd;
              if (sp.timer <= 0) {
                if (sp.event.kind === 'buy') {
                  sp.carriedBox.visible = true;
                  sp.phase = 'to_counter';
                  sp.targetX = registerPos.x + (i % 3 - 1) * 16;
                  sp.targetY = registerPos.y;
                } else {
                  sp.bubble.visible = true;
                  sp.phase = 'exiting';
                  sp.targetX = sp.doorX;
                  sp.targetY = sp.sidewalkY;
                }
              }
            } else if (sp.phase === 'waiting_checkout') {
              if (pb.completedCheckoutIds.includes(sp.eventId)) {
                sp.phase = 'paying';
                sp.timer = 14;
                sp.bubble.visible = true;
                spawnFloatingText(
                  sp.x,
                  sp.y - 26,
                  `💳 +₩${(sp.event.price ?? 0).toLocaleString()}`,
                  '#15803d',
                );
              }
            } else if (sp.phase === 'paying') {
              sp.timer -= dt * spd;
              if (sp.timer <= 0) {
                sp.phase = 'exiting';
                sp.targetX = sp.doorX;
                sp.targetY = sp.sidewalkY;
              }
            } else {
              const sdx = sp.targetX - sp.x;
              const sdy = sp.targetY - sp.y;
              const dist = Math.hypot(sdx, sdy);
              if (dist <= moveSpeed + 2) {
                sp.x = sp.targetX;
                sp.y = sp.targetY;
                if (sp.phase === 'entering') {
                  sp.phase = 'to_shelf';
                  sp.targetX = sp.shelfX;
                  sp.targetY = sp.shelfY;
                } else if (sp.phase === 'to_shelf') {
                  sp.phase = 'browsing';
                  sp.timer = 16;
                } else if (sp.phase === 'to_counter') {
                  if (!hasCashier) {
                    sp.phase = 'waiting_checkout';
                    propsRef.current.onCustomerArriveCounter(sp.event);
                  } else {
                    sp.phase = 'paying';
                    sp.timer = 18;
                    sp.bubble.visible = true;
                    spawnFloatingText(
                      sp.x,
                      sp.y - 26,
                      `+₩${(sp.event.price ?? 0).toLocaleString()}`,
                      sp.event.isRegular ? '#b45309' : '#0284c7',
                    );
                  }
                } else if (sp.phase === 'exiting') {
                  if (Math.abs(sp.y - sp.sidewalkY) < 6 && Math.abs(sp.x - sp.doorX) < 10) {
                    sp.targetX = sp.x < w / 2 ? -30 : w + 30;
                    sp.targetY = sp.sidewalkY;
                  } else {
                    sp.container.parent?.removeChild(sp.container);
                    sp.container.destroy({ children: true });
                    activeShoppers.splice(i, 1);
                    continue;
                  }
                } else if (sp.phase === 'pass_by') {
                  sp.container.parent?.removeChild(sp.container);
                  sp.container.destroy({ children: true });
                  activeShoppers.splice(i, 1);
                  continue;
                }
              } else {
                sp.x += (sdx / dist) * moveSpeed;
                sp.y += (sdy / dist) * moveSpeed;
              }
            }

            sp.container.position.set(
              sp.x,
              sp.y + (sp.phase === 'browsing' || sp.phase === 'waiting_checkout' ? 0 : Math.sin(sp.bobPhase) * 1.8),
            );
            sp.container.zIndex = sp.y + 6;
          }
        }

        // Floating FX
        for (let i = fxList.length - 1; i >= 0; i--) {
          const fx = fxList[i];
          fx.life -= dt;
          fx.node.y += fx.vy * dt;
          fx.node.alpha = Math.max(0, fx.life / fx.maxLife);
          if (fx.life <= 0) {
            fxLayer.removeChild(fx.node);
            fx.node.destroy({ children: true });
            fxList.splice(i, 1);
          }
        }

        // Warm Sunset / Evening Lighting Overlay (09:00 -> 21:00)
        moodLayer.clear();
        if (pb && pb.clockHour >= 17.0) {
          const t = Math.min(1, (pb.clockHour - 17.0) / 4.2);
          const col = pb.clockHour >= 19.5 ? 0x1e293b : 0xf59e0b;
          moodLayer.rect(0, 0, w, h).fill({ color: col, alpha: t * (pb.clockHour >= 19.5 ? 0.18 : 0.11) });
        }
      });
    };

    void init();

    return () => {
      destroyed = true;
      ro?.disconnect();
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      if (initialized) {
        try {
          app.destroy(true, { children: true });
        } catch {
          // Ignore teardown errors
        }
      }
    };
  }, []);

  const { buildTool, isDayAnimating, state, onClickFloorTile } = props;
  const showBuildOverlay = !isDayAnimating && buildTool.mode !== 'none' && hostSize.w > 0 && hostSize.h > 0;
  const cols = state.layout?.cols ?? 6;
  const rows = state.layout?.rows ?? 3;
  const buildMetrics = showBuildOverlay ? computeGridMetrics(hostSize.w, hostSize.h, cols, rows) : null;

  return (
    <div className="shop-canvas-host">
      <div ref={hostRef} style={{ width: '100%', height: '100%' }} />
      {buildMetrics && (
        <div className="build-grid-overlay" aria-label="매장 바닥 인테리어 배치 격자">
          {Array.from({ length: rows }).map((_, r) =>
            Array.from({ length: cols }).map((__, c) => {
              const occupied = state.layout.objects.find((o) => o.col === c && o.row === r);
              const isSelected = Boolean(buildTool.movingObjectId && occupied?.id === buildTool.movingObjectId);
              const isTargetable =
                !occupied && (buildTool.mode === 'place' || (buildTool.mode === 'move' && Boolean(buildTool.movingObjectId)));
              const isRemovable = buildTool.mode === 'remove' && Boolean(occupied);
              const bg = isSelected
                ? 'rgba(251, 191, 36, 0.55)'
                : isRemovable
                  ? 'rgba(252, 165, 165, 0.5)'
                  : isTargetable
                    ? 'rgba(134, 239, 172, 0.45)'
                    : 'rgba(255, 255, 255, 0.22)';
              const border = isSelected
                ? '2.5px solid #d97706'
                : isTargetable
                  ? '2px dashed #16a34a'
                  : '1.5px solid rgba(87, 83, 78, 0.55)';
              return (
                <button
                  key={`${c}-${r}`}
                  type="button"
                  data-testid={`floor-tile-${c}-${r}`}
                  className="build-tile-btn"
                  style={{
                    left: buildMetrics.padX + c * buildMetrics.cellW + 4,
                    top: buildMetrics.gridTop + r * buildMetrics.cellH + 4,
                    width: buildMetrics.cellW - 8,
                    height: buildMetrics.cellH - 8,
                    background: bg,
                    border,
                  }}
                  onClick={() => onClickFloorTile(c, r)}
                >
                  <span className="build-tile-label">
                    {isSelected
                      ? '✋ 선택됨'
                      : isTargetable
                        ? '✅ 여기 배치'
                        : occupied
                          ? occupied.kind === 'shelf'
                            ? '🗄️ 매대'
                            : occupied.kind === 'counter'
                              ? '💳 계산대'
                              : '🪴 소품'
                          : `${c + 1},${r + 1}`}
                  </span>
                </button>
              );
            }),
          )}
        </div>
      )}
    </div>
  );
}
