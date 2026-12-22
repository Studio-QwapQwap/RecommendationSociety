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


## Does this customer pay the price? patience (0 to 1) is their own and stays the same all day.
static func accepts_price(archetype: String, item: Dictionary, patience: float, trust: float = 0.0) -> bool:
	return refused_because(archetype, item, patience, trust) == ""


## "" = pays, "rival" = cheaper next door, "price" = simply too dear.
static func refused_because(archetype: String, item: Dictionary, patience: float, trust: float = 0.0) -> String:
	var price := float(item["player_price"])
	var rival := float(item.get("rival_price", 0))
	if rival > 0.0 and price > rival * (1.0 + float(RIVAL_TOLERANCE.get(archetype, 0.0)) + trust):
		return "rival"
	var over := price / float(item["recommended_price"]) - 1.0 - float(PRICE_TOLERANCE.get(archetype, 0.0)) - trust
	return "price" if over > 0.001 and patience < over / PRICE_SPAN else ""
