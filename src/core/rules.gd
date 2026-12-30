class_name Rules
extends RefCounted
## The arithmetic of 5th edition: modifiers, proficiency, spell slots, encounter difficulty.

const ABILITIES: Array[String] = ["fue", "des", "con", "int", "sab", "car"]
const ABILITY_NAMES: Dictionary[String, String] = {"fue": "Fuerza", "des": "Destreza", "con": "Constitución", "int": "Inteligencia", "sab": "Sabiduría", "car": "Carisma"}
const SKILLS: Dictionary[String, String] = {
	"Acrobacias": "des", "Arcanos": "int", "Atletismo": "fue", "Engaño": "car", "Historia": "int", "Interpretación": "car", "Intimidación": "car",
	"Investigación": "int", "Juego de manos": "des", "Medicina": "sab", "Naturaleza": "int", "Percepción": "sab", "Perspicacia": "sab",
	"Persuasión": "car", "Religión": "int", "Sigilo": "des", "Supervivencia": "sab", "Trato con animales": "sab",
}
const FULL_SLOTS: Array[Array] = [[2], [3], [4, 2], [4, 3], [4, 3, 2], [4, 3, 3], [4, 3, 3, 1], [4, 3, 3, 2], [4, 3, 3, 3, 1], [4, 3, 3, 3, 2], [4, 3, 3, 3, 2, 1], [4, 3, 3, 3, 2, 1], [4, 3, 3, 3, 2, 1, 1], [4, 3, 3, 3, 2, 1, 1], [4, 3, 3, 3, 2, 1, 1, 1], [4, 3, 3, 3, 2, 1, 1, 1], [4, 3, 3, 3, 2, 1, 1, 1, 1], [4, 3, 3, 3, 3, 1, 1, 1, 1], [4, 3, 3, 3, 3, 2, 1, 1, 1], [4, 3, 3, 3, 3, 2, 2, 1, 1]]
const XP_BY_CR: Dictionary[String, int] = {
	"0": 10, "1/8": 25, "1/4": 50, "1/2": 100, "1": 200, "2": 450, "3": 700, "4": 1100, "5": 1800, "6": 2300, "7": 2900, "8": 3900, "9": 5000, "10": 5900,
	"11": 7200, "12": 8400, "13": 10000, "14": 11500, "15": 13000, "16": 15000, "17": 18000, "18": 20000, "19": 22000, "20": 25000, "21": 33000, "22": 41000,
	"23": 50000, "24": 62000, "25": 75000, "26": 90000, "27": 105000, "28": 120000, "29": 135000, "30": 155000,
}
## Easy, medium, hard and deadly experience per character, by level.
const THRESHOLDS: Array[Array] = [
	[25, 50, 75, 100], [50, 100, 150, 200], [75, 150, 225, 400], [125, 250, 375, 500], [250, 500, 750, 1100], [300, 600, 900, 1400], [350, 750, 1100, 1700],
	[450, 900, 1400, 2100], [550, 1100, 1600, 2400], [600, 1200, 1900, 2800], [800, 1600, 2400, 3600], [1000, 2000, 3000, 4500], [1100, 2200, 3400, 5100],
	[1250, 2500, 3800, 5700], [1400, 2800, 4300, 6400], [1600, 3200, 4800, 7200], [2000, 3900, 5900, 8800], [2100, 4200, 6300, 9500], [2400, 4900, 7300, 10900], [2800, 5700, 8500, 12700],
]
const DIFFICULTY_NAMES: Array[String] = ["Trivial", "Fácil", "Media", "Difícil", "Mortal"]


static func modifier(score: int) -> int:
	return floori((score - 10) / 2.0)


static func proficiency(level: int) -> int:
	return 2 + (level - 1) / 4


static func signed(value: int) -> String:
	return "+%d" % value if value >= 0 else "−%d" % absi(value)


## Spell slots per spell level. Kinds: "full", "half", "pact" or "".
static func spell_slots(kind: String, level: int) -> Array:
	match kind:
		"full":
			return FULL_SLOTS[level - 1].duplicate()
		"third":
			return [] if level < 3 else FULL_SLOTS[ceili(level / 3.0) - 1].duplicate()
		"half":
			return [] if level < 2 else FULL_SLOTS[ceili(level / 2.0) - 1].duplicate()
		"pact":
			var slots: Array = []
			slots.resize(mini(5, ceili(level / 2.0)))
			slots.fill(0)
			slots[-1] = 1 if level == 1 else (2 if level < 11 else (3 if level < 17 else 4))
			return slots
	return []


static func max_health(die: int, level: int, constitution: int) -> int:
	return maxi(level, die + (level - 1) * (die / 2 + 1) + modifier(constitution) * level)


## Index in DIFFICULTY_NAMES of an encounter, counting how many enemies act together.
static func difficulty(levels: Array[int], experience: Array[int]) -> int:
	if levels.is_empty() or experience.is_empty():
		return 0
	var steps: Array[float] = [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0]
	var count: int = experience.size()
	var step: int = 1 if count == 1 else (2 if count == 2 else (3 if count < 7 else (4 if count < 11 else (5 if count < 15 else 6))))
	step += 1 if levels.size() < 3 else (-1 if levels.size() > 5 else 0)
	var total: float = experience.reduce(func(sum: int, value: int) -> int: return sum + value, 0) * steps[step]
	var result: int = 0
	for grade: int in 4:
		var limit: int = 0
		for level: int in levels:
			limit += THRESHOLDS[clampi(level, 1, 20) - 1][grade]
		if total >= limit:
			result = grade + 1
	return result
