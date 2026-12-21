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

const ARCHETYPE_COLORS: Record<string, number> = {
  ai_devotee: 0x00b8d9,
  trend_chaser: 0x6366f1,
  rational: 0x475569,
  taste_driven: 0xd96b43,
  regular: 0xeab308,
  explorer: 0x5f7a61,
};

/**
 * PixiJS v8 Living 2D Neighborhood Street & Storefront Interior Canvas.
 * Visually communicates 《추천사회》's core satire without dashboard clutter:
 * - Cold cyan AR trails for AI-driven shoppers vs warm golden sparkles for regulars
 * - Neighboring shops homogenizing into identical cyan chains when cityDiversityIndex drops
 * - Shop interior warming up (wood/plants/handwritten notes) vs sleek cyan showroom based on algoAlignment
 * - Live day/sunset/night lighting + rain/hype_storm weather overlays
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
    const app = new Application();
    const walkers: StreetWalker[] = [];
    const particles: Array<{ g: Graphics; vx: number; vy: number; life: number }> = [];
    let animElapsed = 0;

    const init = async () => {
      await app.init({
        background: '#efe8da',
        resizeTo: host,
        antialias: true,
        resolution: Math.min(window.devicePixelRatio || 1, 2),
        autoDensity: true,
      });

      if (destroyed) {
        app.destroy(true);
        return;
      }

      host.innerHTML = '';
      host.appendChild(app.canvas);

      const sceneLayer = new Container();
      const walkerLayer = new Container();
      const fxLayer = new Container();
      const moodLayer = new Graphics();

      app.stage.addChild(sceneLayer, walkerLayer, fxLayer, moodLayer);

      const drawStaticWorld = () => {
        sceneLayer.removeChildren();
        const w = app.screen.width;
        const h = app.screen.height;
        const cur = propsRef.current.state;
        const curPack = propsRef.current.pack;

        const g = new Graphics();
        sceneLayer.addChild(g);

        const skyH = Math.max(88, h * 0.22);
        const roadY = skyH;
        const roadH = Math.max(76, h * 0.2);
        const shopY = roadY + roadH;
        const shopH = h - shopY;

        // 1. Sky & Horizon Backdrop
        const skyColor =
          cur.weather === 'rainy' ? 0xdbe4ee : cur.weather === 'hype_storm' ? 0xdaf4f9 : 0xf6efe2;
        g.rect(0, 0, w, skyH).fill(skyColor);

        // 2. Across-the-street Neighborhood (Visualizes City Homogenization vs Diversity!)
        const isHomogenized = cur.cityDiversityIndex < 42;
        const blockW = Math.min(200, w * 0.24);
        const bldgTop = skyH - 64;

        // Left Neighbor Shop
        const leftBg = isHomogenized ? 0xe2e8f0 : 0xf4d5c3;
        const leftAwning = isHomogenized ? 0x00b8d9 : 0xd96b43;
        g.roundRect(16, bldgTop, blockW, 64, 6).fill(leftBg).stroke({ color: 0x334155, width: 1.5 });
        g.rect(16, bldgTop, blockW, 16).fill(leftAwning);
        const leftSign = new Text({
          text: isHomogenized ? 'ALGO CHAIN #12' : '골목 작은 공방',
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 11,
            fontWeight: '700',
            fill: '#ffffff',
          }),
        });
        leftSign.position.set(24, bldgTop + 2);
        sceneLayer.addChild(leftSign);

        // Center Glowing GenRank LED Billboard!
        const boardW = Math.min(340, w * 0.4);
        const boardX = (w - boardW) / 2;
        const boardY = Math.max(10, skyH - 72);
        g.roundRect(boardX, boardY, boardW, 48, 8)
          .fill(0x0f172a)
          .stroke({ color: 0x00b8d9, width: 2.2 });
        const topItem = [...cur.items].sort((a, b) => b.aiVisibility - a.aiVisibility)[0];
        const snap = cur.marketSnapshots[curPack.genrankPrimaryKey];
        const boardTitle = new Text({
          text: `📡 CITY AI RANKING · GenRank (${snap?.weekStart ?? 'LIVE'})`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 10,
            fontWeight: '700',
            fill: '#38bdf8',
          }),
        });
        boardTitle.position.set(boardX + 12, boardY + 6);
        const boardSub = new Text({
          text: topItem
            ? `#1 ${topItem.nameKo} (${Math.round(topItem.aiVisibility * 100)}%) ${topItem.hypePhase === 'booming' ? '🔥급등!' : topItem.hypePhase === 'crashing' ? '📉급락' : ''}`
            : `${curPack.nameKo} 주간 지수 집계 중`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 12,
            fontWeight: '700',
            fill: '#f8fafc',
          }),
        });
        boardSub.position.set(boardX + 12, boardY + 23);
        sceneLayer.addChild(boardTitle, boardSub);

        // Right Neighbor: Rival AlgoMart (or 2nd Franchise Branch if opened!)
        const rightX = w - blockW - 16;
        g.roundRect(rightX, bldgTop, blockW, 64, 6)
          .fill(0xe0f2fe)
          .stroke({ color: 0x0284c7, width: 1.8 });
        g.rect(rightX, bldgTop, blockW, 16).fill(0x0284c7);
        const rivalLabel = new Text({
          text: `⚡ ${cur.rival.nameKo} (AI 1위 특가)`,
          style: new TextStyle({
            fontFamily: 'Pretendard, sans-serif',
            fontSize: 11,
            fontWeight: '700',
            fill: '#ffffff',
          }),
        });
        rivalLabel.position.set(rightX + 8, bldgTop + 2);
        sceneLayer.addChild(rivalLabel);

        // If player opened a 2nd Franchise Branch, show a proud mini badge!
        if (cur.growthBranch.chosen === 'franchise_2nd') {
          g.roundRect(16, boardY, 132, 22, 6).fill(0xfef3c7).stroke({ color: 0xd97706, width: 1.5 });
          const b2 = new Text({
            text: `🏢 2호점 영업중`,
            style: new TextStyle({ fontFamily: 'Pretendard, sans-serif', fontSize: 11, fontWeight: '700', fill: '#92400e' }),
          });
          b2.position.set(24, boardY + 4);
          sceneLayer.addChild(b2);
        }

        // 3. Street & Sidewalk
        g.rect(0, roadY, w, roadH * 0.45).fill(0xd6d3cd);
        // Dashed crosswalk line
        for (let sx = 12; sx < w; sx += 36) {
          g.rect(sx, roadY + roadH * 0.21, 18, 3).fill(0xf5f5f4);
        }
        // Warm stone sidewalk in front of player's shop
        g.rect(0, roadY + roadH * 0.45, w, roadH * 0.55).fill(0xe7dfd1);
        g.rect(0, shopY - 4, w, 4).fill(0x9c8b75);

        // 4. Player's Shop Interior Floor (shifts from sleek cyan showroom to warm oak wood!)
        const isWarmStyle = cur.algoAlignment < 10;
        const floorColor = isWarmStyle ? 0xf3e5d0 : 0xeef6fa;
        const plankColor = isWarmStyle ? 0xe6d3b8 : 0xdbeafe;
        g.rect(0, shopY, w, shopH).fill(floorColor);

        // Subtle floor tile/plank grid
        const tileStep = 44;
        for (let tx = 0; tx < w; tx += tileStep) {
          g.moveTo(tx, shopY).lineTo(tx, h).stroke({ color: plankColor, width: 1 });
        }
        for (let ty = shopY; ty < h; ty += tileStep) {
          g.moveTo(0, ty).lineTo(w, ty).stroke({ color: plankColor, width: 1 });
        }

        // Glass Storefront Wall + Entrance Doorway
        const doorW = Math.min(92, w * 0.16);
        const doorX = (w - doorW) / 2;
        const wallColor = cur.startupType === 'franchise' ? 0x0ea5e9 : 0x8c6239;
        g.rect(0, shopY, doorX, 12).fill(wallColor);
        g.rect(doorX + doorW, shopY, w - (doorX + doorW), 12).fill(wallColor);
        // Door mat
        g.roundRect(doorX + 6, shopY + 2, doorW - 12, 16, 4).fill(isWarmStyle ? 0xd96b43 : 0x0284c7);

        // Shop Signboard above entrance
        const signW = Math.min(250, w * 0.52);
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

        // 5. Window Showcase & Interior Merchandising / Kitchen / Space Zones
        const padX = Math.max(20, w * 0.06);
        const innerW = w - padX * 2;
        const displayed = cur.items.filter((i) => i.shelfSlot !== 'none').slice(0, 6);

        // Draw displayed shelves / stations
        const cols = Math.min(3, Math.max(2, displayed.length));
        const cardW = Math.min(185, (innerW - (cols - 1) * 14) / cols);
        const cardH = Math.min(68, Math.max(54, shopH * 0.26));
        const startY = shopY + 26;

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

          g.roundRect(x, y, cardW, cardH, 8)
            .fill(item.stock <= 0 ? 0xe7e5e4 : 0xffffff)
            .stroke({ color: borderColor, width: isWindow ? 2.4 : 1.5 });

          // Slot pill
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

          // Stock dots / price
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
          stockTxt.position.set(x + 8, y + cardH - 18);
          sceneLayer.addChild(badge, nameTxt, stockTxt);
        });

        // 6. Bottom Equipment & Owner Counter Strip
        const eqY = h - 54;
        const eqW = Math.min(170, (innerW - 24) / 3);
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

        // Interactive Curation Alert Pill right on the shop floor if visitors are undecided!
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
        const roadY = Math.max(88, h * 0.22);
        const roadH = Math.max(76, h * 0.2);
        const sidewalkY = roadY + roadH * 0.68;

        const sample = cur.citizens.slice(0, 16);
        sample.forEach((cit, idx) => {
          const c = new Container();
          const body = new Graphics();
          const color = ARCHETYPE_COLORS[cit.archetype] ?? 0x64748b;

          // Shadow + stylized pawn body + head
          body.ellipse(0, 10, 8, 3.5).fill({ color: 0x000000, alpha: 0.16 });
          body.roundRect(-6, -4, 12, 14, 5).fill(color);
          body.circle(0, -10, 6.5).fill(0xfde68a).stroke({ color: 0x1c1917, width: 1.2 });

          // Visual indicator: Cyan phone glow for AI devotees, Gold star halo for regulars!
          if (cit.isRegular) {
            body.circle(0, -21, 3.5).fill(0xf59e0b);
          } else if (cit.archetype === 'ai_devotee' || cit.archetype === 'trend_chaser') {
            body.rect(5, -6, 4, 6).fill(0x00e5ff);
          }
          c.addChild(body);

          // Tiny speech bubble (shown dynamically)
          const bubble = new Container();
          bubble.visible = false;
          bubble.position.set(0, -34);
          c.addChild(bubble);

          const startX = (idx / sample.length) * w;
          const dir = idx % 2 === 0 ? 1 : -1;
          c.position.set(startX, sidewalkY + (idx % 3) * 8);
          walkerLayer.addChild(c);

          const isAiType = cit.archetype === 'ai_devotee' || cit.archetype === 'trend_chaser';
          const willEnter = cit.isRegular || (isAiType ? cur.aiVisibilityMeter >= 30 : idx % 2 === 0);

          walkers.push({
            container: c,
            bubble,
            x: startX,
            y: sidewalkY + (idx % 3) * 8,
            vx: dir * (0.55 + (idx % 4) * 0.18),
            targetY: sidewalkY + roadH * 0.45 + 45 + (idx % 3) * 28,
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
        const bw = Math.max(46, txt.width + 14);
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
        const { state: cur, isDayAnimating: running, simSpeed: spd } = propsRef.current;
        const w = app.screen.width;
        const h = app.screen.height;
        const roadY = Math.max(88, h * 0.22);
        const roadH = Math.max(76, h * 0.2);
        const sidewalkY = roadY + roadH * 0.68;
        const doorX = w / 2;

        const key = `${cur.day}-${cur.shopLevel}-${cur.cash}-${cur.items.map((i) => `${i.shelfSlot}${i.stock}${i.playerPrice}`).join(',')}-${cur.curationQueue.length}-${cur.cityDiversityIndex}-${cur.weather}-${w}x${h}`;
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

        // Animate walkers & trails
        for (const wk of walkers) {
          wk.bobPhase += dt * 0.14 * speedMult;

          if (wk.pauseTimer > 0) {
            wk.pauseTimer -= dt;
            if (wk.pauseTimer <= 0) {
              wk.exiting = true;
              wk.bubble.visible = false;
            }
          } else if (running && wk.willEnter && !wk.entered && Math.abs(wk.x - doorX) < 36) {
            wk.entered = true;
          } else if (wk.entered && !wk.exiting) {
            // Walk inside shop toward shelves
            wk.y += (wk.targetY - wk.y) * 0.06 * speedMult;
            wk.x += (doorX + Math.sin(wk.bobPhase * 0.4) * 90 - wk.x) * 0.03 * speedMult;
            if (Math.abs(wk.y - wk.targetY) < 6) {
              wk.pauseTimer = running ? 32 : 55;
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
              wk.x += wk.vx * 24;
            }
          } else {
            wk.x += wk.vx * dt * speedMult;
            // Iconic "AI 목록에 없네..." transparent-shop walk-by moment!
            if (
              !wk.willEnter &&
              wk.isAiType &&
              cur.aiVisibilityMeter < 22 &&
              Math.abs(wk.x - doorX) < 18
            ) {
              setBubbleText(wk, 'AI 목록에 없네…', 0xf1f5f9, '#475569');
            } else if (Math.abs(wk.x - doorX) > 95) {
              wk.bubble.visible = false;
            }
            if (wk.x > w + 24) wk.x = -20;
            if (wk.x < -24) wk.x = w + 20;
          }

          wk.container.position.set(wk.x, wk.y + Math.sin(wk.bobPhase) * 1.6);

          // Spawn subtle trail particles: Cyan AR dots vs Warm Gold Regular hearts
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
            particles.push({ g: p, vx: (Math.random() - 0.5) * 0.3, vy: -0.45, life: 30 });
          }
        }

        // Weather particles (Rain streaks or Cyan Hype Storm bits)
        if (cur.weather === 'rainy' && Math.random() < 0.45) {
          const drop = new Graphics();
          drop.moveTo(0, 0).lineTo(-3, 12).stroke({ color: 0x60a5fa, width: 1.2, alpha: 0.5 });
          drop.position.set(Math.random() * w, 0);
          fxLayer.addChild(drop);
          particles.push({ g: drop, vx: -1.5, vy: 7, life: 40 });
        } else if (cur.weather === 'hype_storm' && Math.random() < 0.25) {
          const bit = new Graphics();
          bit.circle(0, 0, 2).fill({ color: 0x00e5ff, alpha: 0.55 });
          bit.position.set(Math.random() * w, Math.random() * (roadY + roadH));
          fxLayer.addChild(bit);
          particles.push({ g: bit, vx: 0.6, vy: -0.6, life: 36 });
        }

        for (let i = particles.length - 1; i >= 0; i--) {
          const p = particles[i];
          p.g.x += p.vx * dt;
          p.g.y += p.vy * dt;
          p.life -= dt;
          p.g.alpha = Math.max(0, p.life / 35);
          if (p.life <= 0) {
            fxLayer.removeChild(p.g);
            p.g.destroy();
            particles.splice(i, 1);
          }
        }

        // Time-of-day atmospheric tint during business day (Morning -> Warm Sunset -> Night)
        moodLayer.clear();
        if (running) {
          const progress = Math.min(1, animElapsed / 2.2);
          if (progress > 0.45 && progress < 0.85) {
            const sunsetAlpha = Math.sin(((progress - 0.45) / 0.4) * Math.PI) * 0.16;
            moodLayer.rect(0, 0, w, h).fill({ color: 0xf97316, alpha: sunsetAlpha });
          } else if (progress >= 0.85) {
            moodLayer.rect(0, 0, w, h).fill({ color: 0x0f172a, alpha: 0.22 });
          }
        }
      });
    };

    void init();

    return () => {
      destroyed = true;
      app.destroy(true, { children: true });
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
