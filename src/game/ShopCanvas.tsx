import { useEffect, useRef } from 'react';
import { Application, Container, Graphics, Text, TextStyle } from 'pixi.js';
import type { GameState, SectorPack } from '../sim/types.ts';

interface ShopCanvasProps {
  state: GameState;
  pack: SectorPack;
  isDayAnimating: boolean;
  simSpeed: 1 | 2;
  onClickCurationHint: () => void;
}

interface StreetWalker {
  container: Container;
  bubble: Container;
  x: number;
  y: number;
  vx: number;
  targetY: number;
  isAiType: boolean;
  isRegular: boolean;
  willEnter: boolean;
  entered: boolean;
  exiting: boolean;
  pauseTimer: number;
  bobPhase: number;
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

/**
 * PixiJS v8 Living 2D Neighborhood Street & Illustrated Storefront Interior Canvas.
 * Visual storytelling without dashboard clutter:
 * - Striped independent awning vs sleek cyan franchise fascia
 * - Animated owner behind checkout counter + growing potted plants as trust rises
 * - Cold cyan AR trails vs warm gold regular sparkles & floating +₩ sale popups
 * - Neighbor shops homogenizing into identical cyan ALGO CHAINs when cityDiversityIndex drops
 * - Warm pendant lamps illuminating during sunset & night + rain / cyan hype storm weather
 */
export function ShopCanvas({
  state,
  pack,
  isDayAnimating,
  simSpeed,
  onClickCurationHint,
}: ShopCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const propsRef = useRef({ state, pack, isDayAnimating, simSpeed, onClickCurationHint });
  propsRef.current = { state, pack, isDayAnimating, simSpeed, onClickCurationHint };

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    let destroyed = false;
    let initialized = false;
    const app = new Application();
    const walkers: StreetWalker[] = [];
    const fxList: FloatingFx[] = [];
    let animElapsed = 0;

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
          // Ignore teardown race in React StrictMode
        }
        return;
      }
      initialized = true;

      host.innerHTML = '';
      host.appendChild(app.canvas);

      const sceneLayer = new Container();
      const walkerLayer = new Container();
      const fxLayer = new Container();
      const moodLayer = new Graphics();

      app.stage.addChild(sceneLayer, walkerLayer, fxLayer, moodLayer);

      const spawnFloatingCash = (x: number, y: number, amount: number, isRegular: boolean) => {
        const c = new Container();
        const txt = new Text({
          text: isRegular ? `♥ +₩${amount.toLocaleString()}` : `+₩${amount.toLocaleString()}`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 12,
            fontWeight: '800',
            fill: isRegular ? '#b45309' : '#0369a1',
            stroke: { color: '#ffffff', width: 3 },
          }),
        });
        txt.anchor.set(0.5, 0.5);
        c.addChild(txt);
        c.position.set(x, y);
        fxLayer.addChild(c);
        fxList.push({ node: c, vx: 0, vy: -0.7, life: 48, maxLife: 48 });
      };

      const drawPottedPlant = (g: Graphics, x: number, y: number) => {
        g.roundRect(x - 8, y, 16, 12, 3).fill(0xb45309).stroke({ color: 0x78350f, width: 1 });
        g.circle(x - 5, y - 5, 6).fill(0x4d7c0f);
        g.circle(x + 5, y - 5, 6).fill(0x65a30d);
        g.circle(x, y - 10, 7).fill(0x3f6212);
      };

      const drawStaticWorld = () => {
        sceneLayer.removeChildren();
        const w = app.screen.width;
        const h = app.screen.height;
        const cur = propsRef.current.state;
        const curPack = propsRef.current.pack;

        const g = new Graphics();
        sceneLayer.addChild(g);

        const isCompact = w < 640;
        const skyH = isCompact ? 114 : Math.max(92, h * 0.22);
        const roadY = skyH;
        const roadH = Math.max(72, h * 0.18);
        const shopY = roadY + roadH;
        const shopH = h - shopY;

        // 1. Sky backdrop + soft cloud bands
        const skyColor =
          cur.weather === 'rainy' ? 0xdbe4ee : cur.weather === 'hype_storm' ? 0xdaf4f9 : 0xf6efe2;
        g.rect(0, 0, w, skyH).fill(skyColor);
        g.ellipse(w * 0.2, 24, 48, 12).fill({ color: 0xffffff, alpha: 0.5 });
        g.ellipse(w * 0.78, 30, 56, 13).fill({ color: 0xffffff, alpha: 0.45 });

        // 2. Across-the-street Neighborhood (Responsive: stacked cleanly on mobile <640px!)
        const isHomogenized = cur.cityDiversityIndex < 42;
        const blockW = isCompact ? Math.floor((w - 36) / 2) : Math.min(205, w * 0.24);
        const bldgH = isCompact ? 50 : 64;
        const bldgTop = skyH - bldgH;

        // Left Neighbor Building
        const leftBg = isHomogenized ? 0xe2e8f0 : 0xf6dccb;
        const leftAwning = isHomogenized ? 0x00b8d9 : 0xd96b43;
        g.roundRect(12, bldgTop, blockW, bldgH, 6).fill(leftBg).stroke({ color: 0x334155, width: 1.5 });
        g.rect(12, bldgTop, blockW, 16).fill(leftAwning);
        if (!isCompact) {
          g.roundRect(20, bldgTop + 24, blockW * 0.4, 24, 3).fill(0xffffff).stroke({ color: 0x94a3b8, width: 1 });
          g.roundRect(20 + blockW * 0.48, bldgTop + 24, blockW * 0.36, 39, 3).fill(isHomogenized ? 0xbae6fd : 0x7c5832);
        }
        const leftSign = new Text({
          text: isHomogenized ? 'ALGO CHAIN #12' : '골목 작은 공방',
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: isCompact ? 10 : 11,
            fontWeight: '700',
            fill: '#ffffff',
          }),
        });
        leftSign.position.set(18, bldgTop + 2);
        sceneLayer.addChild(leftSign);

        // Center Glowing GenRank LED Billboard
        const boardW = isCompact ? w - 24 : Math.min(350, w * 0.41);
        const boardH = isCompact ? 42 : 50;
        const boardX = (w - boardW) / 2;
        const boardY = isCompact ? 8 : Math.max(8, skyH - 72);
        if (!isCompact) {
          g.rect(boardX + 26, boardY + 48, 6, 24).fill(0x475569);
          g.rect(boardX + boardW - 32, boardY + 48, 6, 24).fill(0x475569);
        }
        g.roundRect(boardX, boardY, boardW, boardH, 8)
          .fill(0x0f172a)
          .stroke({ color: 0x00b8d9, width: 2.2 });

        const topItem = [...cur.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
        const snap = cur.marketSnapshots[curPack.genrankPrimaryKey];
        const boardTitle = new Text({
          text: `📡 GenRank (${snap?.weekStart ?? '2026-12-20'} · ${snap?.status ?? 'SIM'})`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: isCompact ? 9 : 10,
            fontWeight: '700',
            fill: '#38bdf8',
          }),
        });
        boardTitle.position.set(boardX + 10, boardY + 5);
        const topLabel = topItem
          ? `#1 ${topItem.nameKo} (${Math.round(topItem.aiVisibility * 100)}%) ${topItem.hypePhase === 'booming' ? '🔥급등!' : topItem.hypePhase === 'crashing' ? '📉급락' : ''}`
          : `${curPack.nameKo} 주간 지수`;
        const boardSub = new Text({
          text: isCompact && topLabel.length > 26 ? `${topLabel.slice(0, 25)}…` : topLabel,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: isCompact ? 11 : 12,
            fontWeight: '700',
            fill: '#f8fafc',
          }),
        });
        boardSub.position.set(boardX + 10, boardY + (isCompact ? 20 : 24));
        sceneLayer.addChild(boardTitle, boardSub);

        // Right Neighbor: Rival AlgoMart
        const rightX = w - blockW - 12;
        g.roundRect(rightX, bldgTop, blockW, bldgH, 6)
          .fill(0xe0f2fe)
          .stroke({ color: 0x0284c7, width: 1.8 });
        g.rect(rightX, bldgTop, blockW, 16).fill(0x0284c7);
        if (!isCompact) {
          g.roundRect(rightX + 10, bldgTop + 24, blockW - 20, 26, 4).fill(0xf0f9ff).stroke({ color: 0x38bdf8, width: 1 });
        }
        const rivalLabel = new Text({
          text: isCompact ? `⚡ ${cur.rival.nameKo}` : `⚡ ${cur.rival.nameKo} (AI 1위 특가)`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: isCompact ? 10 : 11,
            fontWeight: '700',
            fill: '#ffffff',
          }),
        });
        rivalLabel.position.set(rightX + 8, bldgTop + 2);
        sceneLayer.addChild(rivalLabel);

        // Growth Branch visual badge on skyline
        if (cur.growthBranch.chosen !== 'none') {
          g.roundRect(16, boardY, 150, 22, 6).fill(0xfef3c7).stroke({ color: 0xd97706, width: 1.5 });
          const b2 = new Text({
            text:
              cur.growthBranch.chosen === 'franchise_2nd'
                ? '🏢 2호점 영업 중'
                : cur.growthBranch.chosen === 'flagship'
                  ? '🏆 본점 플래그십'
                  : '🌈 신업종 별관 운영',
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '700', fill: '#92400e' }),
          });
          b2.position.set(24, boardY + 4);
          sceneLayer.addChild(b2);
        }

        // 3. Boulevard & Warm Stone Sidewalk
        g.rect(0, roadY, w, roadH * 0.45).fill(0xd6d3cd);
        for (let sx = 12; sx < w; sx += 36) {
          g.rect(sx, roadY + roadH * 0.21, 18, 3).fill(0xf5f5f4);
        }
        g.rect(0, roadY + roadH * 0.45, w, roadH * 0.55).fill(0xe7dfd1);
        g.rect(0, shopY - 4, w, 4).fill(0x9c8b75);

        // 4. Player's Shop Interior Floor (warm oak planks vs sleek cyan showroom)
        const isWarmStyle = cur.algoAlignment < 12;
        const floorColor = isWarmStyle ? 0xf5e8d4 : 0xeef6fa;
        const plankColor = isWarmStyle ? 0xe7d4b7 : 0xdbeafe;
        g.rect(0, shopY, w, shopH).fill(floorColor);

        const tileStep = 44;
        for (let tx = 0; tx < w; tx += tileStep) {
          g.moveTo(tx, shopY).lineTo(tx, h).stroke({ color: plankColor, width: 1 });
        }
        for (let ty = shopY; ty < h; ty += tileStep) {
          g.moveTo(0, ty).lineTo(w, ty).stroke({ color: plankColor, width: 1 });
        }

        // Storefront Awning Stripes (Warm terracotta/cream for independent vs cyan LED for franchise!)
        const doorW = Math.min(92, w * 0.16);
        const doorX = (w - doorW) / 2;
        const stripeW = 22;
        for (let sx = 0; sx < w; sx += stripeW) {
          if (sx + stripeW > doorX && sx < doorX + doorW) continue;
          const alt = Math.floor(sx / stripeW) % 2 === 0;
          const awningCol =
            cur.startupType === 'franchise'
              ? alt
                ? 0x0284c7
                : 0x38bdf8
              : alt
                ? 0xd96b43
                : 0xfffbeb;
          g.rect(sx, shopY, Math.min(stripeW, w - sx), 13).fill(awningCol);
        }
        g.rect(0, shopY + 13, doorX, 3).fill(0x57534e);
        g.rect(doorX + doorW, shopY + 13, w - (doorX + doorW), 3).fill(0x57534e);
        // Welcome Mat
        g.roundRect(doorX + 6, shopY + 2, doorW - 12, 16, 4).fill(isWarmStyle ? 0xd96b43 : 0x0284c7);

        // Shop Signboard above entrance
        const signW = Math.min(265, w * 0.54);
        const signX = (w - signW) / 2;
        g.roundRect(signX, shopY - 24, signW, 24, 6)
          .fill(cur.startupType === 'franchise' ? 0x0369a1 : 0x5c3d2e)
          .stroke({ color: cur.startupType === 'franchise' ? 0x38bdf8 : 0xfbbf24, width: 1.8 });
        const shopTitle = new Text({
          text: `${cur.shopName}  Lv.${cur.shopLevel}`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 12,
            fontWeight: '800',
            fill: '#ffffff',
          }),
        });
        shopTitle.anchor.set(0.5, 0.5);
        shopTitle.position.set(w / 2, shopY - 12);
        sceneLayer.addChild(shopTitle);

        // Growing decorative potted plants when trustOrientation is positive!
        if (cur.trustOrientation >= 0) {
          drawPottedPlant(g, 24, shopY + 36);
          if (cur.trustOrientation >= 16) drawPottedPlant(g, w - 24, shopY + 36);
        }

        // 5. Displayed Shelves / Stations with tactile wooden shadow & visual stock bars
        const padX = Math.max(24, w * 0.06);
        const innerW = w - padX * 2;
        const displayed = cur.items.filter((i) => i.shelfSlot !== 'none').slice(0, 6);
        const cols = Math.min(3, Math.max(2, displayed.length));
        const cardW = Math.min(192, (innerW - (cols - 1) * 14) / cols);
        const cardH = Math.min(72, Math.max(56, shopH * 0.25));
        const startY = shopY + 30;

        displayed.forEach((item, idx) => {
          const col = idx % cols;
          const row = Math.floor(idx / cols);
          const x = padX + col * (cardW + 14);
          const y = startY + row * (cardH + 12);

          const isWindow = item.shelfSlot === 'window';
          const isCuration = item.shelfSlot === 'curation';
          const borderColor =
            item.aiVisibility >= 0.65
              ? 0x00b8d9
              : isCuration || item.isSignatureRecipe
                ? 0xd97706
                : 0x8c6239;

          // Soft floor drop shadow
          g.roundRect(x + 2, y + 4, cardW, cardH, 9).fill({ color: 0x1c1917, alpha: 0.08 });
          g.roundRect(x, y, cardW, cardH, 9)
            .fill(item.stock <= 0 ? 0xe7e5e4 : 0xffffff)
            .stroke({ color: borderColor, width: isWindow ? 2.4 : 1.5 });

          // Handwritten yellow curation sticky note corner!
          if (isCuration || item.isSignatureRecipe) {
            g.roundRect(x + cardW - 22, y + 5, 16, 14, 2).fill(0xfef08a).stroke({ color: 0xd97706, width: 0.8 });
          }

          const slotTag = isWindow ? '쇼윈도' : isCuration ? '✍큐레이션' : '매대';
          const badge = new Text({
            text: `${slotTag} · AI ${Math.round(item.aiVisibility * 100)}%`,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 10,
              fontWeight: '700',
              fill: item.aiVisibility >= 0.65 ? '#0284c7' : '#b45309',
            }),
          });
          badge.position.set(x + 8, y + 6);

          const nameTxt = new Text({
            text: item.nameKo.length > 13 ? `${item.nameKo.slice(0, 12)}…` : item.nameKo,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 12,
              fontWeight: '800',
              fill: '#1c1917',
            }),
          });
          nameTxt.position.set(x + 8, y + 22);

          // Visual stock fill bar
          const barW = cardW - 16;
          const fillRatio = curPack.engineType === 'space' ? cur.comfortScore : Math.min(1, item.stock / 15);
          g.roundRect(x + 8, y + cardH - 22, barW, 4, 2).fill(0xe7e5e4);
          g.roundRect(x + 8, y + cardH - 22, Math.max(2, barW * fillRatio), 4, 2).fill(
            fillRatio < 0.25 ? 0xdc2626 : borderColor,
          );

          const stockTxt = new Text({
            text:
              curPack.engineType === 'space'
                ? `₩${item.playerPrice.toLocaleString()} · 쾌적 ${Math.round(cur.comfortScore * 100)}%`
                : item.stock <= 0
                  ? 'SOLD OUT'
                  : `₩${item.playerPrice.toLocaleString()} · 재고 ${item.stock}`,
            style: new TextStyle({
              fontFamily: 'Pretendard, sans-serif',
              fontSize: 10,
              fontWeight: '600',
              fill: item.stock <= 0 ? '#dc2626' : '#57534e',
            }),
          });
          stockTxt.position.set(x + 8, y + cardH - 15);
          sceneLayer.addChild(badge, nameTxt, stockTxt);
        });

        // 6. Checkout Counter + Owner Avatar + Bottom Equipment Strip
        const eqY = h - 54;
        const counterW = 90;
        const counterX = w - counterW - padX;
        const counterY = eqY - 36;
        if (counterY > startY + cardH + 20) {
          g.roundRect(counterX, counterY, counterW, 28, 6)
            .fill(isWarmStyle ? 0x8c6239 : 0x334155)
            .stroke({ color: 0x1c1917, width: 1.2 });
          // Owner sprite behind counter
          g.circle(counterX + counterW / 2, counterY - 8, 7).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });
          const ownerLbl = new Text({
            text: cur.isUnmannedMode ? '🤖 무인 POS' : '점주 카운터',
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#ffffff' }),
          });
          ownerLbl.anchor.set(0.5, 0.5);
          ownerLbl.position.set(counterX + counterW / 2, counterY + 14);
          sceneLayer.addChild(ownerLbl);
        }

        const eqW = Math.min(172, (innerW - 24) / 3);
        curPack.equipments.forEach((eq, i) => {
          const lvl = cur.equipmentLevels[eq.id] ?? 1;
          const x = padX + i * (eqW + 12);
          g.roundRect(x, eqY, eqW, 40, 7)
            .fill(isWarmStyle ? 0xfef3c7 : 0xe0f2fe)
            .stroke({ color: 0x78716c, width: 1.2 });
          const t1 = new Text({
            text: `⚙️ ${eq.nameKo.slice(0, 11)}`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#292524' }),
          });
          t1.position.set(x + 8, eqY + 6);
          const t2 = new Text({
            text: `Lv.${lvl}/${eq.maxLevel} ${'★'.repeat(lvl)}`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: '#b45309' }),
          });
          t2.position.set(x + 8, eqY + 21);
          sceneLayer.addChild(t1, t2);
        });

        // Clickable Curation Pill
        if (cur.curationQueue.length > 0 && !cur.isUnmannedMode) {
          const pill = new Container();
          pill.eventMode = 'static';
          pill.cursor = 'pointer';
          const pg = new Graphics();
          pg.roundRect(0, 0, 178, 30, 15).fill(0xd96b43).stroke({ color: 0xffffff, width: 2 });
          const pt = new Text({
            text: `💬 고민 손님 ${cur.curationQueue.length}명 추천하기`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '800', fill: '#ffffff' }),
          });
          pt.position.set(14, 7);
          pill.addChild(pg, pt);
          pill.position.set(w - 196, shopY + 18);
          pill.on('pointerdown', () => propsRef.current.onClickCurationHint());
          sceneLayer.addChild(pill);
        }
      };

      const spawnWalkers = () => {
        walkerLayer.removeChildren();
        walkers.length = 0;
        const w = app.screen.width;
        const h = app.screen.height;
        const cur = propsRef.current.state;
        const isCompact = w < 640;
        const roadY = isCompact ? 114 : Math.max(92, h * 0.22);
        const roadH = Math.max(72, h * 0.18);
        const sidewalkY = roadY + roadH * 0.68;

        const sample = cur.citizens.slice(0, 16);
        sample.forEach((cit, idx) => {
          const c = new Container();
          const body = new Graphics();
          const color = ARCHETYPE_COLORS[cit.archetype] ?? 0x64748b;

          body.ellipse(0, 10, 8, 3.5).fill({ color: 0x000000, alpha: 0.16 });
          body.roundRect(-6, -4, 12, 14, 5).fill(color);
          body.circle(0, -10, 6.5).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });

          if (cit.isRegular) {
            body.circle(0, -21, 3.5).fill(0xf59e0b);
          } else if (cit.archetype === 'ai_devotee' || cit.archetype === 'trend_chaser') {
            body.rect(5, -6, 4, 6).fill(0x00e5ff);
          }
          c.addChild(body);

          const bubble = new Container();
          bubble.visible = false;
          bubble.position.set(0, -34);
          c.addChild(bubble);

          const startX = (idx / sample.length) * w;
          const dir = idx % 2 === 0 ? 1 : -1;
          c.position.set(startX, sidewalkY + (idx % 3) * 8);
          walkerLayer.addChild(c);

          const isAiType = cit.archetype === 'ai_devotee' || cit.archetype === 'trend_chaser';
          const willEnter = cit.isRegular || (isAiType ? cur.aiVisibilityMeter >= 28 : idx % 2 === 0);

          walkers.push({
            container: c,
            bubble,
            x: startX,
            y: sidewalkY + (idx % 3) * 8,
            vx: dir * (0.55 + (idx % 4) * 0.18),
            targetY: sidewalkY + roadH * 0.45 + 48 + (idx % 3) * 28,
            isAiType,
            isRegular: cit.isRegular,
            willEnter,
            entered: false,
            exiting: false,
            pauseTimer: 0,
            bobPhase: idx * 0.7,
          });
        });
      };

      const setBubbleText = (walker: StreetWalker, label: string, bg: number, fg: string) => {
        walker.bubble.removeChildren();
        const txt = new Text({
          text: label,
          style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 10, fontWeight: '700', fill: fg }),
        });
        txt.anchor.set(0.5, 0.5);
        const bw = Math.max(48, txt.width + 14);
        const bgG = new Graphics();
        bgG.roundRect(-bw / 2, -10, bw, 20, 8).fill(bg).stroke({ color: 0x1c1917, width: 1 });
        walker.bubble.addChild(bgG, txt);
        walker.bubble.visible = true;
      };

      drawStaticWorld();
      spawnWalkers();

      let lastStateKey = '';
      app.ticker.add((ticker) => {
        const dt = ticker.deltaTime;
        const { state: cur, pack: curPack, isDayAnimating: running, simSpeed: spd } = propsRef.current;
        const w = app.screen.width;
        const h = app.screen.height;
        const isCompact = w < 640;
        const roadY = isCompact ? 114 : Math.max(92, h * 0.22);
        const roadH = Math.max(72, h * 0.18);
        const sidewalkY = roadY + roadH * 0.68;
        const doorX = w / 2;

        const key = `${cur.day}-${cur.shopLevel}-${cur.cash}-${cur.trustOrientation}-${cur.algoAlignment}-${cur.items.map((i) => `${i.shelfSlot}${i.stock}${i.playerPrice}`).join(',')}-${cur.curationQueue.length}-${cur.cityDiversityIndex}-${cur.weather}-${w}x${h}`;
        if (key !== lastStateKey) {
          lastStateKey = key;
          drawStaticWorld();
        }

        if (running) {
          animElapsed += dt * 0.016 * spd;
        } else {
          animElapsed = 0;
        }

        const speedMult = running ? (spd === 2 ? 2.6 : 1.7) : 0.75;
        const samplePrice = cur.items[0]?.playerPrice ?? 12000;

        for (const wk of walkers) {
          wk.bobPhase += dt * 0.14 * speedMult;

          if (wk.pauseTimer > 0) {
            wk.pauseTimer -= dt;
            if (wk.pauseTimer <= 0) {
              wk.exiting = true;
              wk.bubble.visible = false;
              if (running) {
                spawnFloatingCash(wk.x, wk.y - 20, samplePrice, wk.isRegular);
              }
            }
          } else if (running && wk.willEnter && !wk.entered && Math.abs(wk.x - doorX) < 38) {
            wk.entered = true;
          } else if (wk.entered && !wk.exiting) {
            wk.y += (wk.targetY - wk.y) * 0.06 * speedMult;
            wk.x += (doorX + Math.sin(wk.bobPhase * 0.4) * 95 - wk.x) * 0.03 * speedMult;
            if (Math.abs(wk.y - wk.targetY) < 6) {
              wk.pauseTimer = running ? 30 : 52;
              if (wk.isRegular) {
                setBubbleText(wk, '♥ 단골 픽!', 0xfef3c7, '#92400e');
              } else if (wk.isAiType) {
                setBubbleText(wk, '📡 AI 추천 1위!', 0xe0f2fe, '#0369a1');
              } else {
                setBubbleText(wk, '오, 괜찮은데?', 0xfef9c3, '#422006');
              }
            }
          } else if (wk.exiting) {
            wk.y += (sidewalkY - wk.y) * 0.07 * speedMult;
            if (Math.abs(wk.y - sidewalkY) < 5) {
              wk.exiting = false;
              wk.entered = false;
              wk.x += wk.vx * 26;
            }
          } else {
            wk.x += wk.vx * dt * speedMult;
            if (!wk.willEnter && wk.isAiType && cur.aiVisibilityMeter < 22 && Math.abs(wk.x - doorX) < 18) {
              setBubbleText(wk, 'AI 목록에 없네…', 0xf1f5f9, '#475569');
            } else if (Math.abs(wk.x - doorX) > 96) {
              wk.bubble.visible = false;
            }
            if (wk.x > w + 24) wk.x = -20;
            if (wk.x < -24) wk.x = w + 20;
          }

          wk.container.position.set(wk.x, wk.y + Math.sin(wk.bobPhase) * 1.6);

          if (Math.random() < (running ? 0.08 : 0.025)) {
            const p = new Graphics();
            if (wk.isRegular) {
              p.circle(0, 0, 2.5).fill({ color: 0xf59e0b, alpha: 0.75 });
            } else if (wk.isAiType) {
              p.rect(-2, -2, 4, 4).fill({ color: 0x00b8d9, alpha: 0.6 });
            } else {
              p.destroy();
              continue;
            }
            p.position.set(wk.x, wk.y + 6);
            fxLayer.addChild(p);
            fxList.push({ node: p, vx: (Math.random() - 0.5) * 0.3, vy: -0.45, life: 30, maxLife: 30 });
          }
        }

        // Kitchen aroma steam wisps when cooking!
        if (curPack.engineType === 'kitchen' && running && Math.random() < 0.16) {
          const puff = new Graphics();
          puff.circle(0, 0, 5).fill({ color: 0xffffff, alpha: 0.45 });
          puff.position.set(w * 0.25 + Math.random() * (w * 0.5), h - 62);
          fxLayer.addChild(puff);
          fxList.push({ node: puff, vx: (Math.random() - 0.5) * 0.4, vy: -0.9, life: 34, maxLife: 34 });
        }

        // Weather particles
        if (cur.weather === 'rainy' && Math.random() < 0.45) {
          const drop = new Graphics();
          drop.moveTo(0, 0).lineTo(-3, 12).stroke({ color: 0x60a5fa, width: 1.2, alpha: 0.5 });
          drop.position.set(Math.random() * w, 0);
          fxLayer.addChild(drop);
          fxList.push({ node: drop, vx: -1.5, vy: 7, life: 40, maxLife: 40 });
        } else if (cur.weather === 'hype_storm' && Math.random() < 0.25) {
          const bit = new Graphics();
          bit.circle(0, 0, 2).fill({ color: 0x00e5ff, alpha: 0.55 });
          bit.position.set(Math.random() * w, Math.random() * (roadY + roadH));
          fxLayer.addChild(bit);
          fxList.push({ node: bit, vx: 0.6, vy: -0.6, life: 36, maxLife: 36 });
        }

        for (let i = fxList.length - 1; i >= 0; i--) {
          const p = fxList[i];
          p.node.x += p.vx * dt;
          p.node.y += p.vy * dt;
          p.life -= dt;
          p.node.alpha = Math.max(0, p.life / p.maxLife);
          if (p.life <= 0) {
            fxLayer.removeChild(p.node);
            if (!p.node.destroyed) {
              p.node.destroy({ children: true });
            }
            fxList.splice(i, 1);
          }
        }

        // Time-of-day atmospheric lighting + warm shop pendant lamp halos at dusk/night!
        moodLayer.clear();
        if (running) {
          const progress = Math.min(1, animElapsed / 2.2);
          if (progress > 0.45 && progress < 0.85) {
            const sunsetAlpha = Math.sin(((progress - 0.45) / 0.4) * Math.PI) * 0.16;
            moodLayer.rect(0, 0, w, h).fill({ color: 0xf97316, alpha: sunsetAlpha });
            moodLayer.circle(w * 0.3, roadY + roadH + 70, 56).fill({ color: 0xfef08a, alpha: sunsetAlpha * 0.9 });
            moodLayer.circle(w * 0.7, roadY + roadH + 70, 56).fill({ color: 0xfef08a, alpha: sunsetAlpha * 0.9 });
          } else if (progress >= 0.85) {
            moodLayer.rect(0, 0, w, h).fill({ color: 0x0f172a, alpha: 0.24 });
            moodLayer.circle(w * 0.5, roadY + roadH + 80, 95).fill({ color: 0xfde68a, alpha: 0.14 });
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
          // Ignore teardown errors during unmount
        }
      }
    };
  }, [pack.id]);

  return (
    <div
      ref={hostRef}
      className="shop-canvas-host"
      aria-label="추천사회 실시간 2D 상점 및 거리 화면"
    />
  );
}
