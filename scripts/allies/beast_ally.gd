extends Ally
class_name BeastAlly
## Animal minions, drawn by code:
##   "raven"  - Phantom Ravens (Witch): ghostly ravens circling you that
##              dive onto enemies (Dive) and fly back.
##   "falcon" - Summon Companions (Ranger): circles you and dashes through
##              an enemy, slashing everything around where it ends (Dash).
##   "cat"    - Summon Companions (Ranger): a big prowling cat that runs at
##              enemies and swipes them, making them bleed (Swipe). Its
##              swipes never knock enemies back.
##   "bear"   - Summon Companions (Ranger): a slow, sturdy bear that rears
##              up and slams the ground, hitting and shoving back everything
##              around it (BearSlam).

var kind := "raven"
var orbit_radius := 34.0
var _phase := randf() * TAU
## Short swipe / slash flash for the drawing (seconds left).
var strike_flash := 0.0


func _init() -> void:
	super()
	floating = true
	move_mode = Move.CHASE


static func create(kind_: String) -> BeastAlly:
	var beast := BeastAlly.new()
	beast.kind = kind_
	beast.look = kind_
	match kind_:
		"raven":
			beast.character_name = "Phantom Raven"
			beast.bar_colour = Color(0.7, 0.6, 1.0)
			beast.move_speed = 120.0
			beast.orbit_radius = 34.0
		"falcon":
			beast.character_name = "Falcon"
			beast.bar_colour = Color(0.9, 0.8, 0.5)
			beast.move_speed = 135.0
			beast.orbit_radius = 26.0
		"cat":
			beast.character_name = "Prowler Cat"
			beast.bar_colour = Color(0.95, 0.65, 0.3)
			beast.floating = false
			beast.move_speed = 118.0
		"bear":
			beast.character_name = "Cave Bear"
			beast.bar_colour = Color(0.7, 0.5, 0.35)
			beast.floating = false
			beast.move_speed = 82.0
	return beast


func get_move_direction() -> Vector2:
	if kind == "cat" or kind == "bear" or not is_instance_valid(owner_character):
		return super()
	# Fliers circle you; their attacks carry them out to the enemy and back.
	var angle := _time * (1.7 if kind == "raven" else 2.2) + _phase
	var spot := owner_character.global_position + Vector2(cos(angle), sin(angle) * 0.6) * orbit_radius
	var offset := spot - global_position
	return offset.normalized() * minf(offset.length() / 12.0, 1.6)


func character_update(delta: float) -> void:
	strike_flash = maxf(strike_flash - delta, 0.0)
	super(delta)


func _draw() -> void:
	match kind:
		"raven":
			_draw_bird(Color(0.25, 0.2, 0.45, 0.85), Color(0.6, 0.5, 1.0, 0.5), 15.0, 1.0)
		"falcon":
			_draw_bird(Color(0.55, 0.4, 0.25), Color(0.95, 0.9, 0.75), 18.0, 1.15)
		"cat":
			_draw_cat()
		"bear":
			_draw_bear()
	var width := 14.0 if kind != "bear" else 18.0
	var top := Vector2(-width / 2.0, -26 if kind in ["raven", "falcon"] else (-15 if kind == "cat" else -22))
	draw_rect(Rect2(top, Vector2(width, 2)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top, Vector2(width * health / maxf(max_health, 0.001), 2)), bar_colour)


func _side() -> float:
	var x := get_facing_x()
	return -1.0 if x < -0.1 else 1.0


## A bird seen from the side, flapping, flying above its shadow.
func _draw_bird(body: Color, trim: Color, height: float, size: float) -> void:
	var lift := height - get_leap_offset() * 0.5
	if is_leaping():
		lift = maxf(4.0, height * (1.0 - get_leap_offset() / 8.0))  # swoops down
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 4.5 * size, Color(0, 0, 0, 0.3))
	var f := _side()
	draw_set_transform(Vector2(0, -lift), 0.0, Vector2(f * size, size))
	var flap := sin(_time * (16.0 if is_leaping() else 11.0))
	# Wings (far one darker), body, head, beak, tail.
	draw_colored_polygon(PackedVector2Array([Vector2(-1, -1), Vector2(-6, -6 - flap * 5.0), Vector2(3, -1)]), body.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-7, 1), Vector2(-3, -2), Vector2(5, -1), Vector2(7, 1), Vector2(1, 3)]), body)
	draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(-11, -1), Vector2(-11, 3), Vector2(-6, 2)]), body.darkened(0.15))
	draw_circle(Vector2(6, -1), 2.6, body)
	draw_colored_polygon(PackedVector2Array([Vector2(8, -2), Vector2(11, -0.5), Vector2(8, 0.5)]), Color(1.0, 0.8, 0.3))
	draw_circle(Vector2(6.8, -1.8), 0.8, trim)
	draw_colored_polygon(PackedVector2Array([Vector2(-2, -1), Vector2(-4, -8 - flap * 6.0), Vector2(1, -8 - flap * 6.0), Vector2(4, -1)]), body.lightened(0.1))
	draw_line(Vector2(-4, -8 - flap * 6.0), Vector2(1, -8 - flap * 6.0), trim, 1.0)
	if strike_flash > 0.0:
		draw_arc(Vector2(4, 0), 9.0, -1.2, 1.2, 10, Color(1, 1, 1, strike_flash * 4.0), 1.5)
	draw_set_transform(Vector2.ZERO)


## A big tawny cat, legs trotting while it moves, a claw swipe when it hits.
func _draw_cat() -> void:
	var f := _side()
	draw_set_transform(Vector2(0, 7), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
	var fur := Color(0.85, 0.55, 0.25)
	var dark := Color(0.45, 0.25, 0.12)
	var moving := velocity.length() > 5.0
	var step := sin(_time * 14.0) * (2.0 if moving else 0.0)
	# Legs.
	for leg in [[-5.0, step], [-3.0, -step], [4.0, -step], [6.0, step]]:
		draw_line(Vector2(leg[0], 1), Vector2(leg[0] + leg[1] * 0.5, 7), dark if leg[0] in [-3.0, 6.0] else fur, 2.0)
	# Tail, body, stripes, head, ears.
	var tail := sin(_time * 3.0) * 2.0
	draw_polyline(PackedVector2Array([Vector2(-8, -1), Vector2(-12, -4 + tail), Vector2(-13, -8 + tail)]), fur, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-9, -3), Vector2(6, -4), Vector2(8, 1), Vector2(-8, 2)]), fur)
	for x in [-5.0, -2.0, 1.0]:
		draw_line(Vector2(x, -3.5), Vector2(x - 1.0, 0.5), dark, 1.0)
	draw_circle(Vector2(9, -4), 3.6, fur)
	draw_colored_polygon(PackedVector2Array([Vector2(7, -7), Vector2(7.5, -10), Vector2(9.5, -7.5)]), fur)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -7.5), Vector2(11.5, -10), Vector2(12, -6.5)]), fur)
	draw_circle(Vector2(10.6, -4.6), 0.8, Color(0.2, 0.9, 0.4))
	draw_circle(Vector2(12.3, -3.4), 0.7, Color(0.25, 0.12, 0.1))
	if strike_flash > 0.0:
		var a := strike_flash * 5.0
		for i in 3:
			var y := -7.0 + i * 3.0
			draw_line(Vector2(12, y - 2), Vector2(17, y + 3), Color(1.0, 0.9, 0.9, a), 1.2)
	draw_set_transform(Vector2.ZERO)


## A big brown bear on all fours; it rears up on its hind legs when it slams.
func _draw_bear() -> void:
	var f := _side()
	draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.32))
	var fur := Color(0.45, 0.3, 0.18)
	var dark := Color(0.28, 0.18, 0.1)
	var light := Color(0.62, 0.45, 0.28)
	# Rearing: tips back during the wind-up, slams down at the hit.
	var rear := 0.0
	if strike_flash > 0.0:
		rear = sin(clampf(strike_flash / BearSlam.POSE_TIME, 0.0, 1.0) * PI)
	draw_set_transform(Vector2(0, 6), -rear * 0.7 * f, Vector2(f, 1.0))
	var moving := velocity.length() > 5.0
	var step := sin(_time * 9.0) * (2.0 if moving else 0.0)
	for leg in [[-8.0, step], [-5.0, -step], [5.0, -step], [8.0, step]]:
		draw_line(Vector2(leg[0], -4), Vector2(leg[0] + leg[1] * 0.5, 2), dark if leg[0] in [-5.0, 8.0] else fur, 3.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, -6), Vector2(-8, -14), Vector2(6, -15), Vector2(11, -9), Vector2(10, -3), Vector2(-11, -2)]), fur)
	draw_line(Vector2(-6, -13), Vector2(4, -14), light, 1.5)
	draw_circle(Vector2(13, -11), 5.0, fur)
	draw_circle(Vector2(10.5, -16), 1.8, fur)
	draw_circle(Vector2(15, -16), 1.8, fur)
	draw_colored_polygon(PackedVector2Array([Vector2(15, -12), Vector2(20, -10), Vector2(15, -8)]), light)
	draw_circle(Vector2(19.5, -10), 1.0, Color(0.1, 0.05, 0.03))
	draw_circle(Vector2(14.5, -13), 0.8, Color(0.05, 0.03, 0.02))
	draw_set_transform(Vector2.ZERO)


## Raven: swoops onto an enemy and pecks it, then flies back to circling.
class Dive extends Weapon:
	const DIVE_TIME := 0.22

	func _init() -> void:
		weapon_name = "Phantom Dive"
		tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.PHYSICAL]
		attack_range = 150.0
		attacks_per_second = 0.9

	func find_target() -> BaseCharacter:
		var beast := get_wielder()
		if beast == null or beast.is_leaping():
			return null
		return super()

	func attack(target: BaseCharacter) -> void:
		var beast := get_wielder() as BeastAlly
		var target_ref: WeakRef = weakref(target)
		beast.leap_to(target.global_position + Vector2(randf_range(-4, 4), -2), DIVE_TIME, 8.0, func():
			var t := target_ref.get_ref() as BaseCharacter
			if t != null and t.health > 0.0 and is_instance_valid(beast) and t.global_position.distance_to(beast.global_position) < 26.0:
				beast.strike_flash = 0.2
				hit(t, get_damage()))


## Falcon: dashes straight through an enemy and slashes everything
## around where it pulls up.
class Dash extends Weapon:
	const DASH_TIME := 0.25
	const OVERSHOOT := 28.0
	const RADIUS := 32.0

	func _init() -> void:
		weapon_name = "Falcon Dash"
		tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
		attack_range = 165.0
		attacks_per_second = 0.6

	func find_target() -> BaseCharacter:
		var beast := get_wielder()
		if beast == null or beast.is_leaping():
			return null
		return super()

	func attack(target: BaseCharacter) -> void:
		var beast := get_wielder() as BeastAlly
		var direction := beast.global_position.direction_to(target.global_position)
		var to := target.global_position + direction * OVERSHOOT
		beast.leap_to(to, DASH_TIME, 0.0, func():
			if not is_instance_valid(beast) or beast.get_parent() == null:
				return
			beast.strike_flash = 0.25
			var at := beast.global_position
			AscFx.flash(beast.get_parent(), at, "ring", Color(1.0, 0.95, 0.8), RADIUS, 0.2)
			AscFx.flash(beast.get_parent(), at, "circle", Color(1.0, 0.9, 0.7, 0.3), RADIUS, 0.15)
			for c in BaseCharacter.find_living_near(beast.get_tree(), beast.get_target_groups(), at, RADIUS):
				hit(c, get_damage()))


## Cat: a claw swipe that leaves the enemy bleeding (stacks a little).
class Swipe extends Weapon:
	const BLEED_SHARE := 0.3
	const BLEED_TIME := 3.0
	const MAX_STACK := 3.0

	func _init() -> void:
		weapon_name = "Claw Swipe"
		tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.PHYSICAL]
		attack_range = 22.0
		attacks_per_second = 1.4

	func attack(target: BaseCharacter) -> void:
		var beast := get_wielder() as BeastAlly
		beast.strike_flash = 0.2
		var damage := get_damage()
		hit(target, damage)
		if target.health > 0.0:
			var per_hit := damage * BLEED_SHARE
			var current: float = target.dots["bleed"][0] if target.dots.has("bleed") else 0.0
			target.apply_dot("bleed", minf(current + per_hit, per_hit * MAX_STACK), BLEED_TIME)


## Bear: rears up and slams the ground in front of it: damage to everything
## around the spot, shoving them back (bosses aren't moved).
class BearSlam extends Weapon:
	const RADIUS := 34.0
	const REACH := 12.0  # the slam lands this far in front of the bear
	const PUSH := 20.0
	const POSE_TIME := 0.3
	const DUST_SHEET := "res://assets/vfx/slam_impact.json"

	func _init() -> void:
		weapon_name = "Bear Slam"
		tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
		attack_range = 28.0
		attacks_per_second = 0.7

	func attack(target: BaseCharacter) -> void:
		var bear := get_wielder() as BeastAlly
		bear.strike_flash = POSE_TIME
		var world := bear.get_parent()
		var at := bear.global_position + bear.global_position.direction_to(target.global_position) * REACH
		var look := HeroAnimator.sheet_frames(DUST_SHEET)
		if not look["frames"].is_empty():
			VfxBurst.spawn(world, at + Vector2(0, 3), look["frames"], look["fps"], RADIUS / 45.0)
		AscFx.flash(world, at, "ring", Color(0.8, 0.65, 0.45), RADIUS, 0.3)
		for c in BaseCharacter.find_living_near(bear.get_tree(), bear.get_target_groups(), at, RADIUS):
			hit(c, get_damage())
			var away := (c.global_position - at).normalized()
			if away == Vector2.ZERO:
				away = bear.global_position.direction_to(target.global_position)
			c.apply_knockback(away, AscFx.push_distance(c, PUSH))
