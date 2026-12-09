extends RefCounted
## What the service engine of phase 2 may ask of the world. The engine never
## reads the world directly: the game passes a port built on the town
## (world/services_port.gd), the tests a small fake town. Every method here
## is overridden; the defaults are an empty world.


func day() -> int:
	return 0


## The id of the player, who never learns or teaches in a cycle (P2 step 4).
func player() -> String:
	return ""


## Weeks of town time one call of the week stands for.
func weeks() -> float:
	return 1.0


func cpi() -> float:
	return 1.0


func seed() -> int:
	return 0


## Moves money; false (and nothing moved) if `from` cannot pay.
func pay(_from: String, _to: String, _cents: int, _why: String) -> bool:
	return false


func balance(_account: String) -> int:
	return 0


## Where money for materials goes, and the account of out of town.
func seller() -> String:
	return "fuori"


func outside() -> String:
	return "fuori"


## {id, account, age} of a living person, {} if none.
func person(_id: String) -> Dictionary:
	return {}


## Adults who could do some hours of work, best first for `skill`.
func candidates(_skill: String) -> Array:
	return []


func is_skill(_id: String) -> bool:
	return false


func skill(_who: String, _id: String) -> float:
	return 0.0


## `source` is a source of skills.json: work, mentor, course...
func learn(_who: String, _id: String, _hours: float, _by: float, _source: String = "work") -> void:
	pass


## Whether the person is free, at home, for the whole of `from`..`to`
## (minutes of the day) on the calendar `date` (see date()). Checked every
## half hour and on the last minute.
func free_for(_who: String, _date: int, _from: int, _to: int) -> bool:
	return false


## The calendar date of today: day() counts played days, a played day
## stands for weeks() weeks. date % 7 == 6 is a Sunday.
func date() -> int:
	return 0


## Of busy(): the hours a week in spare-time firms of phase 1.
func p1_hours(_who: String) -> float:
	return 0.0


## Hours a week given to art (D-176); counted nowhere else.
func art_hours(_who: String) -> float:
	return 0.0


## How much `who` likes `other`, -100..100; 0 if they do not know each other.
func liking(_who: String, _other: String) -> int:
	return 0


## Hours a week the person already works elsewhere.
func busy(_who: String) -> float:
	return 0.0


## Market value of an hour of work at `level` in `skill`, in cents.
func hour_value(_skill: String, _level: float) -> int:
	return 0


func fame(_who: String) -> float:
	return 50.0


## A thing of wear.json, {} if none.
## Every kind of thing households own.
func kinds() -> Array:
	return []


func thing(_kind: String) -> Dictionary:
	return {}


func wear(_owner: String, _kind: String) -> float:
	return 0.0


func set_wear(_owner: String, _kind: String, _value: float) -> void:
	pass


## What the town's craftsmen ask to repair it: {price, wait (days), level},
## {} if nobody in town does it.
func craft_offer(_owner: String, _kind: String) -> Dictionary:
	return {}


## The craftsman who took a repair does the work (hours used, money in).
func craft_take(_owner: String, _kind: String, _price: int) -> bool:
	return false


## A room for a bench: premises or the home of someone of the firm.
func has_space(_firm: Dictionary) -> bool:
	return false


## For the ideas of villagers (founder.gd): their skills {id: level}, what
## they earn a week, how safe that is, their wish to have a firm, prudence,
## what their household needs a week. Leaving a job is the world's business.
func skills_of(_who: String) -> Dictionary:
	return {}


func income(_who: String) -> int:
	return 0


func stability(_who: String) -> float:
	return 0.5


func wish(_who: String) -> float:
	return 0.3


func prudence(_who: String) -> float:
	return 0.5


func need(_account: String) -> int:
	return 0


func leave_job(_who: String) -> void:
	pass


# --- P1, products (docs/FASE_2_P1_PRODOTTI.md) ---

## Adults of a household.
func members(_account: String) -> Array:
	return []


## A trait of a person, 0..1 (curiosity, prudence...).
func trait_of(_who: String, _name: String) -> float:
	return 0.5


## Households a household knows: friends, kin, neighbours.
func acquainted(_account: String) -> Array:
	return []


## Money a household keeps aside and never spends on things it does not need.
func reserve(_account: String) -> int:
	return 0


## What a household spends a week on everything but the bills.
func free_spend(_account: String) -> int:
	return 0


func has_kids(_account: String) -> bool:
	return false


## Every household account of the town.
func households() -> Array:
	return []
