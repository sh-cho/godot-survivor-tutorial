extends SummonSkill
class_name CreatureSummon
## Summons creatures (BeastAlly) next to you: no corpses needed. While you
## have fewer than wanted, one more appears every SUMMON_INTERVAL seconds
## (paying the mana cost). Minion supports only. Base for Phantom Ravens
## and Summon Companions.

const SUMMON_INTERVAL := 1.0
## true: everyone missing is summoned together, in one cast (one mana cost).
var summon_all_at_once := false


func _init() -> void:
	super()
	required_weapon_types = []


func tick(delta: float) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	for kind in _minions:
		_minions[kind] = _minions[kind].filter(func(m): return is_instance_valid(m) and m.health > 0.0 \
			and m.get_parent() == wielder.get_parent())
	_raise_left -= delta
	if _raise_left > 0.0:
		return
	var wanted := get_wanted()
	if summon_all_at_once:
		var missing := {}
		for kind in wanted:
			if get_minions(kind).size() < wanted[kind]:
				missing[kind] = wanted[kind] - get_minions(kind).size()
		if missing.is_empty() or not wielder.spend_mana(get_mana_cost()):
			return
		for kind in missing:
			for i in missing[kind]:
				summon(kind)
		_raise_left = SUMMON_INTERVAL
		return
	for kind in wanted:
		if get_minions(kind).size() >= wanted[kind]:
			continue
		if not wielder.spend_mana(get_mana_cost()):
			return
		summon(kind)
		_raise_left = SUMMON_INTERVAL
		return


func summon(kind: String) -> Ally:
	var wielder := get_wielder()
	var minion := make_minion(kind)
	minion.owner_character = wielder
	minion.position = AscFx.find_spot(wielder.global_position, Vector2.RIGHT.rotated(randf() * TAU), 18.0)
	minion.max_health *= get_life_multiplier()
	minion.damage_multiplier = get_damage_multiplier()
	wielder.get_parent().add_child(minion)
	AscFx.flash(wielder.get_parent(), minion.global_position, "ring", summon_colour(), 14.0, 0.35)
	if not _minions.has(kind):
		_minions[kind] = []
	_minions[kind].append(minion)
	return minion


func summon_colour() -> Color:
	return Color(0.8, 0.8, 1.0)


## No Undying Commander bonus for these.
func get_life_multiplier() -> float:
	return _support_product("minion_life_multiplier")


func get_damage_multiplier() -> float:
	var wielder := get_wielder()
	return wielder.damage_multiplier * _support_product("minion_damage_multiplier") \
		* wielder.get_tag_damage_multiplier([SkillTags.Tag.MINION])


func describe(_character: BaseCharacter) -> String:
	if get_wielder() == null:
		return ""
	var parts: Array[String] = []
	var wanted := get_wanted()
	for kind in wanted:
		parts.append("%d/%d %s" % [get_minions(kind).size(), wanted[kind], kind])
	return "   " + ", ".join(parts)
