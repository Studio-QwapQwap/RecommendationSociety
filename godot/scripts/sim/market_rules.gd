class_name MarketRules
## What AI recommendations do to prices. PROVISIONAL first-test values: edit here, nothing else needs to change.

## The week's #1 product costs this much more at the wholesaler.
const TOP_WHOLESALE_RISE := 0.10
## The neighbour sells the same #1 product this much below the recommended price.
const RIVAL_CUT := 0.07
## How much more than the neighbour's price each kind of customer still pays here.
const RIVAL_TOLERANCE := {
	"ai_devotee": 0.0,
	"rational": 0.0,
	"trend_chaser": 0.03,
	"taste_driven": 0.05,
	"explorer": 0.05,
	"regular": 0.10,
}
## How far above the recommended price each kind of customer pays without a second thought.
const PRICE_TOLERANCE := {
	"rational": 0.0,
	"trend_chaser": 0.05,
	"ai_devotee": 0.10,
	"explorer": 0.10,
	"taste_driven": 0.15,
	"regular": 0.15,
}
## Beyond that, the share who put it back grows evenly and reaches everyone this much further up.
const PRICE_SPAN := 0.40
## Advice from the shopkeeper makes a customer accept this much more, here and against the neighbour.
const ADVICE_TRUST := 0.15
## Followers of the recommendation want exactly that product; the others look at something else here first.
const LEAVES_WITHOUT_TOP := ["ai_devotee"]
## How often a customer goes for a product made for them, rather than whatever catches the eye.
const FAN_SHARE := 0.6
## Real answers only: how often a customer takes a product their AI named, but not first.
const HESITATE_TAKES := 0.5
## Regular shoppers a day, besides the one who asks for advice.
const DAILY_SHOPPERS := 7
## With fewer kinds than this for sale, proportionally fewer people bother to come in.
const KINDS_WANTED := 5 # only where the shop sells that many; the bigger shop has its own number

## The bigger shop, per kind of shop; kinds without an entry cannot grow yet.
## *_more is added to the daily costs; first_stock pieces of every new product come with it.
const GROWTH := {
	"electronics": {"day": 3, "regulars": 3, "cost": 1200000, "rent_more": 55000, "staff_more": 20000, "rows": 14, "shoppers": 11, "boxes": 10, "first_stock": 3, "kinds": 9},
}

## Every corner after the first, on top of the shop as it was. first_stock pieces of each product are part of the cost.
const CORNER := {"days": 2, "regulars": 2, "cost": 800000, "rent_more": 40000, "staff_more": 10000, "rows": 3, "shoppers": 2, "boxes": 3, "first_stock": 1, "kinds": 4}
## Pieces in one delivery box, by wholesale price: [up to this price, pieces].
const BOX_SIZES := [[200000, 5], [500000, 2], [INF, 1]]

## Kinds of shop that are not finished. They cannot be started, but older saves of them still open.
const NOT_READY := ["supermarket_daiso"]

## The first week ends with a look back at how the shop was run. PROVISIONAL: every number here.
## The strongest of the three ways decides it; when none reaches 1, the shop was a bit of everything.
const ENDING_DAY := 7
const WAYS := {
	# trend: share of all sales picked because an AI or the week's #1 said so. trust: share of the town that are regulars.
	# expert: share of all sales that made somebody very happy with a thing this shop chose or cooked up itself.
	"electronics": {"trend": 0.45, "trust": 0.45, "expert": 0.29},
	"chicken": {"trend": 0.32, "trust": 0.36, "expert": 0.38},
	"chicken_hq": {"trend": 0.31, "trust": 0.48, "expert": 0.36}, # expert: anything on the head office's board that made somebody very happy
	"coffee": {"trend": 0.26, "trust": 0.44, "expert": 0.25},
	"pizza": {"trend": 0.32, "trust": 0.36, "expert": 0.38},
	"burger": {"trend": 0.32, "trust": 0.36, "expert": 0.38},
	"tteok": {"trend": 0.32, "trust": 0.36, "expert": 0.38},
	"hair": {"trend": 0.28, "trust": 0.36, "expert": 0.34},
	"gym": {"trend": 0.20, "trust": 0.45, "expert": 0.34},
	"bakery": {"trend": 0.26, "trust": 0.44, "expert": 0.25},
}

## What a customer can spend today, as a multiple of the shop's average recommended price.
const BUDGET := {
	"regular": 1.8,
	"explorer": 2.2,
	"rational": 2.2,
	"ai_devotee": 2.4,
	"taste_driven": 2.4,
	"trend_chaser": 2.7,
}
## Somebody whose AI named the product brings at least this many times its usual price.
const KNOWS_PRICE := 1.05
## Wallets differ by up to this share up or down, per person and day.
const BUDGET_SPREAD := 0.25
## Advice gets a customer to go this far over budget, never further.
const BUDGET_STRETCH := 0.05

## A price this far below the usual one starts to bring extra shoppers, and at BARGAIN_SURE one always comes.
const BARGAIN_FROM := 0.04
const BARGAIN_SURE := 0.15
## How often a bargain hunter ends up buying something else instead.
const BARGAIN_LOOKS_ON := 0.4
## Extra shoppers a day at most, drawn by low prices and window displays.
const MAX_EXTRA_SHOPPERS := 4

## What the shelves do.
const WINDOW_DRAW := 0.5 # chance a day that a product in the window brings somebody in
const GLASS_TRUST := 0.10 # a product in the glass case may cost this much more
const ROUND_PULL := 3 # a product on the round table catches the eye as often as this many others
const HOOK_SHARE := 0.35 # how often a paying customer adds something from the hooks by the counter
const HOOK_MAX_PRICE := 50000

## Seconds a customer waits in line before walking out, and hesitates at a shelf before leaving.
const QUEUE_PATIENCE := 18.0
const HESITATE_SECONDS := 4.5
## Seconds the hired cashier needs per customer.
const CASHIER_SECONDS := 1.6
## Tip for friendly service, as a share of the price: by the shopkeeper in person, and by the cashier.
const TIP_SELF := 0.05
const TIP_CASHIER := 0.025
const STAFF := {
	"stocker": {"title": "진열 직원", "name": "준호", "fee": 60000, "wage": 12000},
	"cashier": {"title": "계산 직원", "name": "서연", "fee": 80000, "wage": 10000},
	"cook": {"title": "주방 직원", "name": "만수", "fee": 100000, "wage": 50000},
	"barista": {"title": "바리스타", "name": "보리", "fee": 100000, "wage": 35000},
	"hall": {"title": "홀 직원", "name": "다온", "fee": 100000, "wage": 45000},
	"designer": {"title": "디자이너", "name": "가온", "fee": 100000, "wage": 50000},
	"trainer": {"title": "트레이너", "name": "든든", "fee": 100000, "wage": 30000},
	"bagger": {"title": "계산 직원", "name": "해솔", "fee": 100000, "wage": 35000},
}


## How satisfied a buyer is, 0 to 1: quality, taste, price and the look of the shop, less disappointment after hype.
const JOY_QUALITY := 0.4
const JOY_TASTE := 0.3
const JOY_PRICE := 0.2
const JOY_DECOR := 0.1
const JOY_HYPE := 0.15 # taken off when somebody trusted the AI blindly and the product is only average
const HYPE_QUALITY := 0.76
const HAPPY_FROM := 0.70
const SAD_BELOW := 0.55
## What each visit does to a customer's trust in the shop (0 to 1).
const TRUST := {"happy": 0.16, "okay": 0.05, "sad": -0.10, "left": -0.03, "waited": -0.12, "sold_out": -0.08, "advice": 0.05, "hidden": 0.20, "promise": 0.25, "broken": -0.20}
const REGULAR_FROM := 0.6
const REGULAR_LOST := 0.35
## Regulars accept a slightly higher price.
const REGULAR_PRICE_TRUST := 0.05
## How strongly trust makes somebody come again, and how long bad memories keep them away.
const TRUST_VISITS := 0.6
const GRUDGE := 0.5
const GRUDGE_DAYS := 2
## Word of mouth for the next day.
const TELLS_FRIENDS := 0.4
const MAX_RUMORS := 2
const BAD_WORD_FROM := 3 # this many unhappy customers a day keep one shopper away the next day
## How often a regular in the shop talks an undecided shopper round.
const VOUCH_SHARE := 0.6

## Why a customer does not pay. patience (0 to 1) is their own and stays the same all day.
## "" = pays, "rival" = cheaper next door, "budget" = more than they have, "price" = simply too dear.
static func refused_because(archetype: String, item: Dictionary, patience: float, trust: float, budget: float) -> String:
	var price := float(item["player_price"])
	var rival := float(item.get("rival_price", 0))
	if rival > 0.0 and price > rival * (1.0 + float(RIVAL_TOLERANCE.get(archetype, 0.0)) + trust):
		return "rival"
	if price > budget:
		return "budget"
	var over := price / float(item["recommended_price"]) - 1.0 - float(PRICE_TOLERANCE.get(archetype, 0.0)) - trust
	return "price" if over > 0.001 and patience < over / PRICE_SPAN else ""
