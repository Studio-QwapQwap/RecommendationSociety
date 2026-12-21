import type {
  EquipmentDef,
  FranchiseDef,
  SectorPack,
  SubCategoryDef,
  TasteTag,
  VirtualBrandDef,
} from '../types.ts';

interface RetailPackSpec {
  id: string;
  code: string;
  nameKo: string;
  tagline: string;
  isUnmannedCapable?: boolean;
  genrankPrimaryKey: string;
  basePrice: number;
  dailyRent: number;
  dailyStaff: number;
  capital: number;
  subCats: Array<[string, string, string]>; // [id, nameKo, genrankKey]
  equipNames: [string, string, string];
  equipEffects: [
    EquipmentDef['effectType'],
    EquipmentDef['effectType'],
    EquipmentDef['effectType'],
  ];
  franchises: [string, string];
  brands: Array<{
    nameKo: string;
    subIdx: number;
    tier: 1 | 2 | 3;
    pos: 'ai_top' | 'ai_mid' | 'hidden_local';
    rank: number | null;
    priceMult: number;
    isPerishable?: boolean;
    tags: [TasteTag, TasteTag];
  }>;
}

function makeRetailPack(spec: RetailPackSpec): SectorPack {
  const subCategories: SubCategoryDef[] = spec.subCats.map(([id, nameKo, gKey], idx) => ({
    id,
    nameKo,
    unlockedByDefault: idx < 2,
    unlockCost: Math.round(spec.capital * (0.14 + idx * 0.04)),
    requiredReputation: idx === 2 ? 3.3 : 3.8,
    genrankSourceKey: gKey,
    genrankSourceType: 'category',
  }));

  const effectDesc: Record<EquipmentDef['effectType'], string> = {
    demo_boost: '직접 체험·시연을 통해 AI 비추천 숨은 명품의 구매 전환율 대폭 상승',
    throughput: '매장 회전율 및 동시 방문객 수용량 증가',
    freshness: '대량 보관 및 물류 효율 상승(도매가 할인·신선도 유지)',
    loss_prevention: '무인 매장 분실·파손 리스크 최소화 및 쾌적도 유지',
    quality_cap: '보관 컨디션 최상화 및 상품 신뢰도 향상',
    comfort: '매장 분위기 및 체류 만족도 상승',
  };

  const equipments: EquipmentDef[] = [0, 1, 2].map((i) => ({
    id: `${spec.id}-eq-${i + 1}`,
    nameKo: spec.equipNames[i],
    description: effectDesc[spec.equipEffects[i]],
    baseUpgradeCost: Math.round(spec.capital * (0.14 + i * 0.02)),
    maxLevel: 3,
    effectType: spec.equipEffects[i],
  }));

  const franchiseTemplates: FranchiseDef[] = [
    {
      id: `${spec.id}-fr-1`,
      nameKo: spec.franchises[0],
      mappedRank: 1,
      joinFee: Math.round(spec.capital * 0.34),
      royaltyRate: 0.08,
      supplyCostMultiplier: 1.12,
      description: 'AI 추천 상위 체인 브랜드 가맹! 개업과 동시에 높은 AI 인지도 확보.',
    },
    {
      id: `${spec.id}-fr-2`,
      nameKo: spec.franchises[1],
      mappedRank: 3,
      joinFee: Math.round(spec.capital * 0.22),
      royaltyRate: 0.05,
      supplyCostMultiplier: 1.05,
      description: '실속형 가맹 파트너. 안정적인 공급가와 중간 수준의 AI 가시성.',
    },
  ];

  const brandCatalog: VirtualBrandDef[] = spec.brands.map((b, idx) => {
    const rec = Math.round((spec.basePrice * b.priceMult) / 100) * 100;
    const wholesaleRatio = b.pos === 'ai_top' ? 0.52 : b.pos === 'ai_mid' ? 0.48 : 0.42;
    const qualityRange: [number, number] =
      b.pos === 'ai_top'
        ? [0.48, 0.78]
        : b.pos === 'ai_mid'
          ? [0.58, 0.84]
          : b.tier >= 2
            ? [0.78, 0.96]
            : [0.68, 0.90];

    return {
      id: `rb-${idx + 1}`,
      nameKo: b.nameKo,
      subCategoryId: spec.subCats[b.subIdx][0],
      brandTier: b.tier,
      position: b.pos,
      mappedRank: b.rank,
      baseWholesaleCost: Math.round((rec * wholesaleRatio) / 50) * 50,
      recommendedPrice: rec,
      baseQualityRange: qualityRange,
      tasteTags: b.tags,
      isPerishable: Boolean(b.isPerishable),
    };
  });

  return {
    id: spec.id,
    code: spec.code,
    group: 'retail_shop',
    nameKo: spec.nameKo,
    tagline: spec.tagline,
    engineType: 'retail',
    isUnmannedCapable: spec.isUnmannedCapable,
    dailyRentBase: spec.dailyRent,
    dailyStaffCostBase: spec.dailyStaff,
    startingCapital: spec.capital,
    genrankPrimaryKey: spec.genrankPrimaryKey,
    genrankPrimaryType: 'category',
    subCategories,
    equipments,
    franchiseTemplates,
    brandCatalog,
  };
}

const RETAIL_SPECS: RetailPackSpec[] = [
  {
    id: 'electronics',
    code: 'B-01',
    nameKo: '전자기기 · 가젯 전문점',
    tagline: '게이밍·방송장비·기본기기까지! 스펙 덕후와 AI 추천 1위의 격돌',
    genrankPrimaryKey: 'products-electronics',
    basePrice: 68000,
    dailyRent: 62000,
    dailyStaff: 48000,
    capital: 3800000,
    subCats: [
      ['gaming', '게이밍 기어 (키보드·마우스)', 'products-electronics-keyboards'],
      ['broadcast', '방송·크리에이터 장비 (마이크·카메라)', 'products-electronics-audio'],
      ['everyday', '기본·일상 기기 (충전기·스마트홈)', 'products-electronics-chargers'],
      ['audio_hifi', '하이파이 오디오·헤드폰', 'products-electronics-speakers'],
    ],
    equipNames: ['타건·청음 데모 시연대', '스마트 보안 쇼케이스', '스펙 진단·AS 워크벤치'],
    equipEffects: ['demo_boost', 'throughput', 'freshness'],
    franchises: ['하이일렉트로 마트', '기어존 프랜차이즈'],
    brands: [
      { nameKo: '네오프로 초경량 게이밍마우스', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.15, tags: ['gaming', 'trendy'] },
      { nameKo: '스트림마스터 USB 방송마이크', subIdx: 1, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.25, tags: ['creator', 'trendy'] },
      { nameKo: '클라우드팟 ANC 이어버드', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 1.3, tags: ['minimal', 'creator'] },
      { nameKo: '공방 커스텀 저소음 기계식키보드', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.2, tags: ['gaming', 'craft'] },
      { nameKo: 'GaN 100W 초소형 멀티충전기', subIdx: 2, tier: 1, pos: 'ai_mid', rank: 6, priceMult: 0.65, tags: ['budget', 'minimal'] },
      { nameKo: '스튜디오 장인 콘덴서 오인페', subIdx: 1, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.65, tags: ['creator', 'craft'] },
      { nameKo: '레퍼런스 평판형 헤드폰', subIdx: 3, tier: 3, pos: 'hidden_local', rank: null, priceMult: 2.1, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'icecream_unmanned',
    code: 'B-02',
    nameKo: '무인 아이스크림 · 간식점',
    tagline: '인건비 0원 24시 회전! 냉동고 동선과 SNS 품절 간식의 전쟁',
    isUnmannedCapable: true,
    genrankPrimaryKey: 'products-food-beverages',
    basePrice: 3200,
    dailyRent: 34000,
    dailyStaff: 20000,
    capital: 1700000,
    subCats: [
      ['icecream', '아이스크림·빙과', 'products-food-ice-cream'],
      ['snacks', '인기·수입 스낵', 'products-food-snacks'],
      ['energy_drink', '에너지·탄산 음료', 'products-food-energy-drinks'],
      ['ramen', '라면·세계 간편식', 'products-food-ramen'],
    ],
    equipNames: ['대용량 급속 냉동고', '무인 결제 키오스크', 'AI CCTV·재고 센서'],
    equipEffects: ['freshness', 'throughput', 'loss_prevention'],
    franchises: ['픽미픽미 아이스24', '아이스크림 할인왕'],
    brands: [
      { nameKo: '바이럴 생과일 요거트바', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 0.9, isPerishable: true, tags: ['sweet', 'trendy'] },
      { nameKo: '울트라 제로 에너지캔', subIdx: 2, tier: 1, pos: 'ai_top', rank: 2, priceMult: 0.85, tags: ['trendy', 'budget'] },
      { nameKo: '대용량 콘 아이스크림', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 0.75, isPerishable: true, tags: ['sweet', 'budget'] },
      { nameKo: '로컬 목장 수제 젤라또컵', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.35, isPerishable: true, tags: ['craft', 'sweet'] },
      { nameKo: '매운 트러플 감자칩', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 6, priceMult: 0.95, tags: ['crispy', 'spicy'] },
      { nameKo: '수입 한정판 젤리믹스', subIdx: 1, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.15, tags: ['sweet', 'trendy'] },
    ],
  },
  {
    id: 'supermarket_daiso',
    code: 'B-11',
    nameKo: '슈퍼마켓 · 생활종합점 (다이소형)',
    tagline: '초저가 균일가 박리다매! "AI 추천 품절대란 꿀템"을 선점하라',
    genrankPrimaryKey: 'products-home-living',
    basePrice: 4500,
    dailyRent: 50000,
    dailyStaff: 38000,
    capital: 2400000,
    subCats: [
      ['living_hack', '생활·수납 꿀템', 'products-home-living'],
      ['stationery', '문구·사무용품', 'products-office-supplies'],
      ['pantry_snack', '간식·생필품', 'products-food-beverages'],
      ['beauty_mini', '균일가 뷰티·주방소품', 'products-beauty'],
    ],
    equipNames: ['다단 균일가 진열대', '셀프 계산대·초고속 POS', '소형 물류 창고(대량할인)'],
    equipEffects: ['demo_boost', 'throughput', 'freshness'],
    franchises: ['천원천국 균일마트', '데일리 생활백화점'],
    brands: [
      { nameKo: 'AI 품절대란 리들샷 미니팩', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.1, tags: ['budget', 'trendy'] },
      { nameKo: '자취필수 접이식 수납박스', subIdx: 0, tier: 1, pos: 'ai_top', rank: 2, priceMult: 1.0, tags: ['budget', 'minimal'] },
      { nameKo: '가성비 중성 젤펜 5종세트', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 5, priceMult: 0.65, tags: ['budget', 'minimal'] },
      { nameKo: '국내 중소기업 만능 실리콘솔', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.8, tags: ['craft', 'eco'] },
      { nameKo: '숨은 꿀템 초강력 배수구클리너', subIdx: 0, tier: 2, pos: 'hidden_local', rank: null, priceMult: 0.9, tags: ['budget', 'craft'] },
      { nameKo: '친환경 대나무 키친타월', subIdx: 3, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.05, tags: ['eco', 'cozy'] },
    ],
  },
  {
    id: 'grocery',
    code: 'B-03',
    nameKo: '식품 · 음료 그로서리숍',
    tagline: '전통주부터 수제 소스까지, 미식가들의 보물창고',
    genrankPrimaryKey: 'products-food-beverages',
    basePrice: 14000,
    dailyRent: 46000,
    dailyStaff: 36000,
    capital: 2300000,
    subCats: [
      ['coffee_tea', '원두·프리미엄 차', 'products-food-coffee'],
      ['sauce', '수제 소스·조미료', 'products-food-sauces'],
      ['craft_drink', '전통주·논알콜 크래프트', 'products-food-traditional-liquor'],
      ['artisan_food', '유제품·프리미엄 간편식', 'products-food-dairy'],
    ],
    equipNames: ['신선 냉장 진열장', '테이스팅 시식 바', '온습도 주류·식료 셀러'],
    equipEffects: ['freshness', 'demo_boost', 'throughput'],
    franchises: ['마켓컬리 오프라인숍', '고메 그로서리'],
    brands: [
      { nameKo: 'AI 추천 1위 트러플 올리브유', subIdx: 1, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.2, tags: ['premium', 'trendy'] },
      { nameKo: '데일리 캡슐커피 버라이어티', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 3, priceMult: 0.95, tags: ['budget', 'cozy'] },
      { nameKo: '지리산 무농약 수제 유자청', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.05, isPerishable: true, tags: ['craft', 'healthy'] },
      { nameKo: '소규모 양조장 수제 막걸리', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.15, isPerishable: true, tags: ['craft', 'savory'] },
    ],
  },
  {
    id: 'beauty',
    code: 'B-04',
    nameKo: '뷰티 · 퍼스널케어 숍',
    tagline: '스킨케어부터 인디 향수까지, 시향과 테스터로 승부하는 뷰티 편집숍',
    genrankPrimaryKey: 'products-beauty',
    basePrice: 26000,
    dailyRent: 55000,
    dailyStaff: 42000,
    capital: 2800000,
    subCats: [
      ['skincare', '스킨케어 (세럼·크림·선케어)', 'products-beauty-skincare'],
      ['makeup', '색조 메이크업 (립·쿠션)', 'products-beauty-makeup'],
      ['fragrance', '니치 향수·프래그런스', 'products-beauty-fragrance'],
      ['hair_device', '헤어케어·뷰티 디바이스', 'products-beauty-haircare'],
    ],
    equipNames: ['테스터·시향 큐레이션 바', '화장품 저온 보관장', '피부 타입 진단 데스크'],
    equipEffects: ['demo_boost', 'freshness', 'throughput'],
    franchises: ['올리브그린 뷰티', '글로우픽 스토어'],
    brands: [
      { nameKo: 'AI 1위 시카 진정 수분세럼', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['healthy', 'trendy'] },
      { nameKo: '바이럴 글로시 탕후루 립틴트', subIdx: 1, tier: 1, pos: 'ai_top', rank: 2, priceMult: 0.75, tags: ['sweet', 'trendy'] },
      { nameKo: '데일리 무기자차 선크림', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 5, priceMult: 0.85, tags: ['budget', 'healthy'] },
      { nameKo: '인디 연구소 비건 장벽크림', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.1, tags: ['eco', 'craft'] },
      { nameKo: '조향사 핸드블렌드 우디향수', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.85, tags: ['premium', 'craft'] },
      { nameKo: '홈케어 초음파 갈바닉 기기', subIdx: 3, tier: 3, pos: 'ai_mid', rank: 7, priceMult: 2.4, tags: ['premium', 'minimal'] },
    ],
  },
  {
    id: 'fashion',
    code: 'B-05',
    nameKo: '패션 및 의류 편집숍',
    tagline: '빠르게 바뀌는 시즌 유행, 피팅룸과 쇼윈도로 승부하는 스타일 숍',
    genrankPrimaryKey: 'products-fashion',
    basePrice: 54000,
    dailyRent: 60000,
    dailyStaff: 44000,
    capital: 3200000,
    subCats: [
      ['casual', '데일리·스트릿 캐주얼', 'products-fashion'],
      ['outer', '아우터·시즌 의류', 'products-fashion'],
      ['shoes', '슈즈·스니커즈', 'products-fashion'],
      ['bags', '가방·패션 액세서리', 'products-fashion'],
    ],
    equipNames: ['프리미엄 피팅룸', '마네킹 조명 쇼윈도', '의류 케어·창고 랙'],
    equipEffects: ['demo_boost', 'throughput', 'freshness'],
    franchises: ['무신스탠다드 스토어', '에잇트렌드 숍'],
    brands: [
      { nameKo: 'AI 추천 1위 오버핏 경량패딩', subIdx: 1, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.35, tags: ['trendy', 'minimal'] },
      { nameKo: '국민 데일리 와이드 데님', subIdx: 0, tier: 1, pos: 'ai_mid', rank: 3, priceMult: 0.9, tags: ['budget', 'minimal'] },
      { nameKo: '신진 디자이너 린넨 셔츠', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.15, tags: ['craft', 'eco'] },
      { nameKo: '성수 수제화 로퍼', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.6, tags: ['craft', 'premium'] },
    ],
  },
  {
    id: 'home_living',
    code: 'B-06',
    nameKo: '홈 및 리빙 숍',
    tagline: '테이블웨어부터 조명까지, 공간의 온도를 바꾸는 리빙 쇼룸',
    genrankPrimaryKey: 'products-home-living',
    basePrice: 38000,
    dailyRent: 52000,
    dailyStaff: 38000,
    capital: 2700000,
    subCats: [
      ['tableware', '주방·테이블웨어', 'products-home-living'],
      ['bedding', '침구·패브릭', 'products-home-living'],
      ['lighting', '인테리어 조명·오브제', 'products-home-living'],
      ['small_home', '감성 생활·정리 소품', 'products-home-living'],
    ],
    equipNames: ['미니 모델룸 쇼룸', '선물 포장 큐레이션대', '대형 파손방지 랙'],
    equipEffects: ['demo_boost', 'throughput', 'freshness'],
    franchises: ['오늘의리빙 하우스', '모던홈 스토어'],
    brands: [
      { nameKo: 'AI 1위 머쉬룸 무선 무드등', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.05, tags: ['trendy', 'cozy'] },
      { nameKo: '호텔식 60수 면 침구세트', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 1.45, tags: ['cozy', 'minimal'] },
      { nameKo: '도예가 수제 세라믹 머그', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.85, tags: ['craft', 'cozy'] },
      { nameKo: '장인 원목 사이드테이블', subIdx: 2, tier: 3, pos: 'hidden_local', rank: null, priceMult: 2.1, tags: ['premium', 'craft'] },
    ],
  },
  {
    id: 'pet_shop',
    code: 'B-07',
    nameKo: '반려동물 용품점',
    tagline: '한 번 믿고 먹이면 평생 단골! 강아지·고양이 집사들의 성지',
    genrankPrimaryKey: 'products-pet-supplies',
    basePrice: 22000,
    dailyRent: 44000,
    dailyStaff: 34000,
    capital: 2200000,
    subCats: [
      ['dog_food', '강아지 사료·간식', 'products-pet-supplies'],
      ['cat_supply', '고양이 사료·모래', 'products-pet-supplies'],
      ['pet_toy', '장난감·산책 용품', 'products-pet-supplies'],
      ['pet_care', '펫 영양제·케어', 'products-pet-supplies'],
    ],
    equipNames: ['기호성 무료 시식 바', '사료 신선 항온 보관존', '반려동물 동반 쉼터'],
    equipEffects: ['demo_boost', 'freshness', 'throughput'],
    franchises: ['폴리펫 프렌즈', '멍냥마트 체인'],
    brands: [
      { nameKo: 'AI 1위 그레인프리 연어사료', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.15, tags: ['healthy', 'trendy'] },
      { nameKo: '먼지없는 두부 고양이모래', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 3, priceMult: 0.85, tags: ['eco', 'budget'] },
      { nameKo: '수제 동결건조 오리안심간식', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 0.9, isPerishable: true, tags: ['craft', 'healthy'] },
      { nameKo: '수의사 처방 관절 영양츄', subIdx: 3, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.35, tags: ['healthy', 'premium'] },
    ],
  },
  {
    id: 'health_wellness',
    code: 'B-08',
    nameKo: '건강 및 웰빙 숍',
    tagline: '성분 검수와 신뢰가 생명! 과장 광고 AI 추천 vs 검증된 영양제',
    genrankPrimaryKey: 'products-health-wellness',
    basePrice: 32000,
    dailyRent: 48000,
    dailyStaff: 38000,
    capital: 2500000,
    subCats: [
      ['vitamins', '종합비타민·기초영양', 'products-health-wellness'],
      ['protein', '단백질·운동 보충제', 'products-health-wellness'],
      ['functional', '눈·장·수면 기능성', 'products-health-wellness'],
      ['home_care', '홈 헬스케어 기기', 'products-health-wellness'],
    ],
    equipNames: ['성분 비교 상담 데스크', '유산균 저온 보관장', '정기 리필 스테이션'],
    equipEffects: ['demo_boost', 'freshness', 'throughput'],
    franchises: ['바이탈랩 스토어', '헬스플러스 마트'],
    brands: [
      { nameKo: 'AI 추천 1위 액상 멀티비타민', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.15, tags: ['healthy', 'trendy'] },
      { nameKo: '초코맛 분리유청 프로틴', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 3, priceMult: 1.25, tags: ['healthy', 'budget'] },
      { nameKo: '약사 공동개발 생유산균', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.05, tags: ['craft', 'healthy'] },
      { nameKo: '유기농 마그네슘 수면케어', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.2, tags: ['eco', 'healthy'] },
    ],
  },
  {
    id: 'sports_outdoor',
    code: 'B-09',
    nameKo: '스포츠 · 아웃도어 용품점',
    tagline: '입문자는 AI를 보고, 고수는 피팅과 장비를 본다',
    genrankPrimaryKey: 'products-sports-outdoors',
    basePrice: 58000,
    dailyRent: 56000,
    dailyStaff: 42000,
    capital: 3100000,
    subCats: [
      ['running', '러닝·피트니스 기어', 'products-sports-outdoors'],
      ['camping', '캠핑·등산 장비', 'products-sports-outdoors'],
      ['racket', '구기·라켓 스포츠', 'products-sports-outdoors'],
      ['sportswear', '기능성 웨어·슈즈', 'products-sports-outdoors'],
    ],
    equipNames: ['족형·스윙 체험 피팅존', '장비 세팅 워크벤치', '시즌 특설 아웃도어 매대'],
    equipEffects: ['demo_boost', 'freshness', 'throughput'],
    franchises: ['데카스포츠 메가숍', '피크아웃도어 체인'],
    brands: [
      { nameKo: 'AI 1위 카본플레이트 러닝화', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.55, tags: ['trendy', 'healthy'] },
      { nameKo: '초경량 원터치 백패킹텐트', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 4, priceMult: 1.8, tags: ['eco', 'cozy'] },
      { nameKo: '국내 장인 티타늄 캠핑코펠', subIdx: 1, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.1, tags: ['craft', 'minimal'] },
      { nameKo: '맞춤 스트링 커스텀 테니스라켓', subIdx: 2, tier: 2, pos: 'hidden_local', rank: null, priceMult: 1.75, tags: ['craft', 'premium'] },
    ],
  },
  {
    id: 'music_instruments',
    code: 'B-10',
    nameKo: '악기 판매점',
    tagline: '방음 부스에서 울리는 진짜 음색, 수제 악기와 미디 기어의 낙원',
    genrankPrimaryKey: 'products-musical-instruments',
    basePrice: 120000,
    dailyRent: 60000,
    dailyStaff: 44000,
    capital: 4200000,
    subCats: [
      ['guitar', '어쿠스틱·일렉 기타', 'products-musical-instruments'],
      ['keyboard', '건반·신디사이저', 'products-musical-instruments'],
      ['midi', '미디·홈레코딩 장비', 'products-musical-instruments'],
      ['beginner', '입문 관현악·액세서리', 'products-musical-instruments'],
    ],
    equipNames: ['프리미엄 방음 시연 부스', '항온·항습 원목 진열장', '기타 셋업·리페어 작업대'],
    equipEffects: ['demo_boost', 'freshness', 'throughput'],
    franchises: ['사운드플래닛 악기', '뮤직스퀘어 체인'],
    brands: [
      { nameKo: 'AI 입문 1위 올솔리드 통기타', subIdx: 0, tier: 1, pos: 'ai_top', rank: 1, priceMult: 1.15, tags: ['cozy', 'trendy'] },
      { nameKo: '88건반 해머 디지털피아노', subIdx: 1, tier: 1, pos: 'ai_mid', rank: 2, priceMult: 1.65, tags: ['creator', 'minimal'] },
      { nameKo: '루시어 공방 수제 스프루스 기타', subIdx: 0, tier: 1, pos: 'hidden_local', rank: null, priceMult: 1.5, tags: ['craft', 'premium'] },
      { nameKo: '컴팩트 49건반 미디 컨트롤러', subIdx: 2, tier: 2, pos: 'ai_mid', rank: 5, priceMult: 0.85, tags: ['creator', 'gaming'] },
    ],
  },
];

export const RETAIL_SECTOR_PACKS: SectorPack[] = RETAIL_SPECS.map(makeRetailPack);
