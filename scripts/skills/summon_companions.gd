extends CreatureSummon
class_name SummonCompanions
## Skill gem (Ranger): calls your animal companions to your side - a
## falcon, a prowler cat and a cave bear (2 of each from gem level 10).
##   Falcon: circles you and dashes through an enemy, slashing everything
##           around where it pulls up.
##   Cat:    runs down enemies and swipes them, making them bleed (no push).
##   Bear:   slow and tough; rears up and slams the ground, hitting and
##           shoving back everything around it.
## A fallen companion comes back after a moment. Minion spell: needs no
## weapon. Only Minion supports fit.


func _init() -> void:
	super()
	weapon_name = "Summon Companions"
	mana_cost = 6.0


func get_wanted() -> Dictionary:
	var count := 2 if gem_level >= 10 else 1
	return {"falcon": count, "cat": count, "bear": count}


func summon_colour() -> Color:
	return Color(0.95, 0.85, 0.5)


func make_minion(kind: String) -> Ally:
	var level := get_wielder().level
	var beast := BeastAlly.create(kind)
	if kind == "falcon":
		beast.max_health = 16.0 + 4.0 * level
		var dash := BeastAlly.Dash.new()
		dash.min_damage = 2.0 + 0.6 * level
		dash.max_damage = 3.5 + 0.9 * level
		beast.give_weapon(dash)
	elif kind == "bear":
		beast.max_health = 60.0 + 12.0 * level
		var slam := BeastAlly.BearSlam.new()
		slam.min_damage = 2.5 + 0.7 * level
		slam.max_damage = 4.0 + 1.0 * level
		beast.give_weapon(slam)
	else:
		beast.move_mode = Ally.Move.CHASE
		beast.max_health = 30.0 + 7.0 * level
		var swipe := BeastAlly.Swipe.new()
		swipe.min_damage = 1.5 + 0.45 * level
		swipe.max_damage = 2.5 + 0.7 * level
		beast.give_weapon(swipe)
	return beast
