import type { FloorThemeId, PlaceableDecorDef } from './types.ts';

export const FLOOR_THEMES: Array<{
  id: FloorThemeId;
  nameKo: string;
  cost: number;
  floorColor: number;
  plankColor: number;
  wallColor: number;
  accentDesc: string;
}> = [
  {
    id: 'warm_oak',
    nameKo: '따뜻한 원목 마루',
    cost: 0,
    floorColor: 0xf3e4cd,
    plankColor: 0xe4d0b2,
    wallColor: 0xede0cc,
    accentDesc: '기본 제공 · 포근한 골목 상점 감성',
  },
  {
    id: 'terrazzo_cream',
    nameKo: '모던 테라조 타일',
    cost: 180000,
    floorColor: 0xf5f5f4,
    plankColor: 0xe7e5e4,
    wallColor: 0xfafaf9,
    accentDesc: '깔끔한 편집숍 무드 · 쾌적도 보너스',
  },
  {
    id: 'cyber_cyan',
    nameKo: '시안 디지털 쇼룸',
    cost: 220000,
    floorColor: 0xe8f4fb,
    plankColor: 0xcbe5f6,
    wallColor: 0xdbeeff,
    accentDesc: '미래형 테크/트렌드 매장 감성',
  },
  {
    id: 'vintage_checker',
    nameKo: '빈티지 체크 타일',
    cost: 200000,
    floorColor: 0xfef3c7,
    plankColor: 0xfde68a,
    wallColor: 0xf6dccb,
    accentDesc: '개성 있는 레트로 감성 · 탐험형 호감',
  },
];

export const DECOR_CATALOG: PlaceableDecorDef[] = [
  {
    id: 'shelf_unit',
    nameKo: '추가 진열 매대',
    icon: '🗄️',
    kind: 'shelf',
    cost: 240000,
    description: '바닥에 새 진열 매대를 1칸 추가 설치합니다 (최대 8칸)',
    trustBonus: 0,
    aiAttractBonus: 0,
    comfortBonus: 0.02,
  },
  {
    id: 'monstera_plant',
    nameKo: '대형 몬스테라 화분',
    icon: '🪴',
    kind: 'decor',
    cost: 95000,
    description: '매장 온기를 높여 손님 만족도와 단골 전환율 상승',
    trustBonus: 0.05,
    aiAttractBonus: 0,
    comfortBonus: 0.04,
  },
  {
    id: 'chalk_aboard',
    nameKo: '손글씨 입간판',
    icon: '🪧',
    kind: 'decor',
    cost: 120000,
    description: 'AI 추천 밖의 숨은 상품·신메뉴에 행인의 시선을 끕니다',
    trustBonus: 0.06,
    aiAttractBonus: -0.01,
    comfortBonus: 0.02,
  },
  {
    id: 'ai_holo_stand',
    nameKo: 'AI 추천 홀로그램 스탠드',
    icon: '📡',
    kind: 'decor',
    cost: 160000,
    description: 'GenRank 실시간 순위를 띄워 AI 맹신형 유입을 강화합니다',
    trustBonus: 0,
    aiAttractBonus: 0.06,
    comfortBonus: 0.01,
  },
  {
    id: 'warm_rug',
    nameKo: '포근한 패브릭 러그',
    icon: '🧶',
    kind: 'decor',
    cost: 110000,
    description: '매장 체류 쾌적도와 감성 분위기를 한층 높입니다',
    trustBonus: 0.04,
    aiAttractBonus: 0,
    comfortBonus: 0.05,
  },
  {
    id: 'neon_lamp',
    nameKo: '무드 플로어 스탠드',
    icon: '💡',
    kind: 'decor',
    cost: 140000,
    description: '노을·야간 영업 시간대 매장 매력과 신뢰도 상승',
    trustBonus: 0.05,
    aiAttractBonus: 0.02,
    comfortBonus: 0.04,
  },
];

export function getDecorDef(id: string): PlaceableDecorDef | undefined {
  return DECOR_CATALOG.find((d) => d.id === id);
}
