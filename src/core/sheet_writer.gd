class_name SheetWriter
extends RefCounted
## Writes a character as a page ready to print, with everything inside: letters, picture and style.
## All the texts are escaped, because names and notes can come from another phone.

## Already written elsewhere on the sheet.
const KNOWN: Array[String] = ["mejora de característica", "edad", "alineamiento", "tamaño", "velocidad", "subraza"]
const STYLE: String = """
@page { size: A4; margin: 11mm 12mm; }
* { box-sizing: border-box; }
html { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
body { margin: 0 auto; max-width: 190mm; color: #1c2427; font: 500 10.2pt/1.32 'Cuerpo', sans-serif; font-feature-settings: 'lnum'; }
h1, h2 { font-family: 'Titulo', serif; font-weight: 800; color: #8a1c1c; margin: 0; line-height: 1.1; }
h1 { font-size: 27pt; }
h2 { font-size: 14.5pt; margin: 5mm 0 1.6mm; break-after: avoid; }
h3 { font: 700 10.4pt/1.25 'Cuerpo'; margin: 2.6mm 0 .4mm; break-after: avoid; }
p { margin: 0 0 1mm; orphans: 2; widows: 2; }
b { font-weight: 700; }
small, .soft { color: #56625f; font-size: 8.8pt; }
.top { display: flex; gap: 6mm; align-items: center; }
.top img { width: 36mm; height: 36mm; object-fit: cover; border-radius: 3mm; }
.top div { flex: 1; }
.boxes { display: grid; grid-template-columns: repeat(6, 1fr); gap: 2mm; margin-top: 4mm; }
.box { border: .3mm solid #b9c0b0; border-radius: 2mm; text-align: center; padding: 1.4mm 1mm; break-inside: avoid; }
.box b { display: block; font: 800 17pt/1.1 'Titulo'; color: #8a1c1c; }
.box small { display: block; line-height: 1.15; }
.facts .box b { color: #1c2427; font-size: 14.5pt; }
.pair { display: grid; grid-template-columns: 1fr 1fr; gap: 0 8mm; }
.three { columns: 3; column-gap: 7mm; }
.text { columns: 2; column-gap: 8mm; }
.one { break-inside: avoid; }
table { width: 100%; border-collapse: collapse; }
th { text-align: left; font-size: 8.8pt; color: #56625f; font-weight: 700; }
td, th { padding: .9mm 1.5mm .9mm 0; border-bottom: .2mm solid #d5dacd; vertical-align: top; }
tr { break-inside: avoid; }
.number { font-weight: 700; color: #8a1c1c; white-space: nowrap; }
.write { border-bottom: .2mm solid #b9c0b0; height: 7.5mm; }
.marks { letter-spacing: .8mm; font-size: 12pt; line-height: 1; white-space: nowrap; }
"""


## "is_complete" adds the whole text of features and spells.
static func write(hero: Dictionary, is_complete: bool) -> String:
	var parts: PackedStringArray = PackedStringArray([_head(hero), _abilities(hero), _facts(hero), _checks(hero), _attacks(hero), _uses(hero), _magic(hero), _items(hero), _features(hero, is_complete), _story(hero)])
	if is_complete:
		parts.append(_spell_texts(hero))
	parts.append("<h2>Apuntes</h2>" + "<div class=write></div>".repeat(5))
	return "<!DOCTYPE html><html lang=es><head><meta charset=utf-8><meta name=viewport content='width=device-width'><title>%s</title><style>%s%s</style></head><body>%s</body></html>" % [_safe(hero.name), _fonts(), STYLE, "".join(parts)]


static func _fonts() -> String:
	var result: String = ""
	for one: Array in [["Cuerpo", 500, "alegreya-sans-latin-500-normal"], ["Cuerpo", 700, "alegreya-sans-latin-700-normal"], ["Titulo", 800, "alegreya-latin-800-normal"]]:
		var font: FontFile = load("res://assets/fonts/%s.woff2" % one[2])
		result += "@font-face { font-family: '%s'; font-weight: %d; src: url(data:font/woff2;base64,%s); }\n" % [one[0], one[1], Marshalls.raw_to_base64(font.data)]
	return result


static func _head(hero: Dictionary) -> String:
	var picture: Image = PartyScreen.get_picture(hero).get_image()
	picture.clear_mipmaps()
	var face: Vector3 = PartyScreen.get_face(hero)
	if face.z > 0.0:
		var side: float = minf(picture.get_width() * face.z, picture.get_height())
		var corner: Vector2 = (Vector2(face.x * picture.get_width(), face.y * picture.get_height()) - Vector2.ONE * side / 2.0).clamp(Vector2.ZERO, Vector2(picture.get_size()) - Vector2.ONE * side)
		picture = picture.get_region(Rect2i(corner, Vector2.ONE * side))
	var background: String = "" if hero.background.is_empty() else ". " + hero.background
	return "<div class=top><img src='data:image/jpeg;base64,%s'><div><h1>%s</h1><p><b>%s</b>%s</p><p class=soft>Jugador: ______________________ &nbsp; Experiencia: ____________</p></div></div>" % [Marshalls.raw_to_base64(picture.save_jpg_to_buffer(0.85)), _safe(hero.name), _safe(Hero.describe(hero)), _safe(background)]


static func _abilities(hero: Dictionary) -> String:
	var boxes: String = ""
	for id: String in Rules.ABILITIES:
		boxes += _box(Rules.signed(Hero.modifier(hero, id)), "%s %d" % [Rules.ABILITY_NAMES[id], hero.scores[id]])
	return "<div class=boxes>%s</div>" % boxes


static func _facts(hero: Dictionary) -> String:
	var die: int = Hero.job_of(hero.classes[0].id).die
	var boxes: String = _box(str(Hero.armour_class(hero)), "Armadura") + _box(Rules.signed(Hero.initiative(hero)), "Iniciativa") + _box(Edition.describe_distance(Hero.speed(hero)), "Velocidad")
	boxes += _box(str(Hero.passive_perception(hero)), "Percepción pasiva") + _box(Rules.signed(Rules.proficiency(hero.level)), "Competencia") + _box("%d d%d" % [hero.level, die], "Dados de golpe")
	return "<div class='boxes facts'>%s</div><div class=pair style='margin-top:3mm'><p><b>Puntos de golpe: %d de %d.</b> Ahora: ________ Temporales: _____</p><p><b>Contra la muerte.</b> Éxitos <span class=marks>○○○</span> &nbsp; Fallos <span class=marks>○○○</span></p></div>" % [boxes, hero.hp, hero.max_hp]


static func _checks(hero: Dictionary) -> String:
	var trained: Array = Hero.skills_of(hero)
	var saves: String = ""
	for id: String in Rules.ABILITIES:
		saves += _check(Rules.ABILITY_NAMES[id], Hero.save_bonus(hero, id), hero.saves.has(id))
	var skills: String = ""
	for skill: String in Rules.SKILLS:
		skills += _check(skill, Hero.skill_bonus(hero, skill), trained.has(skill))
	return "<h2>Salvaciones</h2><div class=three>%s</div><h2>Habilidades</h2><div class=three>%s</div><p class=soft>● Competente</p>" % [saves, skills]


static func _check(title: String, bonus: int, is_trained: bool) -> String:
	return "<p class=one>%s <span class=number>%s</span> %s</p>" % ["●" if is_trained else "○", Rules.signed(bonus), "<b>%s</b>" % title if is_trained else title]


static func _attacks(hero: Dictionary) -> String:
	var rows: String = ""
	for attack: Dictionary in Hero.attacks(hero):
		var hit: String = Rules.signed(attack.hit) if attack.has("hit") else "CD %d" % attack.dc if attack.has("dc") else ""
		rows += _row([["b", attack.name], ["number", hit], ["number", attack.damage], ["soft", attack.note]])
	return "<h2>Ataques</h2><table><tr><th>Arma o truco<th>Ataque<th>Daño<th>Detalles</tr>%s</table>" % rows


static func _uses(hero: Dictionary) -> String:
	var rows: String = ""
	for counter: Dictionary in Hero.counters(hero):
		var marks: String = "Sin límite" if counter.amount >= 99 else "______ de %d" % counter.amount if counter.amount > 12 else "<span class=marks>%s</span>" % "○".repeat(counter.amount)
		rows += "<tr><td><b>%s</b><td>%s<td class=soft>Vuelve con un descanso %s</tr>" % [_safe(counter.name), marks, "corto" if counter.rest == "short" else "largo"]
	return "" if rows.is_empty() else "<h2>Usos</h2><table>%s</table>" % rows


static func _magic(hero: Dictionary) -> String:
	var by_level: Array = get_spells(hero)
	if Hero.casters(hero).is_empty() and by_level.is_empty():
		return ""
	var result: String = "<h2>Magia</h2>"
	for caster: Dictionary in Hero.casters(hero):
		result += "<p><b>%s.</b> Dificultad para resistir tus conjuros <span class=number>%d</span>. Ataque de conjuro <span class=number>%s</span></p>" % [_safe(caster.name), caster.dc, Rules.signed(caster.attack)]
	var slots: PackedStringArray = PackedStringArray()
	var totals: Array = Hero.slots(hero)
	for index: int in totals.size():
		slots.append("Nivel %d <span class=marks>%s</span>" % [index + 1, "○".repeat(totals[index])])
	var pact: Array = Hero.pact_slots(hero)
	if not pact.is_empty():
		slots.append("Pacto, nivel %d <span class=marks>%s</span>" % [pact.size(), "○".repeat(pact[-1])])
	if not slots.is_empty():
		result += "<p><b>Espacios.</b> %s</p>" % " &nbsp; ".join(slots)
	var rows: String = ""
	for group: Array in by_level:
		for spell: Dictionary in group[1]:
			rows += _row([["number", "Truco" if group[0] == 0 else str(group[0])], ["b", spell.name], ["", str(spell.get("time", "")).to_lower()], ["", str(spell.get("range", "")).to_lower()], ["soft", str(spell.get("duration", "")).to_lower()], ["soft", str(spell.get("components", "")).get_slice("(", 0).strip_edges()]])
	return result + ("" if rows.is_empty() else "<table><tr><th>Nivel<th>Conjuro<th>Tiempo<th>Alcance<th>Duración<th>Comp.</tr>%s</table>" % rows)


## [[level, [spell, ...]], ...] with the granted ones included, in order.
static func get_spells(hero: Dictionary) -> Array:
	var by_level: Dictionary[int, Array] = {}
	var names: Array = Hero.granted_spells(hero)
	for known: Dictionary in hero.spells:
		if not names.has(known.name):
			names.append(known.name)
	names.sort()
	for spell_name: String in names:
		var spell: Dictionary = Compendium.get_spell(spell_name)
		by_level.get_or_add(int(spell.get("level", 0)), []).append(spell if not spell.is_empty() else {"name": spell_name})
	var levels: Array = by_level.keys()
	levels.sort()
	return levels.map(func(level: int) -> Array: return [level, by_level[level]])


static func _items(hero: Dictionary) -> String:
	var coins: PackedStringArray = PackedStringArray()
	for coin: Array in [["ppt", "platino"], ["po", "oro"], ["pe", "electro"], ["pp", "plata"], ["pc", "cobre"]]:
		coins.append("<b>%d</b> %s" % [hero.coins[coin[0]], coin[1]])
	var list: String = ""
	for item: Dictionary in hero.items:
		var note: String = str(item.get("note", ""))
		list += "<p class=one><b>%s%s</b>%s%s</p>" % [_safe(item.name), " +%d" % item.bonus if item.get("bonus", 0) > 0 else "", " × %d" % item.count if item.count > 1 else "", " <small>%s</small>" % _safe("puesto" if item.get("equipped", false) and note.is_empty() else note) if item.get("equipped", false) or not note.is_empty() else ""]
	return "<h2>Equipo</h2><p>Monedas: %s</p><div class=three>%s</div>" % [", ".join(coins), list]


static func _features(hero: Dictionary, is_complete: bool) -> String:
	var result: String = ""
	for group: Array in CharacterPage.get_features(hero):
		if is_complete:
			var body: String = ""
			for part: Array in group[1]:
				body += "<h3>%s</h3>%s" % [_safe(part[0]), _prose(part[1])]
			result += "<h2>%s</h2><div class=text>%s</div>" % [_safe(group[0]), body]
		else:
			var names: Array = group[1].map(func(part: Array) -> String: return part[0]).filter(func(part: String) -> bool: return not part.to_lower() in KNOWN)
			result += "<p><b>%s:</b> %s</p>" % [_safe(group[0]), _safe(", ".join(names))]
	return result if is_complete else "<h2>Rasgos</h2>" + result


static func _spell_texts(hero: Dictionary) -> String:
	var body: String = ""
	for group: Array in get_spells(hero):
		for spell: Dictionary in group[1]:
			var facts: String = "%s, %s, %s. %s" % [spell.get("time", ""), spell.get("range", ""), spell.get("duration", ""), spell.get("components", "")]
			body += "<h3>%s <small>%s</small></h3><p class=soft>%s</p>%s" % [_safe(spell.name), "truco" if group[0] == 0 else "nivel %d" % group[0], _safe(facts), _prose(spell.get("text", []))]
	return "" if body.is_empty() else "<h2>Texto de los conjuros</h2><div class=text>%s</div>" % body


static func _story(hero: Dictionary) -> String:
	var lines: String = ""
	for one: Array in [["rasgo", "Cómo soy"], ["ideal", "En qué creo"], ["vinculo", "Qué me importa"], ["defecto", "Mi defecto"]]:
		var text: String = str(hero.about.get(one[0], ""))
		lines += "<p class=one><b>%s.</b> %s</p>" % [one[1], _safe(text) if not text.is_empty() else "_".repeat(34)]
	var notes: String = "" if hero.notes.is_empty() else "<p><b>Notas.</b> %s</p>" % _safe(hero.notes).replace("\n", "<br>")
	return "<h2>Historia</h2><div class=pair>%s</div>%s" % [lines, notes]


static func _prose(paragraphs: Array) -> String:
	var result: String = ""
	var bold: RegEx = RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	for text: String in paragraphs:
		result += "<p>%s</p>" % bold.sub(_safe(text), "<b>$1</b>", true)
	return result


static func _box(value: String, title: String) -> String:
	return "<div class=box><b>%s</b><small>%s</small></div>" % [value, title]


## Each cell is [style, text].
static func _row(cells: Array) -> String:
	var result: String = "<tr>"
	for cell: Array in cells:
		result += "<td%s>%s" % [" class=" + cell[0] if cell[0] in ["number", "soft"] else "", "<b>%s</b>" % _safe(cell[1]) if cell[0] == "b" else _safe(cell[1])]
	return result + "</tr>"


static func _safe(text: String) -> String:
	return text.xml_escape(true)
