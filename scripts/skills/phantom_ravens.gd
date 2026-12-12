extends CreatureSummon
class_name PhantomRavens
## Skill gem (Witch): 3 ghostly ravens circle you (4 from gem level 10).
## They burst out together in one cast. Each dives onto an enemy, pecks
## it and flies back. Fragile but quick; fallen ravens are replaced (all
## the missing ones at once) a moment later. Minion spell: needs no weapon.
## Only Minion supports fit.


func _init() -> void:
	super()
	weapon_name = "Phantom Ravens"
	mana_cost = 9.0
	summon_all_at_once = true  # the whole flock bursts out together


func get_wanted() -> Dictionary:
	return {"raven": 3 + (1 if gem_level >= 10 else 0)}


func summon_colour() -> Color:
	return Color(0.7, 0.6, 1.0)


func make_minion(_kind: String) -> Ally:
	var level := get_wielder().level
	var raven := BeastAlly.create("raven")
	raven.max_health = 10.0 + 3.0 * level
	var dive := BeastAlly.Dive.new()
	dive.min_damage = 1.5 + 0.6 * level
	dive.max_damage = 3.0 + 0.9 * level
	raven.give_weapon(dive)
	return raven
