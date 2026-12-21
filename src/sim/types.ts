export type GameMode = 'standard_28' | 'quick_14' | 'endless';
export type MarketMode = 'historical_replay' | 'free_sandbox';
export type StartupType = 'franchise' | 'independent';
export type EngineType = 'kitchen' | 'retail' | 'space';
export type SectorGroup = 'food_kitchen' | 'retail_shop' | 'space_service';

export type AiSurfaceId =
  | 'chatgpt'
  | 'naver_briefing'
  | 'naver_aitab'
  | 'claude'
  | 'gemini'
  | 'google_aio';

export type DataSourceStatus = 'LIVE' | 'CACHED' | 'SIMULATION_FALLBACK';

export type WeatherType = 'sunny' | 'rainy' | 'hype_storm';
export type DayPhase = 'morning' | 'open' | 'night' | 'event' | 'ending';
export type ShelfSlot = 'window' | 'main' | 'curation' | 'none';
export type HypePhase = 'normal' | 'booming' | 'peaked' | 'crashing';

export type NpcArchetype =
  | 'ai_devotee'
  | 'rational'
  | 'taste_driven'
  | 'trend_chaser'
  | 'regular'
  | 'explorer';

export type TasteTag =
  | 'savory'
  | 'spicy'
  | 'sweet'
  | 'healthy'
  | 'crispy'
  | 'craft'
  | 'budget'
  | 'premium'
  | 'minimal'
  | 'gaming'
  | 'creator'
  | 'cozy'
  | 'trendy'
  | 'eco';

export interface GenRankSurfaceShare {
  surface: AiSurfaceId;
  share: number; // 0..1 normalized mention rate on this AI surface
}

export interface GenRankOriginalFact {
  rank: number;
  previousRank: number | null;
  realBrandName: string;
  score: number;
}

export interface GenRankNormalizedEntry {
  entityId?: string;
  rank: number | null; // null = explicitly unranked (미집계) vs low rank
  previousRank: number | null;
  unranked?: boolean;
  aiVisibility: number; // 0..1 normalized within same category & edition
  trendMomentum: number; // -1..+1 weekly shift + hype wave
  surfaceBias: Record<AiSurfaceId, number>;
  originalFact?: GenRankOriginalFact;
}

export interface GenRankHistoricalWeek {
  weekStart: string;
  methodologyVersion: string | null;
  isMajorMethodBreak: boolean; // true when major methodology version changed vs previous week
  entries: GenRankNormalizedEntry[];
}

export interface GenRankMarketSnapshot {
  sourceKey: string;
  sourceType: 'category' | 'question';
  regionId: string;
  weekStart: string; // YYYY-MM-DD (Sunday KST)
  previousWeek: string | null;
  methodologyVersion: string;
  status: DataSourceStatus;
  sourceAttribution: string; // Always "GenRank.com"
  sourceUrl: string;
  topCitations: string[];
  entries: GenRankNormalizedEntry[];
  historyWeeks: GenRankHistoricalWeek[];
}

export interface DeliveryBox {
  id: string;
  itemId: string;
  itemName: string;
  quantity: number;
  arrivedDay: number;
  inspected: boolean;
}

export interface StaffMember {
  id: string;
  name: string;
  role: 'stocker' | 'cashier';
  skill: number; // 1..5
  dailyWage: number;
  hiredDay: number;
}

export interface CustomerConsultPrompt {
  id: string;
  citizenId: string;
  citizenName: string;
  archetype: NpcArchetype;
  preferredAi: AiSurfaceId;
  budget: number;
  requestedItemId: string;
  requestedItemName: string;
  requestedInStock: boolean;
  hiddenAltItemId: string | null;
  hiddenAltItemName: string | null;
  purposeRevealed: boolean;
  purposeHint: string;
  resolved: boolean;
}

export interface SubCategoryDef {
  id: string;
  nameKo: string;
  unlockedByDefault: boolean;
  unlockCost: number;
  requiredReputation: number;
  genrankSourceKey: string;
  genrankSourceType: 'category' | 'question';
}

export interface EquipmentDef {
  id: string;
  nameKo: string;
  description: string;
  baseUpgradeCost: number;
  maxLevel: number;
  effectType: 'freshness' | 'quality_cap' | 'throughput' | 'demo_boost' | 'comfort' | 'loss_prevention';
}

export interface IngredientDef {
  id: string;
  nameKo: string;
  tiers: Array<{
    tier: 1 | 2 | 3;
    label: string;
    costPerUnit: number;
    qualityBonus: number; // -0.15 .. +0.25
    freshnessDays: number;
  }>;
}

export interface RecipeComponentDef {
  id: string;
  nameKo: string;
  kind: 'base' | 'accent' | 'style';
  costDelta: number;
  qualityBonus: number;
  tasteTag: TasteTag;
}

export interface MembershipPlanDef {
  id: string;
  nameKo: string;
  durationDays: number; // 1 = hourly/daily pass, 7 = weekly, 28 = monthly
  basePrice: number;
  capacityWeight: number;
  tasteTags: [TasteTag, TasteTag];
}

export interface FranchiseDef {
  id: string;
  nameKo: string;
  mappedRank: number; // Maps to GenRank rank 1..5
  joinFee: number;
  royaltyRate: number; // e.g. 0.08 = 8% of gross sales
  supplyCostMultiplier: number; // e.g. 1.15
  description: string;
}

export interface VirtualBrandDef {
  id: string;
  nameKo: string;
  subCategoryId: string;
  brandTier: 1 | 2 | 3;
  position: 'ai_top' | 'ai_mid' | 'hidden_local';
  mappedRank: number | null; // null for hidden_local (invisible to AI initially)
  baseWholesaleCost: number;
  recommendedPrice: number;
  baseQualityRange: [number, number]; // true quality sampled inside range
  tasteTags: [TasteTag, TasteTag];
  isPerishable: boolean;
}

export interface SectorPack {
  id: string;
  code: string; // e.g. A-01, B-01, C-01
  group: SectorGroup;
  nameKo: string;
  tagline: string;
  engineType: EngineType;
  isUnmannedCapable?: boolean;
  dailyRentBase: number;
  dailyStaffCostBase: number;
  startingCapital: number;
  genrankPrimaryKey: string;
  genrankPrimaryType: 'category' | 'question';
  subCategories: SubCategoryDef[];
  equipments: EquipmentDef[];
  ingredients?: IngredientDef[];
  recipeComponents?: RecipeComponentDef[];
  membershipPlans?: MembershipPlanDef[];
  franchiseTemplates: FranchiseDef[];
  brandCatalog: VirtualBrandDef[];
}

export interface ShopItemState {
  id: string;
  brandDefId: string;
  mappedEntityId?: string;
  nameKo: string;
  sectorId: string;
  subCategoryId: string;
  brandTier: 1 | 2 | 3;
  position: 'ai_top' | 'ai_mid' | 'hidden_local';
  aiVisibility: number; // 0..1
  trendMomentum: number; // -1..+1
  hypePhase: HypePhase;
  hypeDaysRemaining: number;
  surfaceBias: Record<AiSurfaceId, number>;
  originalFact?: GenRankOriginalFact;
  baseWholesaleCost: number;
  currentWholesaleCost: number;
  recommendedPrice: number;
  playerPrice: number;
  trueQuality: number; // 0..1
  inspected: boolean;
  estimatedQualityRange: [number, number];
  tasteTags: [TasteTag, TasteTag];
  stock: number;
  freshness: number; // 0..1 (1 = fresh)
  isPerishable: boolean;
  shelfSlot: ShelfSlot;
  wordOfMouth: number; // 0..1 local citizen buzz independent of AI
  isSignatureRecipe?: boolean;
  membershipDurationDays?: number;
  dailySold: number;
  totalSold: number;
}

export interface PurchaseMemory {
  day: number;
  itemId: string;
  subCategoryId: string;
  satisfaction: number; // 0..1
  wasAiDriven: boolean;
  wasCurated: boolean;
}

export interface Citizen {
  id: string;
  name: string;
  archetype: NpcArchetype;
  preferredAi: AiSurfaceId;
  aiDependency: number; // 0..1 (mutable!)
  priceSensitivity: number; // 0..1
  tasteWeight: number; // 0..1
  socialWeight: number; // 0..1
  trustWeight: number; // 0..1
  budget: number;
  tasteTags: [TasteTag, TasteTag];
  shopTrust: number; // -1..+1
  visits: number;
  isRegular: boolean;
  activeMembershipDays: number;
  memories: PurchaseMemory[];
}

export interface RivalShopState {
  nameKo: string;
  carriedItemIds: string[];
  priceRatioByItemId: Record<string, number>; // e.g. 0.98 of recommendedPrice
  marketShare: number; // 0..1
}

export type GrowthBranchType = 'none' | 'flagship' | 'franchise_2nd' | 'new_sector_annex';

export interface GrowthBranchState {
  chosen: GrowthBranchType;
  chosenDay: number | null;
  secondBranchName?: string;
  secondBranchDailyRevenue?: number;
  annexSectorId?: string;
}

export interface CurationOpportunity {
  id: string;
  citizenId: string;
  citizenName: string;
  archetype: NpcArchetype;
  hintText: string;
  aiCandidateId: string | null;
  hiddenCandidateId: string | null;
  resolved: boolean;
}

export interface SocialEventChoice {
  id: string;
  label: string;
  description: string;
  cashDelta?: number;
  algoDelta?: number;
  trustDelta?: number;
  diversityDelta?: number;
  aiVisibilityBoost?: number;
  reputationDelta?: number;
  outcomeText: string;
}

export interface SocialEvent {
  id: string;
  day: number;
  title: string;
  body: string;
  category: 'hyper_trend' | 'convenience_paradox' | 'broker' | 'local_artisan' | 'franchise_hq' | 'late_ai_irony';
  choices: SocialEventChoice[];
  resolvedChoiceId?: string;
}

export type FloorThemeId = 'warm_oak' | 'terrazzo_cream' | 'cyber_cyan' | 'vintage_checker';

export interface PlaceableDecorDef {
  id: string;
  nameKo: string;
  icon: string;
  kind: 'shelf' | 'decor';
  cost: number;
  description: string;
  trustBonus: number;
  aiAttractBonus: number;
  comfortBonus: number;
}

export interface PlacedTileObject {
  id: string;
  defId: string; // 'shelf_unit' | 'counter' | decor id
  kind: 'shelf' | 'counter' | 'decor';
  col: number; // 0..5
  row: number; // 0..2
  shelfOrder?: number; // maps 0..N to displayed items
}

export interface ShopLayoutState {
  cols: number;
  rows: number;
  floorTheme: FloorThemeId;
  unlockedThemes: FloorThemeId[];
  objects: PlacedTileObject[];
}

export interface DayTimelineEvent {
  id: string;
  hour: number; // 9.0 .. 21.0
  kind: 'buy' | 'browse_leave' | 'pass_ignored';
  citizenId: string;
  citizenName: string;
  archetype: NpcArchetype;
  isRegular: boolean;
  itemId?: string;
  itemName?: string;
  shelfIndex?: number; // 0..5 index among displayed shelves
  price?: number;
  wasAiDriven?: boolean;
  bubbleText: string;
  tone: 'positive' | 'neutral' | 'negative';
}

export interface DailyReceipt {
  day: number;
  week: number;
  weather: WeatherType;
  visitors: number;
  passersByIgnored: number; // Walked past because AI visibility = 0
  buyers: number;
  aiDrivenSales: number;
  organicRegularSales: number;
  grossRevenue: number;
  branchRevenue: number;
  cogsAndRestock: number;
  rentCost: number;
  staffCost: number;
  royaltyCost: number;
  spoilageLoss: number;
  netProfit: number;
  endingCash: number;
  reputation: number;
  regularCount: number;
  aiVisibilityMeter: number;
  belovedMeter: number;
  cityDiversityIndex: number;
  topReviews: Array<{ citizenName: string; text: string; tone: 'positive' | 'neutral' | 'negative' }>;
  timeline: DayTimelineEvent[];
}

export type EndingId =
  | 'algorithm_crown'
  | 'unmapped_beloved'
  | 'coexistence_curator'
  | 'vanished_shop'
  | 'made_the_ranking';

export interface EndingResult {
  id: EndingId;
  titleKo: string;
  subtitleKo: string;
  epilogueKo: string;
  dayReached: number;
  finalCash: number;
  finalReputation: number;
  regularCount: number;
  aiVisibilityMeter: number;
  belovedMeter: number;
  cityDiversityIndex: number;
  canContinueEndless: boolean;
}

export interface QuarterlyChronicle {
  quarter: number;
  day: number;
  headline: string;
  summary: string;
  cityDiversityIndex: number;
  aiVisibilityMeter: number;
  belovedMeter: number;
}

export interface GameState {
  seed: number;
  mode: GameMode;
  marketMode: MarketMode;
  useTestMarketData?: boolean;
  trendLockedDay: number;
  historicalWeekCursor: number; // index into snapshot.historyWeeks (1 real week = 1 game day!)
  activeEditionWeek: string;
  activeMethodologyVersion: string;
  methodologyBreakNotice: string | null;
  snapshotVersionTag: string;
  settlementDay: number | null; // 28, 14, or null for endless
  endlessContinued: boolean;
  day: number;
  week: number;
  phase: DayPhase;
  sectorId: string;
  startupType: StartupType;
  franchiseId: string | null;
  shopName: string;
  shopLevel: 1 | 2 | 3;
  isUnmannedMode: boolean;

  cash: number;
  reputation: number; // 1.0 .. 5.0
  sectorMastery: number; // 0..100 (unlocks Tier 2 & Tier 3 brands)
  actionPoints: number;
  maxActionPoints: number;

  unlockedSubCategoryIds: string[];
  equipmentLevels: Record<string, number>;
  ingredientTiers: Record<string, 1 | 2 | 3>; // Type A kitchen
  comfortScore: number; // Type C space (0..1)
  activeSubscriberCount: number; // Type C space
  signatureRecipeCount: number;

  // Physical delivery boxes waiting outside & hired employees
  deliveryBoxes: DeliveryBox[];
  staff: StaffMember[];
  reservedOrderCount: number;

  items: ShopItemState[];
  citizens: Citizen[];
  rival: RivalShopState;
  growthBranch: GrowthBranchState;

  // Dual thematic gauges + axes
  algoAlignment: number; // -100 (independent) .. +100 (algorithm-aligned)
  trustOrientation: number; // -100 (short-term profit) .. +100 (long-term trust)
  aiVisibilityMeter: number; // 0..100 ("추천받는 정도")
  belovedMeter: number; // 0..100 ("사랑받는 정도")
  cityDiversityIndex: number; // 0..100
  weather: WeatherType;

  // GenRank metadata
  marketSnapshots: Record<string, GenRankMarketSnapshot>;
  activeHypeBanner: string;

  // Interactive Shop Floor Layout & Decorating
  layout: ShopLayoutState;

  // Daily interactive queues & history
  curationQueue: CurationOpportunity[];
  pendingEvent: SocialEvent | null;
  triggeredEventIds: string[];
  receipts: DailyReceipt[];
  chronicles: QuarterlyChronicle[];
  ending: EndingResult | null;
}
