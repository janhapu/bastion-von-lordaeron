class_name DifficultyData
extends RefCounted

const DIFFICULTIES := [
	{
		"id": "rekrut",
		"name": "Rekrut",
		"subtitle": "Leicht",
		"hp_mult": 0.78,
		"speed_mult": 0.94,
		"armor_mult": 0.80,
		"gold_mult": 1.35,
		"lives_delta": 5,
		"interest_bonus": 0.10,
		"accent": Color(0.38, 0.92, 0.48),
		"desc": "Ideal zum Kennenlernen: +35% Startgold, +5 Leben, +10% Bankzins und schwaechere Feinde.",
	},
	{
		"id": "kommandant",
		"name": "Kommandant",
		"subtitle": "Normal",
		"hp_mult": 1.00,
		"speed_mult": 1.00,
		"armor_mult": 1.00,
		"gold_mult": 1.00,
		"lives_delta": 0,
		"interest_bonus": 0.00,
		"accent": Color(0.38, 0.76, 1.0),
		"desc": "Ausbalancierte Standard-Kampagne mit fairem Ressourcen- und Entwicklungstempo.",
	},
	{
		"id": "kriegsherr",
		"name": "Kriegsherr",
		"subtitle": "Schwer",
		"hp_mult": 1.30,
		"speed_mult": 1.08,
		"armor_mult": 1.15,
		"gold_mult": 0.90,
		"lives_delta": -5,
		"interest_bonus": 0.00,
		"accent": Color(1.0, 0.56, 0.22),
		"desc": "Fordernde Strategie: +30% Gegner-LP, +8% Tempo, weniger Startgold und -5 Leben.",
	},
	{
		"id": "alptraum",
		"name": "Alptraum",
		"subtitle": "Legende",
		"hp_mult": 1.62,
		"speed_mult": 1.14,
		"armor_mult": 1.28,
		"gold_mult": 0.85,
		"lives_delta": -8,
		"interest_bonus": 0.00,
		"accent": Color(0.98, 0.26, 0.30),
		"desc": "Gnadenlose Pruefung: +62% LP, +14% Tempo, +28% Ruestung. Verlangt kluge Bank- und Aura-Nutzung.",
	},
]


static func get_count() -> int:
	return DIFFICULTIES.size()


static func get_diff(idx: int) -> Dictionary:
	return DIFFICULTIES[clampi(idx, 0, DIFFICULTIES.size() - 1)]


static func format_modifiers(idx: int) -> String:
	var d := get_diff(idx)
	var hp_pct := int(round((float(d["hp_mult"]) - 1.0) * 100.0))
	var spd_pct := int(round((float(d["speed_mult"]) - 1.0) * 100.0))
	var gold_pct := int(round((float(d["gold_mult"]) - 1.0) * 100.0))
	var ldelta := int(d["lives_delta"])
	var ibonus := int(round(float(d["interest_bonus"]) * 100.0))
	var parts := PackedStringArray()
	parts.append("LP %+d%%" % hp_pct if hp_pct != 0 else "LP +-0%")
	parts.append("Tempo %+d%%" % spd_pct if spd_pct != 0 else "Tempo +-0%")
	parts.append("Startgold %+d%%" % gold_pct if gold_pct != 0 else "Startgold +-0%")
	parts.append("Leben %+d" % ldelta if ldelta != 0 else "Leben +-0")
	if ibonus > 0:
		parts.append("Bankzins +%d%%" % ibonus)
	return "  |  ".join(parts)
