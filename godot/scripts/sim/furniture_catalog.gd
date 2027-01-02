class_name FurnitureCatalog
## Every piece of furniture in one table: edit the numbers here, nothing else needs to change.
## Sizes, slots and costs of the shelf_* pieces and listening_stand are PROVISIONAL (not confirmed yet).
##
## size   floor tiles taken when facing forward (shelves and rugs swap both numbers when turned)
## slots  how many different products a shelf displays
## place  "" anywhere | "wall" against a wall | "window" front row by the windows | "counter" next to the counter
## A new size also needs a sprite of about that width, see art_src/build_sprites.py.

const PIECES := [
	{"id": "shelf_unit", "name_ko": "기본 진열대", "kind": "shelf", "size": Vector2i(4, 1), "slots": 4, "place": "", "cost": 240000, "desc": "어디에나 무난하게 놓는 2단 진열대"},
	{"id": "shelf_wall", "name_ko": "벽 선반", "kind": "shelf", "size": Vector2i(3, 1), "slots": 6, "place": "wall", "cost": 260000, "desc": "벽에 붙이는 키 큰 선반"},
	{"id": "shelf_low", "name_ko": "낮은 매대", "kind": "shelf", "size": Vector2i(2, 1), "slots": 3, "place": "", "cost": 140000, "desc": "비싸서 내려놓은 손님이 다음으로 먼저 봅니다"},
	{"id": "shelf_double", "name_ko": "양면 매대", "kind": "shelf", "size": Vector2i(3, 2), "slots": 12, "place": "", "cost": 420000, "desc": "앞뒤로 6종씩, 가장 많이 담는 매대"},
	{"id": "shelf_round", "name_ko": "원형 평대", "kind": "shelf", "size": Vector2i(2, 2), "slots": 4, "place": "", "cost": 220000, "desc": "둘러보는 손님의 눈에 더 잘 띕니다"},
	{"id": "shelf_glass", "name_ko": "유리 진열장", "kind": "shelf", "size": Vector2i(2, 1), "slots": 2, "place": "", "cost": 300000, "desc": "조금 비싸도 손님이 이해합니다"},
	{"id": "shelf_window", "name_ko": "창가 진열대", "kind": "shelf", "size": Vector2i(2, 1), "slots": 2, "place": "window", "cost": 180000, "desc": "창문 앞에 놓으면 지나가던 사람이 보고 들어옵니다"},
	{"id": "shelf_hook", "name_ko": "계산대 옆 걸이", "kind": "shelf", "size": Vector2i(1, 1), "slots": 2, "place": "counter", "cost": 60000, "desc": "계산하던 손님이 5만 원 이하 상품을 하나 더 집습니다"},
	{"id": "listening_stand", "name_ko": "청음대", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 200000, "desc": "팔지 않는 체험대. 손님이 멈춰서 들어 봅니다"},
	{"id": "typing_stand", "name_ko": "타건 체험대", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 200000, "desc": "팔지 않는 체험대. 손님이 멈춰서 두드려 봅니다", "corner": "gaming"},
	{"id": "photo_booth", "name_ko": "촬영 체험 공간", "kind": "decor", "size": Vector2i(2, 2), "place": "", "cost": 300000, "desc": "팔지 않는 체험 공간. 손님이 배경 앞에서 카메라를 써 봅니다", "corner": "studio"},
	{"id": "repair_bench", "name_ko": "수리 작업대", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 350000, "desc": "겉모습 장식. 손님이 멈춰서 구경합니다", "corner": "daily"},
	{"id": "table_set", "name_ko": "식탁과 의자", "kind": "table", "size": Vector2i(3, 2), "place": "", "cost": 120000, "desc": "한 팀이 앉습니다. 식탁이 늘면 손님도 조금 늘어납니다", "sector": ["chicken", "coffee", "pizza", "burger", "tteok"]},
	{"id": "kit_fryer", "name_ko": "튀김기", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 350000, "desc": "한 번에 두 마리를 튀깁니다", "sector": ["chicken"]},
	{"id": "kit_pass", "name_ko": "음식 내는 곳", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 100000, "desc": "마무리한 접시를 올려 둡니다", "sector": ["chicken", "tteok"]},
	{"id": "kit_fridge", "name_ko": "냉장고", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 300000, "desc": "식재료를 40칸까지 보관합니다", "sector": ["chicken", "coffee", "bakery", "pizza", "burger", "tteok"]},
	{"id": "kit_prep", "name_ko": "손질대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 150000, "desc": "닭에 튀김옷을 입힙니다", "sector": ["chicken"]},
	{"id": "kit_machine", "name_ko": "커피 머신과 그라인더", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 450000, "desc": "한 번에 두 잔을 내립니다. 두 대면 기다리는 시간이 크게 줄어듭니다", "sector": ["coffee"]},
	{"id": "kit_make", "name_ko": "제조대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 120000, "desc": "우유와 시럽을 넣어 음료를 완성합니다", "sector": ["coffee"]},
	{"id": "kit_pickup", "name_ko": "픽업대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 100000, "desc": "포장 음료를 여덟 잔까지 올려 둡니다", "sector": ["coffee"]},
	{"id": "kit_case", "name_ko": "디저트 진열장", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 250000, "desc": "디저트를 열여덟 개까지 넣어 둡니다", "sector": ["coffee"]},
	{"id": "seat_outlet", "name_ko": "콘센트 자리", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 160000, "desc": "노트북을 펴고 오래 앉는 손님이 먼저 고릅니다", "sector": ["coffee"]},
	{"id": "kit_dough", "name_ko": "반죽대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 150000, "desc": "저녁에 다음 날 반죽을 열여덟 판까지 만들어 둡니다", "sector": ["bakery"]},
	{"id": "kit_oven", "name_ko": "오븐", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 500000, "desc": "한 번에 한 판을 굽습니다. 두 대면 두 가지를 함께 구울 수 있습니다", "sector": ["bakery"]},
	{"id": "kit_rack", "name_ko": "식힘망", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 80000, "desc": "진열할 자리가 없는 빵을 세 판까지 올려 둡니다", "sector": ["bakery"]},
	{"id": "bread_shelf", "name_ko": "빵 진열대", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 130000, "desc": "빵 한 종류를 열여섯 개까지 놓습니다. 손님이 직접 담아 갑니다", "sector": ["bakery"]},
	{"id": "tray_stand", "name_ko": "쟁반과 집게", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 40000, "desc": "손님이 들어와서 먼저 들르는 곳", "sector": ["bakery"]},
	{"id": "door_bell", "name_ko": "빵 나오는 종", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 30000, "desc": "빵을 진열하면 울립니다. 지나가던 사람이 들어오기도 합니다", "sector": ["bakery"]},
	{"id": "kit_stretch", "name_ko": "도우 작업대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 150000, "desc": "도우를 펴서 여섯 장까지 쌓아 둡니다", "sector": ["pizza"]},
	{"id": "kit_topping", "name_ko": "토핑 작업대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 150000, "desc": "소스를 바르고 토핑을 올립니다", "sector": ["pizza"]},
	{"id": "kit_woodoven", "name_ko": "장작 화덕", "kind": "kitchen", "size": Vector2i(3, 1), "place": "", "cost": 600000, "desc": "한 번에 두 판을 굽습니다. 장작을 넣어 불을 돌봐야 합니다", "sector": ["pizza"]},
	{"id": "kit_cutpass", "name_ko": "자르고 내는 곳", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 100000, "desc": "구운 피자를 자르고 세 판까지 올려 둡니다", "sector": ["pizza"]},
	{"id": "kit_griddle", "name_ko": "철판", "kind": "kitchen", "size": Vector2i(3, 1), "place": "", "cost": 400000, "desc": "패티를 여섯 장까지 굽습니다. 한 번 뒤집어야 합니다", "sector": ["burger"]},
	{"id": "kit_drawer", "name_ko": "보온 서랍", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 100000, "desc": "구운 패티를 40초 동안 따뜻하게 둡니다", "sector": ["burger"]},
	{"id": "kit_fries", "name_ko": "감자 튀김기", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 250000, "desc": "감자튀김을 네 봉지까지 한 번에 튀깁니다", "sector": ["burger"]},
	{"id": "kit_stack", "name_ko": "버거 쌓는 자리", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 120000, "desc": "쪽지를 보고 버거를 한 층씩 쌓습니다", "sector": ["burger"]},
	{"id": "kit_tray", "name_ko": "쟁반 내는 곳", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 80000, "desc": "다 된 버거를 번호별 쟁반에 모읍니다", "sector": ["burger"]},
	{"id": "tray_return", "name_ko": "퇴식대", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 50000, "desc": "손님이 다 먹은 쟁반을 여섯 개까지 놓고 갑니다", "sector": ["burger"]},
	{"id": "kit_tteokpan", "name_ko": "떡볶이 판", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 250000, "desc": "한 가지 떡볶이를 열두 인분까지 끓입니다", "sector": ["tteok"]},
	{"id": "kit_oden", "name_ko": "어묵통", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 150000, "desc": "손님이 꼬치를 직접 골라 먹습니다. 국물은 거저 줍니다", "sector": ["tteok"]},
	{"id": "kit_frypot", "name_ko": "분식 튀김기", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 250000, "desc": "모둠 튀김을 네 접시까지 한 번에 튀깁니다", "sector": ["tteok"]},
	{"id": "kit_steamer", "name_ko": "순대 찜기", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 120000, "desc": "순대를 따뜻하게 둡니다", "sector": ["tteok"]},
	{"id": "stand_shelf", "name_ko": "서서 먹는 선반", "kind": "table", "size": Vector2i(4, 1), "place": "", "cost": 90000, "desc": "학생 넷이 서서 컵떡볶이를 먹습니다", "sector": ["tteok"]},
	{"id": "hr_chair", "name_ko": "거울과 미용 의자", "kind": "table", "size": Vector2i(2, 2), "place": "", "cost": 200000, "desc": "한 분이 앉습니다. 의자가 늘면 예약 전화도 늘어납니다", "sector": ["hair"]},
	{"id": "hr_basin", "name_ko": "샴푸대", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 250000, "desc": "머리를 감겨 드리는 곳. 두 대면 두 분을 함께 모실 수 있습니다", "sector": ["hair"]},
	{"id": "hr_mix", "name_ko": "약 섞는 자리", "kind": "kitchen", "size": Vector2i(2, 1), "place": "", "cost": 120000, "desc": "염색약을 섞습니다", "sector": ["hair"]},
	{"id": "hr_towel", "name_ko": "수건장", "kind": "kitchen", "size": Vector2i(1, 1), "place": "", "cost": 60000, "desc": "수건 다섯 상자와 약 열네 상자까지 넣어 둡니다", "sector": ["hair"]},
	{"id": "hr_heat", "name_ko": "열기구", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 180000, "desc": "약이 스며드는 시간이 20% 짧아집니다", "sector": ["hair"]},
	{"id": "hr_sofa", "name_ko": "기다리는 소파", "kind": "table", "size": Vector2i(3, 1), "place": "", "cost": 90000, "desc": "일찍 온 손님 네 분이 기다립니다", "sector": ["hair"]},
	{"id": "gy_tread", "name_ko": "달리기 기계", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 250000, "desc": "걷기와 달리기를 합니다. 저녁에는 줄이 가장 깁니다", "sector": ["gym"], "machine": "tread"},
	{"id": "gy_bike", "name_ko": "자전거", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 120000, "desc": "몸을 풀거나 식힐 때 탑니다", "sector": ["gym"], "machine": "bike"},
	{"id": "gy_press", "name_ko": "가슴 밀기 의자", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 180000, "desc": "누워서 바벨을 밉니다", "sector": ["gym"], "machine": "press"},
	{"id": "gy_squat", "name_ko": "바벨 틀", "kind": "table", "size": Vector2i(2, 2), "place": "", "cost": 220000, "desc": "앉았다 일어서기를 합니다", "sector": ["gym"], "machine": "squat"},
	{"id": "gy_pull", "name_ko": "당기기 기계", "kind": "table", "size": Vector2i(1, 2), "place": "", "cost": 200000, "desc": "손잡이를 당겨 등을 폅니다", "sector": ["gym"], "machine": "pull"},
	{"id": "gy_dumb", "name_ko": "아령 선반", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 100000, "desc": "선반 앞에서 아령을 듭니다", "sector": ["gym"], "machine": "dumb"},
	{"id": "gy_mat", "name_ko": "매트", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 30000, "desc": "몸풀기, 늘리기, 줄넘기, 박자 체조에 씁니다", "sector": ["gym"], "machine": "mat"},
	{"id": "gy_bar", "name_ko": "철봉", "kind": "table", "size": Vector2i(2, 1), "place": "", "cost": 70000, "desc": "매달립니다. 3일째부터 코스에 넣을 수 있습니다", "sector": ["gym"], "machine": "bar"},
	{"id": "gy_bell", "name_ko": "흔들 종 선반", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 80000, "desc": "흔들 종을 듭니다. 3일째부터 코스에 넣을 수 있습니다", "sector": ["gym"], "machine": "bell"},
	{"id": "gy_bag", "name_ko": "샌드백", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 110000, "desc": "실컷 칩니다. 6일째부터 코스에 넣을 수 있습니다", "sector": ["gym"], "machine": "bag"},
	{"id": "gy_mirror", "name_ko": "벽 거울", "kind": "table", "size": Vector2i(3, 1), "place": "", "cost": 60000, "desc": "가까이 있는 기구에서 자세가 덜 흔들립니다", "sector": ["gym"]},
	{"id": "gy_towel", "name_ko": "수건 통", "kind": "table", "size": Vector2i(1, 1), "place": "", "cost": 20000, "desc": "수건과 음료를 스물네 상자까지 넣어 둡니다", "sector": ["gym"]},
	{"id": "monstera_plant", "name_ko": "대형 몬스테라 화분", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 95000, "desc": "겉모습 장식. 손님이 멈춰서 구경합니다"},
	{"id": "chalk_aboard", "name_ko": "손글씨 입간판", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 120000, "desc": "겉모습 장식. 손님이 멈춰서 구경합니다"},
	{"id": "ai_holo_stand", "name_ko": "AI 홀로그램 스탠드", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 160000, "desc": "겉모습 장식. 손님이 멈춰서 구경합니다"},
	{"id": "neon_lamp", "name_ko": "무드 플로어 스탠드", "kind": "decor", "size": Vector2i(2, 1), "place": "", "cost": 140000, "desc": "겉모습 장식. 손님이 멈춰서 구경합니다"},
	{"id": "warm_rug", "name_ko": "포근한 패브릭 러그", "kind": "decor", "size": Vector2i(4, 2), "place": "", "cost": 110000, "desc": "겉모습 장식. 위로 걸어 다닐 수 있습니다"},
]
const COUNTER := {"id": "counter", "name_ko": "계산대", "kind": "counter", "size": Vector2i(4, 1), "place": "", "cost": 0}


## What can be bought for this kind of shop: its own pieces, and decoration that suits any.
static func sold_to(sector: String) -> Array:
	if sector in ["chicken", "coffee", "bakery", "pizza", "burger", "tteok", "hair", "gym"]:
		return PIECES.filter(func(p): return sector in p.get("sector", []) or (p["kind"] == "decor" and not p.has("corner") and p["id"] != "listening_stand"))
	return PIECES.filter(func(p): return not p.has("sector"))


static func find(def_id: String) -> Dictionary:
	for p in PIECES:
		if p["id"] == def_id:
			return p
	return COUNTER if def_id == "counter" else {}


## Shelves and rugs take turned tiles; other pieces only face the other way.
static func turns(def_id: String) -> bool:
	return def_id == "warm_rug" or find(def_id).get("kind", "") == "shelf"
