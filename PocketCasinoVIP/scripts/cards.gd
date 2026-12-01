extends RefCounted
## Колода: карта = Vector2i(rank 1..13, suit 0..3).


static func new_deck() -> Array:
	var d: Array = []
	for s in 4:
		for r in range(1, 14):
			d.append(Vector2i(r, s))
	d.shuffle()
	return d


static func rank_name(r: int) -> String:
	match r:
		1: return "A"
		11: return "J"
		12: return "Q"
		13: return "K"
		_: return str(r)


static func bj_value(r: int) -> int:
	if r == 1:
		return 11
	return mini(r, 10)


static func bj_total(hand: Array) -> int:
	var total := 0
	var aces := 0
	for c in hand:
		var r: int = c.x
		total += bj_value(r)
		if r == 1:
			aces += 1
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total
