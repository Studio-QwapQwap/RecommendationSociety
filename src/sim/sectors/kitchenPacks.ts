import type {
  EquipmentDef,
  FranchiseDef,
  IngredientDef,
  RecipeComponentDef,
  SectorPack,
  SubCategoryDef,
  TasteTag,
  VirtualBrandDef,
} from '../types.ts';

interface KitchenPackSpec {
  id: string;
  code: string;
  nameKo: string;
  tagline: string;
  isUnmannedCapable?: boolean;
  genrankPrimaryKey: string;
  genrankPrimaryType: 'category' | 'question';
  basePrice: number;
  dailyRent: number;
  dailyStaff: number;
  capital: number;
  subCats: Array<[string, string]>;
  equipNames: [string, string, string];
  ingNames: [string, string, string];
  recipeParts: {
    bases: Array<[string, TasteTag]>;
    accents: Array<[string, TasteTag]>;
    styles: Array<[string, TasteTag]>;
  };
  franchises: [string, string];
  brands: Array<{
    nameKo: string;
    subIdx: number;
    tier: 1 | 2 | 3;
    pos: 'ai_top' | 'ai_mid' | 'hidden_local';
    rank: number | null;
    priceMult: number;
    tags: [TasteTag, TasteTag];
  }>;
}

function makeKitchenPack(spec: KitchenPackSpec): SectorPack {
  const subCategories: SubCategoryDef[] = spec.subCats.map(([id, nameKo], idx) => ({
    id,
    nameKo,
    unlockedByDefault: idx < 2,
    unlockCost: Math.round(spec.capital * (0.14 + idx * 0.04)),
    requiredReputation: idx === 2 ? 3.4 : 3.9,
    genrankSourceKey: spec.genrankPrimaryKey,
    genrankSourceType: spec.genrankPrimaryType,
  }));

  const equipments: EquipmentDef[] = [
    {
      id: `${spec.id}-eq-fresh`,
      nameKo: spec.equipNames[0],
      description: '식자재 신선도 유지 및 폐기 손실 대폭 감소',
      baseUpgradeCost: Math.round(spec.capital * 0.14),
      maxLevel: 3,
      effectType: 'freshness',
    },
    {
      id: `${spec.id}-eq-qual`,
      nameKo: spec.equipNames[1],
      description: '조리 완성도와 실제 맛 품질 상한 상승',
      baseUpgradeCost: Math.round(spec.capital * 0.18),
      maxLevel: 3,
      effectType: 'quality_cap',
    },
    {
      id: `${spec.id}-eq-speed`,
      nameKo: spec.equipNames[2],
      description: '피크 타임 회전율 및 일일 수용 방문객 증가',
      baseUpgradeCost: Math.round(spec.capital * 0.15),
      maxLevel: 3,
      effectType: 'throughput',
    },
  ];

  const ingredients: IngredientDef[] = spec.ingNames.map((nameKo, idx) => ({
    id: `${spec.id}-ing-${idx + 1}`,
    nameKo,
    tiers: [
      { tier: 1, label: '보급형 대용량', costPerUnit: Math.round(spec.basePrice * 0.06), qualityBonus: -0.08, freshnessDays: 3 },
      { tier: 2, label: '신선 표준 등급', costPerUnit: Math.round(spec.basePrice * 0.11), qualityBonus: 0.04, freshnessDays: 2 },
      { tier: 3, label: '산지 직송 프리미엄', costPerUnit: Math.round(spec.basePrice * 0.18), qualityBonus: 0.16, freshnessDays: 2 },
    ],
  }));

  const recipeComponents: RecipeComponentDef[] = [
    ...spec.recipeParts.bases.map(([nameKo, tasteTag], i) => ({
      id: `${spec.id}-base-${i + 1}`,
      nameKo,
      kind: 'base' as const,
      costDelta: i * 500,
      qualityBonus: 0.04 + i * 0.03,
      tasteTag,
    })),
    ...spec.recipeParts.accents.map(([nameKo, tasteTag], i) => ({
      id: `${spec.id}-acc-${i + 1}`,
      nameKo,
      kind: 'accent' as const,
      costDelta: 300 + i * 400,
      qualityBonus: 0.05 + i * 0.02,
      tasteTag,
    })),
    ...spec.recipeParts.styles.map(([nameKo, tasteTag], i) => ({
      id: `${spec.id}-sty-${i + 1}`,
      nameKo,
      kind: 'style' as const,
      costDelta: 200 + i * 350,
      qualityBonus: 0.04 + i * 0.03,
      tasteTag,
    })),
  ];

  const franchiseTemplates: FranchiseDef[] = [
    {
      id: `${spec.id}-fr-1`,
      nameKo: spec.franchises[0],
      mappedRank: 1,
      joinFee: Math.round(spec.capital * 0.36),
      royaltyRate: 0.09,
      supplyCostMultiplier: 1.14,
      description: 'AI 추천 1위권 대형 프랜차이즈! 개업 첫날부터 AI 유입 폭발, 단 마진·자율성 제한.',
    },
    {
      id: `${spec.id}-fr-2`,
      nameKo: spec.franchises[1],
      mappedRank: 3,
      joinFee: Math.round(spec.capital * 0.24),
      royaltyRate: 0.06,
      supplyCostMultiplier: 1.07,
      description: '가성비 중견 프랜차이즈. 적당한 AI 노출과 균형 잡힌 로열티.',
    },
  ];

  const brandCatalog: VirtualBrandDef[] = spec.brands.map((b, idx) => {
    const rec = Math.round((spec.basePrice * b.priceMult) / 100) * 100;
    const wholesaleRatio = b.pos === 'ai_top' ? 0.45 : b.pos === 'ai_mid' ? 0.42 : 0.38;
    const qualityRange: [number, number] =
      b.pos === 'ai_top'
        ? [0.50, 0.78] // Hyped AI #1 can sometimes be mediocre!
        : b.pos === 'ai_mid'
          ? [0.58, 0.84]
          : b.tier >= 2
            ? [0.76, 0.95]
            : [0.68, 0.88];

    return {
      id: `b-${idx + 1}`,
      nameKo: b.nameKo,
      subCategoryId: spec.subCats[b.subIdx][0],
      brandTier: b.tier,
      position: b.pos,
      mappedRank: b.rank,
      baseWholesaleCost: Math.round((rec * wholesaleRatio) / 50) * 50,
      recommendedPrice: rec,
      baseQualityRange: qualityRange,
      tasteTags: b.tags,
      isPerishable: true,
    };
  });

  return {
    id: spec.id,
    code: spec.code,
    group: 'food_kitchen',
    nameKo: spec.nameKo,
    tagline: spec.tagline,
    engineType: 'kitchen',
    isUnmannedCapable: spec.isUnmannedCapable,
    dailyRentBase: spec.dailyRent,
    dailyStaffCostBase: spec.dailyStaff,
    startingCapital: spec.capital,
    genrankPrimaryKey: spec.genrankPrimaryKey,
    genrankPrimaryType: spec.genrankPrimaryType,
    subCategories,
    equipments,
    ingredients,
    recipeComponents,
    franchiseTemplates,
    brandCatalog,
  };
}

const KITCHEN_SPECS: KitchenPackSpec[] = [
  {
    id: 'chicken',
    code: 'A-01',
    nameKo: '치킨집',
    tagline: '튀김기와 비법 소스, AI 1위 치킨 프랜차이즈와의 정면 승부',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 19000,
    dailyRent: 52000,
    dailyStaff: 45000,
    capital: 2600000,
    subCats: [
      ['fried', '후라이드·바삭'],
      ['sauced', '양념·간장'],
      ['oven', '오븐·구이'],
      ['boneless', '순살·사이드'],
    ],
    equipNames: ['대형 원육 냉장고', '고성능 압력 튀김기', '보온·배달 포장대'],
    ingNames: ['신선 원육', '전용 튀김유', '특제 시즈닝·소스'],
    recipeParts: {
      bases: [['바삭 후라이드', 'crispy'], ['촉촉 순살', 'savory'], ['오븐 로스트', 'healthy']],
      accents: [['숙성 마늘간장', 'savory'], ['청양 마요', 'spicy'], ['트러플 허니', 'premium']],
      styles: [['초벌 이중튀김', 'crispy'], ['옛날 가마솥', 'craft'], ['불향 직화', 'spicy']],
    },
    franchises: ['황금올리브 킹치킨', '크런치 허니치킨'],
    brands: [
      { nameKo: '메가크런치 후라이드', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['crispy', 'trendy'] },
      { nameKo: '바이럴 치즈눈꽃 치킨', subIdx: 1, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.1, tags: ['sweet', 'trendy'] },
      { nameKo: '스탠다드 간장윙', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 5, priceMult: 1.0, tags: ['savory', 'budget'] },
      { nameKo: '골목 가마솥 통닭', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.92, tags: ['crispy', 'craft'] },
      { nameKo: '할머니 마늘양념 치킨', subIdx: 1, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.08, tags: ['savory', 'craft'] },
      { nameKo: '장작 화덕 로스트치킨', subIdx: 2, tier: 2, pos: 'ai_mid', rank: 8, priceMult: 1.15, tags: ['healthy', 'savory'] },
      { nameKo: '수제 트러플 순살바이트', subIdx: 3, tier: 3, pos: 'hidden_local', rank: null, priceMult: 1.25, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'burger',
    code: 'A-02',
    nameKo: '햄버거 전문점',
    tagline: '철판 위 육즙 패티, 글로벌 AI 추천 버거와 수제 버거의 대결',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 11500,
    dailyRent: 48000,
    dailyStaff: 42000,
    capital: 2400000,
    subCats: [
      ['beef', '클래식 비프'],
      ['chicken_burger', '치킨 버거'],
      ['craft_burger', '수제 프리미엄'],
      ['sides', '감튀·쉐이크'],
    ],
    equipNames: ['패티 저온 냉장고', '고화력 철판 그릴', '크리스피 감튀 튀김기'],
    ingNames: ['소고기·치킨 패티', '브리오슈 번', '체다·특제 소스'],
    recipeParts: {
      bases: [['스매시드 비프', 'savory'], ['통다리 치킨', 'crispy'], ['더블 치즈', 'premium']],
      accents: [['카라멜 어니언', 'sweet'], ['할라피뇨 치폴레', 'spicy'], ['트러플 머쉬룸', 'premium']],
      styles: [['버터 토스팅', 'cozy'], ['스모크 직화', 'craft'], ['초바삭 크러스트', 'crispy']],
    },
    franchises: ['와퍼킹 버거', '싸이버드 버거'],
    brands: [
      { nameKo: '네오 직화 더블버거', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['savory', 'trendy'] },
      { nameKo: '통다리 메가치킨버거', subIdx: 1, tier: 1, pos: 'ai_top', rank: 3, priceMult: 0.95, tags: ['crispy', 'budget'] },
      { nameKo: '아메리칸 치즈클래식', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 6, priceMult: 1.0, tags: ['savory', 'budget'] },
      { nameKo: '골목 스매시 수제버거', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.05, tags: ['craft', 'savory'] },
      { nameKo: '드라이에이징 한우버거', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.35, tags: ['premium', 'craft'] },
      { nameKo: '수제 트러플 프라이즈', subIdx: 3, tier: 2, pos: 'ai_mid', rank: 9, priceMult: 0.85, tags: ['crispy', 'trendy'] },
    ],
  },
  {
    id: 'pizza',
    code: 'A-03',
    nameKo: '피자 전문점',
    tagline: '저온 숙성 도우와 화덕, 배달 1위 체인 vs 동네 화덕 피자',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 23000,
    dailyRent: 54000,
    dailyStaff: 44000,
    capital: 2700000,
    subCats: [
      ['classic_pizza', '클래식 피자'],
      ['premium_pizza', '프리미엄 토핑'],
      ['woodfire', '화덕·나폴리'],
      ['pasta_side', '오븐파스타·사이드'],
    ],
    equipNames: ['도우 저온숙성 냉장고', '이탈리안 데크 화덕오븐', '핫백 배달 보온대'],
    ingNames: ['저온숙성 도우', '자연산 모짜렐라', '시그니처 토핑'],
    recipeParts: {
      bases: [['72시간 숙성 도우', 'craft'], ['씬 크런치 도우', 'crispy'], ['치즈크러스트', 'savory']],
      accents: [['페퍼로니 폭탄', 'spicy'], ['부라타 루꼴라', 'healthy'], ['고르곤졸라 꿀', 'sweet']],
      styles: [['450도 화덕', 'craft'], ['디트로이트 팬', 'savory'], ['갈릭버터 엣지', 'trendy']],
    },
    franchises: ['파파도미노 피자', '스쿨가성비 피자'],
    brands: [
      { nameKo: '슈퍼 슈프림 딜리버리', subIdx: 0, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.05, tags: ['savory', 'trendy'] },
      { nameKo: '치즈폭포 페퍼로니', subIdx: 1, tier: 1, pos: 'ai_top', rank: 4, priceMult: 1.12, tags: ['savory', 'crispy'] },
      { nameKo: '동네 가성비 콤비네이션', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 7, priceMult: 0.82, tags: ['budget', 'cozy'] },
      { nameKo: '장인 화덕 마르게리타', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.0, tags: ['craft', 'healthy'] },
      { nameKo: '프로슈토 루꼴라 화덕', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.25, tags: ['premium', 'craft'] },
      { nameKo: '트러플 크림 오븐파스타', subIdx: 3, tier: 2, pos: 'ai_mid', rank: 10, priceMult: 0.72, tags: ['savory', 'cozy'] },
    ],
  },
  {
    id: 'tteokbokki',
    code: 'A-04',
    nameKo: '떡볶이 · 분식집',
    tagline: '매운맛 바이럴과 로제 열풍, 학교 앞 전설의 분식집',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 12000,
    dailyRent: 38000,
    dailyStaff: 34000,
    capital: 1900000,
    subCats: [
      ['spicy_tbk', '매운·국물 떡볶이'],
      ['rose_tbk', '로제·크림 떡볶이'],
      ['tempura', '모둠 튀김'],
      ['kimbap', '김밥·순대'],
    ],
    equipNames: ['식자재 냉장 쇼케이스', '대형 떡볶이 화구대', '바삭 튀김기'],
    ingNames: ['방앗간 떡', '어묵·야채', '특제 고추장·로제소스'],
    recipeParts: {
      bases: [['쫀득 밀떡', 'cozy'], ['방앗간 가래떡', 'craft'], ['누들 떡', 'trendy']],
      accents: [['불닭 매운양념', 'spicy'], ['꾸덕 로제크림', 'trendy'], ['짜장 카레', 'savory']],
      styles: [['즉석 철판', 'cozy'], ['국물 듬뿍', 'savory'], ['치즈 폭포', 'sweet']],
    },
    franchises: ['엽기스파이스 떡볶이', '신전매운 떡볶이'],
    brands: [
      { nameKo: '화끈 1단계 폭탄떡볶이', subIdx: 0, tier: 1, pos: 'ai_top', rank: 4, priceMult: 1.08, tags: ['spicy', 'trendy'] },
      { nameKo: '바이럴 꾸덕 로제떡볶이', subIdx: 1, tier: 1, pos: 'ai_top', rank: 6, priceMult: 1.15, tags: ['trendy', 'sweet'] },
      { nameKo: '후추향 국물떡볶이', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 9, priceMult: 0.85, tags: ['spicy', 'budget'] },
      { nameKo: '방앗간 당일뽑은 쌀떡볶이', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.9, tags: ['craft', 'cozy'] },
      { nameKo: '수제 왕새우 모둠튀김', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.95, tags: ['crispy', 'craft'] },
      { nameKo: '할머니 참기름 꼬마김밥', subIdx: 3, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.8, tags: ['cozy', 'budget'] },
    ],
  },
  {
    id: 'malatang',
    code: 'A-05',
    nameKo: '마라탕 · 마라샹궈점',
    tagline: '셀프 토핑 바의 마력, 1020 하이퍼 트렌드의 정점',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 13500,
    dailyRent: 44000,
    dailyStaff: 38000,
    capital: 2200000,
    subCats: [
      ['mala_soup', '마라탕'],
      ['mala_dry', '마라샹궈'],
      ['guobaorou', '꿔바로우'],
      ['topping_bar', '프리미엄 토핑바'],
    ],
    equipNames: ['셀프 토핑 냉장쇼케이스', '초강력 웍 화구', '사골·마라 육수 보일러'],
    ingNames: ['신선 채소·분모자', '사골·향신 육수', '땅콩소스·고추기름'],
    recipeParts: {
      bases: [['진한 사골 마라탕', 'savory'], ['불향 마라샹궈', 'spicy'], ['백탕 순한마라', 'cozy']],
      accents: [['분모자·유부 폭탄', 'trendy'], ['양고기·우삼겹', 'premium'], ['화자오 얼얼함', 'spicy']],
      styles: [['고소 땅콩 듬뿍', 'savory'], ['사천 정통 직화', 'craft'], ['로제 마라 퓨전', 'trendy']],
    },
    franchises: ['탕화마라 킹', '라화마라 하우스'],
    brands: [
      { nameKo: 'SNS 대란 2단계 마라탕', subIdx: 0, tier: 1, pos: 'ai_top', rank: 7, priceMult: 1.05, tags: ['spicy', 'trendy'] },
      { nameKo: '불향 가득 마라샹궈', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 8, priceMult: 1.25, tags: ['spicy', 'savory'] },
      { nameKo: '순한 사골 입문 마라탕', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 10, priceMult: 0.95, tags: ['cozy', 'budget'] },
      { nameKo: '12가지 약재 수제 마라탕', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.08, tags: ['craft', 'spicy'] },
      { nameKo: '찹쌀 바삭 수제 꿔바로우', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.15, tags: ['crispy', 'sweet'] },
    ],
  },
  {
    id: 'jokbal',
    code: 'A-06',
    nameKo: '족발 · 보쌈 전문점',
    tagline: '매일 삶는 씨육수의 깊은 맛, 야식 시장의 숨은 강자',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 34000,
    dailyRent: 56000,
    dailyStaff: 48000,
    capital: 2900000,
    subCats: [
      ['warm_jokbal', '온족발'],
      ['spicy_jokbal', '불족·마늘족'],
      ['bossam', '수육 보쌈'],
      ['makguksu', '막국수·사이드'],
    ],
    equipNames: ['생족 저온 숙성고', '대형 한방 가마솥', '온열 절단·포장대'],
    ingNames: ['국내산 생족·삼겹', '한방 씨육수', '보쌈김치·무말랭이'],
    recipeParts: {
      bases: [['당일 삶은 온족발', 'savory'], ['부드러운 삼겹보쌈', 'cozy'], ['미니 족발', 'budget']],
      accents: [['직화 매운 불소스', 'spicy'], ['알싸 마늘소스', 'savory'], ['전통 굴보쌈', 'premium']],
      styles: [['10년 씨육수', 'craft'], ['참숯 직화구이', 'spicy'], ['한방 저온수비드', 'healthy']],
    },
    franchises: ['가족 한방족발', '마왕 직화족발'],
    brands: [
      { nameKo: '프리미엄 직화 불족발', subIdx: 1, tier: 1, pos: 'ai_top', rank: 5, priceMult: 1.08, tags: ['spicy', 'trendy'] },
      { nameKo: '데일리 가족 온족발', subIdx: 0, tier: 1, pos: 'ai_top', rank: 6, priceMult: 1.0, tags: ['savory', 'cozy'] },
      { nameKo: '시장 골목 30년 앞다리족발', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.96, tags: ['craft', 'savory'] },
      { nameKo: '수제 김치 명품 보쌈', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.1, tags: ['craft', 'cozy'] },
      { nameKo: '새콤달콤 쟁반 막국수', subIdx: 3, tier: 2, pos: 'ai_mid', rank: 9, priceMult: 0.45, tags: ['sweet', 'spicy'] },
    ],
  },
  {
    id: 'salad',
    code: 'A-07',
    nameKo: '샐러드 · 포케 전문점',
    tagline: '헬시플레저 열풍, 초신선 채소와 수제 드레싱의 과학',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 12500,
    dailyRent: 46000,
    dailyStaff: 36000,
    capital: 2100000,
    subCats: [
      ['green_salad', '그린 샐러드'],
      ['poke', '하와이안 포케'],
      ['warm_bowl', '웜볼·곡물'],
      ['wrap', '랩·샌드위치'],
    ],
    equipNames: ['초신선 채소 쇼케이스', '수비드·그릴 조리기', '콜드 프렙 스테이션'],
    ingNames: ['유기농 잎채소', '연어·닭가슴살 단백질', '수제 드레싱'],
    recipeParts: {
      bases: [['유기농 그린볼', 'healthy'], ['현미 포케볼', 'savory'], ['곡물 웜볼', 'cozy']],
      accents: [['생연어 아보카도', 'premium'], ['수비드 닭가슴살', 'healthy'], ['구운 버섯·두부', 'eco']],
      styles: [['유자 오리엔탈', 'sweet'], ['스리라차 마요', 'spicy'], ['발사믹 허브', 'craft']],
    },
    franchises: ['샐러디 그린', '포케올데이 랩'],
    brands: [
      { nameKo: 'AI 헬시픽 연어포케', subIdx: 1, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.12, tags: ['healthy', 'trendy'] },
      { nameKo: '데일리 우삼겹 웜볼', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 5, priceMult: 1.0, tags: ['healthy', 'savory'] },
      { nameKo: '농장 직송 제철 샐러드', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.96, tags: ['eco', 'healthy'] },
      { nameKo: '수제 바질치킨 랩', subIdx: 3, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.88, tags: ['healthy', 'craft'] },
    ],
  },
  {
    id: 'dosirak',
    code: 'A-08',
    nameKo: '도시락 · 간편식점',
    tagline: '직장인 점심의 든든한 동반자, 가성비와 정성의 한 끼',
    genrankPrimaryKey: 'services-restaurant-brands',
    genrankPrimaryType: 'category',
    basePrice: 8500,
    dailyRent: 36000,
    dailyStaff: 34000,
    capital: 1850000,
    subCats: [
      ['daily_box', '데일리 도시락'],
      ['premium_bowl', '프리미엄 덮밥'],
      ['side_soup', '국·반찬 세트'],
      ['group_box', '단체·회의 도시락'],
    ],
    equipNames: ['식자재 냉장고', '대형 취반기·화구', '보온 배식·포장대'],
    ingNames: ['신동진 햅쌀', '메인 육류·생선', '당일 조리 반찬'],
    recipeParts: {
      bases: [['갓 지은 솥밥', 'cozy'], ['치킨마요 덮밥', 'budget'], ['흑미 건강밥', 'healthy']],
      accents: [['직화 제육볶음', 'spicy'], ['간장 불고기', 'savory'], ['장어·스테이크', 'premium']],
      styles: [['집밥 5찬', 'cozy'], ['초스피드 픽업', 'budget'], ['수제 셰프 도시락', 'craft']],
    },
    franchises: ['한솥 데일리도시락', '본프리미엄 도시락'],
    brands: [
      { nameKo: '국민 치킨마요 도시락', subIdx: 0, tier: 1, pos: 'ai_top', rank: 3, priceMult: 0.85, tags: ['budget', 'savory'] },
      { nameKo: '직화 제육 한상도시락', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 6, priceMult: 1.0, tags: ['spicy', 'savory'] },
      { nameKo: '엄마손 제철 6찬 백반박스', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.05, tags: ['cozy', 'craft'] },
      { nameKo: '셰프 수제 스테이크 덮밥', subIdx: 1, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.45, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'coffee',
    code: 'A-09',
    nameKo: '커피 전문점',
    tagline: '저가 체인 대격전 vs 골목 스페셜티 로스터리의 자존심',
    genrankPrimaryKey: 'places-cafes',
    genrankPrimaryType: 'category',
    basePrice: 4800,
    dailyRent: 45000,
    dailyStaff: 36000,
    capital: 2200000,
    subCats: [
      ['daily_coffee', '데일리·저가 커피'],
      ['specialty', '스페셜티 로스터리'],
      ['sig_latte', '시그니처 라떼'],
      ['non_coffee', '티·에이드'],
    ],
    equipNames: ['원두·우유 전용 냉장고', '하이엔드 에스프레소 머신', '소형 로스터기·픽업바'],
    ingNames: ['생두·로스팅 원두', '우유·오트밀크', '수제 시럽·크림'],
    recipeParts: {
      bases: [['다크 에스프레소', 'savory'], ['산미 싱글오리진', 'craft'], ['콜드브루 원액', 'minimal']],
      accents: [['솔티드 카라멜 크림', 'sweet'], ['제주 말차', 'healthy'], ['바닐라빈 숙성', 'cozy']],
      styles: [['핸드드립 추출', 'craft'], ['아이스 대용량', 'budget'], ['질소 크리미', 'trendy']],
    },
    franchises: ['컴포즈메가 커피', '투썸블루 카페'],
    brands: [
      { nameKo: '빅사이즈 아이스 아메리카노', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 0.65, tags: ['budget', 'trendy'] },
      { nameKo: '바이럴 크림 아인슈페너', subIdx: 0, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.15, tags: ['sweet', 'trendy'] },
      { nameKo: '클래식 바닐라 라떼', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 7, priceMult: 1.0, tags: ['sweet', 'cozy'] },
      { nameKo: '직접 볶은 에티오피아 드립', subIdx: 1, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.25, tags: ['craft', 'minimal'] },
      { nameKo: '로스터 시그니처 게이샤', subIdx: 1, tier: 3, pos: 'hidden_local', rank: null, priceMult: 1.75, tags: ['premium', 'craft'] },
      { nameKo: '수제 흑임자 크림라떼', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.2, tags: ['cozy', 'sweet'] },
    ],
  },
  {
    id: 'bakery',
    code: 'A-10',
    nameKo: '베이커리 · 디저트 카페',
    tagline: '빵지순례 전설의 동네 빵집이 프랜차이즈를 이기는 순간',
    genrankPrimaryKey: 'places-cafes',
    genrankPrimaryType: 'category',
    basePrice: 6800,
    dailyRent: 48000,
    dailyStaff: 40000,
    capital: 2500000,
    subCats: [
      ['salt_bread', '식사빵·소금빵'],
      ['cake', '케이크·타르트'],
      ['pastry', '구움과자·도넛'],
      ['pilgrim', '빵지순례 시그니처'],
    ],
    equipNames: ['저온 발효 냉장고', '스팀 데크 오븐', '디저트 냉장 쇼케이스'],
    ingNames: ['프랑스산 밀가루', '발효 버터·생크림', '제철 과일·토핑'],
    recipeParts: {
      bases: [['천연발효 사워도우', 'craft'], ['바삭 크루아상', 'crispy'], ['촉촉 쉬폰', 'sweet']],
      accents: [['게랑드 소금버터', 'savory'], ['생딸기 우유크림', 'sweet'], ['피스타치오 카다이프', 'trendy']],
      styles: [['새벽 당일굽기', 'craft'], ['한정판 줄서기', 'trendy'], ['저당 건강레시피', 'healthy']],
    },
    franchises: ['파리뚜레 베이커리', '노티드 디저트'],
    brands: [
      { nameKo: '바이럴 두바이 피스타치오빵', subIdx: 0, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.25, tags: ['trendy', 'sweet'] },
      { nameKo: '데일리 우유 생크림케이크', subIdx: 1, tier: 1, pos: 'ai_top', rank: 5, priceMult: 1.3, tags: ['sweet', 'cozy'] },
      { nameKo: '갓 구운 골목 소금빵', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.85, tags: ['craft', 'savory'] },
      { nameKo: '명장 튀김소보로 시그니처', subIdx: 3, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.95, tags: ['crispy', 'craft'] },
      { nameKo: '수제 바닐라 까눌레', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.9, tags: ['craft', 'sweet'] },
    ],
  },
  {
    id: 'korean_food',
    code: 'A-11',
    nameKo: '한식당',
    tagline: '깊은 육수와 정성스런 반찬, AI 맛집 리스트 너머의 진짜 밥집',
    genrankPrimaryKey: 'services-restaurants-korean',
    genrankPrimaryType: 'category',
    basePrice: 12000,
    dailyRent: 50000,
    dailyStaff: 46000,
    capital: 2600000,
    subCats: [
      ['soup', '국밥·탕류'],
      ['stew', '찌개·백반'],
      ['grill', '구이·고기'],
      ['seasonal', '계절 별미'],
    ],
    equipNames: ['반찬·육류 냉장고', '대형 가마 육수솥', '멀티 화구·배식대'],
    ingNames: ['국내산 한우·한돈', '숙성 된장·김치', '제철 나물·채소'],
    recipeParts: {
      bases: [['24시간 사골국밥', 'cozy'], ['묵은지 김치찌개', 'spicy'], ['직화 숯불고기', 'savory']],
      accents: [['수제 겉절이', 'craft'], ['돌솥 누룽지', 'cozy'], ['산나물 장아찌', 'healthy']],
      styles: [['가마솥 정통', 'craft'], ['1인 반상 정갈', 'minimal'], ['얼큰 해장', 'spicy']],
    },
    franchises: ['백년 국밥가', '명가 한상차림'],
    brands: [
      { nameKo: 'SNS 줄서는 우대갈비 정식', subIdx: 1, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.35, tags: ['savory', 'trendy'] },
      { nameKo: '얼큰 순대국밥 특선', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 0.9, tags: ['spicy', 'budget'] },
      { nameKo: '할머니 3년 묵은지 청국장', subIdx: 1, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.95, tags: ['cozy', 'craft'] },
      { nameKo: '한우 1++ 참숯 구이', subIdx: 2, tier: 3, pos: 'hidden_local', rank: null, priceMult: 2.1, tags: ['premium', 'savory'] },
    ],
  },
  {
    id: 'chinese_food',
    code: 'A-12',
    nameKo: '중식당',
    tagline: '강불 웍에서 피어나는 불향, 동네 중국집의 부활',
    genrankPrimaryKey: 'services-restaurants-chinese',
    genrankPrimaryType: 'category',
    basePrice: 11000,
    dailyRent: 48000,
    dailyStaff: 46000,
    capital: 2500000,
    subCats: [
      ['noodle', '짜장·짬뽕'],
      ['fried_dish', '탕수육·튀김'],
      ['wok_rice', '볶음밥·덮밥'],
      ['chef_course', '셰프 요리'],
    ],
    equipNames: ['해물·육류 냉장고', '초강력 중화 웍 화구', '수타 제면·면삶기기'],
    ingNames: ['생면·밀가루', '신선 해물·돼지고기', '숙성 춘장·고추기름'],
    recipeParts: {
      bases: [['수타 간짜장', 'savory'], ['불향 해물짬뽕', 'spicy'], ['찹쌀 탕수육', 'crispy']],
      accents: [['통전복·갑오징어', 'premium'], ['산초 마라향', 'spicy'], ['고슬 계란볶음', 'cozy']],
      styles: [['강불 웍질', 'craft'], ['찍먹 바삭', 'crispy'], ['옛날 노포 스타일', 'cozy']],
    },
    franchises: ['홍콩반점 중화', '황룡 짜장'],
    brands: [
      { nameKo: 'AI 1위 불향 차돌짬뽕', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['spicy', 'trendy'] },
      { nameKo: '국민 찹쌀 탕수육', subIdx: 1, tier: 1, pos: 'ai_top', rank: 3, priceMult: 1.55, tags: ['crispy', 'sweet'] },
      { nameKo: '노포 장인 수타 간짜장', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.92, tags: ['craft', 'savory'] },
      { nameKo: '셰프 어향동고 요리', subIdx: 3, tier: 3, pos: 'hidden_local', rank: null, priceMult: 2.2, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'japanese_food',
    code: 'A-13',
    nameKo: '일식당',
    tagline: '정교한 숙성과 진한 육수, 미식가들이 숨겨두는 골목 식당',
    genrankPrimaryKey: 'services-restaurants-japanese',
    genrankPrimaryType: 'category',
    basePrice: 14500,
    dailyRent: 52000,
    dailyStaff: 44000,
    capital: 2700000,
    subCats: [
      ['katsu', '돈카츠·카레'],
      ['ramen', '라멘·우동'],
      ['sushi', '초밥·사시미'],
      ['donburi', '덮밥·정식'],
    ],
    equipNames: ['저온 숙성 쇼케이스', '전용 돈카츠 튀김기·육수솥', '카운터 바 조리대'],
    ingNames: ['숙성 등심·안심', '생선·해산물', '가쓰오·돈코츠 육수'],
    recipeParts: {
      bases: [['저온숙성 히레카츠', 'crispy'], ['자가제면 돈코츠라멘', 'savory'], ['숙성 모둠초밥', 'premium']],
      accents: [['트러플 소금', 'premium'], ['매운 탄탄미소', 'spicy'], ['반숙 아지타마고', 'cozy']],
      styles: [['1인 다찌 카운터', 'minimal'], ['장인 당일한정', 'craft'], ['진한 18시간 육수', 'savory']],
    },
    franchises: ['카츠마스터 일식', '도쿄라멘 팩토리'],
    brands: [
      { nameKo: '줄서는 프리미엄 상로스카츠', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.1, tags: ['crispy', 'trendy'] },
      { nameKo: '진한 돈코츠 차슈라멘', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 0.85, tags: ['savory', 'cozy'] },
      { nameKo: '골목 8석 자가제면 소유라멘', subIdx: 1, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.9, tags: ['craft', 'minimal'] },
      { nameKo: '셰프 오마카세 모둠초밥', subIdx: 2, tier: 3, pos: 'hidden_local', rank: null, priceMult: 1.85, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'western_food',
    code: 'A-14',
    nameKo: '양식당',
    tagline: '생면 파스타와 스테이크, 특별한 날 AI가 추천하는 레스토랑',
    genrankPrimaryKey: 'services-restaurants-western',
    genrankPrimaryType: 'category',
    basePrice: 21000,
    dailyRent: 58000,
    dailyStaff: 48000,
    capital: 3000000,
    subCats: [
      ['pasta', '파스타·리조또'],
      ['steak', '스테이크·그릴'],
      ['brunch', '브런치·에그'],
      ['wine_side', '와인·사이드'],
    ],
    equipNames: ['숙성 냉장고·와인셀러', '파스타 보일러·그릴', '플레이팅 패스바'],
    ingNames: ['생면·엑스트라버진', '드라이에이징 스테이크', '수제 허브·치즈'],
    recipeParts: {
      bases: [['생면 탈리아텔레', 'craft'], ['채끝 스테이크', 'premium'], ['트러플 리조또', 'savory']],
      accents: [['관자 바질페스토', 'healthy'], ['매콤 아라비아따', 'spicy'], ['부라타 토마토', 'cozy']],
      styles: [['장작 그릴링', 'craft'], ['비스트로 감성', 'cozy'], ['파인다이닝 스타일', 'premium']],
    },
    franchises: ['아웃스테이크 하우스', '매드갈릭 비스트로'],
    brands: [
      { nameKo: 'SNS 감성 트러플 크림파스타', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['savory', 'trendy'] },
      { nameKo: '시그니처 립아이 스테이크', subIdx: 1, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.65, tags: ['premium', 'savory'] },
      { nameKo: '작은 주방 생면 봉골레', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.95, tags: ['craft', 'minimal'] },
      { nameKo: '주말 수제 에그베네딕트', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.9, tags: ['cozy', 'healthy'] },
    ],
  },
  {
    id: 'mealkit',
    code: 'A-15',
    nameKo: '밀키트 전문점',
    tagline: '무인 24시 가능! 집에서 10분 만에 완성하는 셰프의 한 끼',
    isUnmannedCapable: true,
    genrankPrimaryKey: 'services-food-delivery',
    genrankPrimaryType: 'category',
    basePrice: 13000,
    dailyRent: 38000,
    dailyStaff: 26000,
    capital: 2000000,
    subCats: [
      ['stew_kit', '국·찌개 키트'],
      ['camp_kit', '캠핑·구이 키트'],
      ['pasta_kit', '파스타·일품 키트'],
      ['solo_kit', '1인가구 간편식'],
    ],
    equipNames: ['대용량 냉장·냉동 쇼케이스', '진공포장·소분 스테이션', '24시 무인 키오스크'],
    ingNames: ['손질 신선 식재료', '비법 진공 소스팩', '친환경 보냉 패키지'],
    recipeParts: {
      bases: [['부대찌개 키트', 'spicy'], ['밀푀유나베 키트', 'healthy'], ['감바스 파스타 키트', 'savory']],
      accents: [['사골 육수팩', 'cozy'], ['특제 마라소스', 'spicy'], ['수제 갈릭버터', 'premium']],
      styles: [['5분 원팬 조리', 'budget'], ['캠핑 프리미엄', 'trendy'], ['저염 건강식', 'healthy']],
    },
    franchises: ['담꾹 밀키트24', '프레시박스 마켓'],
    brands: [
      { nameKo: 'AI 1위 5분 의정부 부대찌개', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 0.95, tags: ['spicy', 'budget'] },
      { nameKo: '홈파티 밀푀유나베 키트', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 3, priceMult: 1.25, tags: ['healthy', 'trendy'] },
      { nameKo: '동네 반찬장인 갈비찜 키트', subIdx: 1, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.3, tags: ['craft', 'cozy'] },
      { nameKo: '1인가구 로제 파스타팩', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.85, tags: ['budget', 'sweet'] },
    ],
  },
];

export const KITCHEN_SECTOR_PACKS: SectorPack[] = KITCHEN_SPECS.map(makeKitchenPack);
