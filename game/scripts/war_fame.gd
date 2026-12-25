extends RefCounted
## A war name and the price on a head: rules alone, on plain numbers. Renown comes from deeds (war_rules.gd FAME `deeds`)
## and gives a name from `names`; it shows who somebody is and makes nobody stronger. It falls to the foot of the name
## below when the clan's banner is taken. Downs in a row without going down put a price on a head.
const F := preload("res://scripts/war_rules.gd").FAME


## Which name `renown` gives: its place in `names`.
static func rank(renown: int) -> int:
	var r := 0
	for i in F.names.size():
		if renown >= int(F.names[i][0]):
			r = i
	return r


static func title(r: int) -> String:
	return String(F.names[clampi(r, 0, F.names.size() - 1)][1])


## The renown left once the banner has gone: the least of the name below.
static func fallen(renown: int) -> int:
	return mini(renown, int(F.names[maxi(rank(renown) - 1, 0)][0]))


## Renown for a deed done `n` times. Goods got home count by the `per`: `had` is how many came home before these.
static func worth(deed: String, n := 1, had := 0) -> int:
	if deed == "home":
		return ((had + n) / int(F.per) - had / int(F.per)) * int(F.deeds.home)
	return int(F.deeds[deed]) * n


## The price on a head after `streak` downs in a row.
static func price(streak: int) -> int:
	var P: Dictionary = F.price
	return clampi((streak - int(P.from) + 1) * int(P.each), 0, int(P.most))
