class_name Dice
extends RefCounted
## Rolls expressions such as "2d6+3" and "1d20+5".

enum Mode { NORMAL, ADVANTAGE, DISADVANTAGE }


## Returns {total, detail, natural, dice}. "dice" lists every die thrown: {sides, value, kept}.
## "natural" is the d20 kept, or 0 when there was no single d20.
static func roll(expression: String, mode: Mode = Mode.NORMAL, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var total: int = 0
	var parts: PackedStringArray = PackedStringArray()
	var natural: int = 0
	var thrown: Array = []
	for term: Dictionary in parse(expression):
		var sign_text: String = "−" if term.sign < 0 else "+"
		if term.sides == 0:
			total += term.sign * term.count
			parts.append("%s %d" % [sign_text, term.count])
			continue
		var results: PackedInt32Array = PackedInt32Array()
		for die: int in term.count:
			results.append(rng.randi_range(1, term.sides))
		if term.sides == 20 and term.count == 1 and natural == 0:
			var first: int = results[0]
			natural = first
			if mode != Mode.NORMAL:
				var second: int = rng.randi_range(1, 20)
				natural = maxi(first, second) if mode == Mode.ADVANTAGE else mini(first, second)
				results = PackedInt32Array([natural])
				parts.append("(%d y %d)" % [first, second])
				thrown.append({"sides": 20, "value": first, "kept": first == natural})
				thrown.append({"sides": 20, "value": second, "kept": second == natural and first != natural})
				total += term.sign * natural
				parts.append("%s [%d]" % [sign_text, natural])
				continue
		for value: int in results:
			total += term.sign * value
			thrown.append({"sides": term.sides, "value": value, "kept": true})
		parts.append("%s [%s]" % [sign_text, ", ".join(Array(results).map(str))])
	return {"total": total, "detail": " ".join(parts).trim_prefix("+ "), "natural": natural, "dice": thrown}


## Splits an expression in terms {sign, count, sides}. Unknown text is ignored.
static func parse(expression: String) -> Array[Dictionary]:
	var terms: Array[Dictionary] = []
	var regex: RegEx = RegEx.create_from_string("([+-]?)(\\d*)d(\\d+)|([+-]?)(\\d+)")
	for found: RegExMatch in regex.search_all(expression.to_lower().replace(" ", "").replace("−", "-").replace("–", "-")):
		var is_die: bool = not found.get_string(3).is_empty()
		var sign_text: String = found.get_string(1) if is_die else found.get_string(4)
		var amount: String = found.get_string(2) if is_die else found.get_string(5)
		terms.append({
			"sign": -1 if sign_text == "-" else 1,
			"count": clampi(1 if amount.is_empty() else amount.to_int(), 0, 999 if not is_die else 100),
			"sides": clampi(found.get_string(3).to_int(), 1, 1000) if is_die else 0,
		})
	return terms
