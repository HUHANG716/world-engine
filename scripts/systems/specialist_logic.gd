class_name SpecialistLogic
extends RefCounted

const IDS: Array[StringName] = [&"agronomist", &"foreman", &"medic"]

const DISPLAY := {
	&"agronomist": "农艺师",
	&"foreman": "工头",
	&"medic": "医师",
}


static func default_specialists() -> Dictionary:
	return {
		"agronomist": true,
		"foreman": true,
		"medic": true,
	}


static func normalize(data) -> Dictionary:
	var out := default_specialists()
	if data == null or typeof(data) != TYPE_DICTIONARY:
		return out
	for id in IDS:
		var key := str(id)
		if data.has(key):
			out[key] = bool(data[key])
	return out


static func is_alive(specs: Dictionary, id: StringName) -> bool:
	return bool(specs.get(str(id), false))


static func food_bonus(specs: Dictionary) -> int:
	return 1 if is_alive(specs, &"agronomist") else 0


static func clinic_bonus(specs: Dictionary) -> int:
	return 1 if is_alive(specs, &"medic") else 0


static func craft_mult(specs: Dictionary) -> float:
	return 0.9 if is_alive(specs, &"foreman") else 1.0
