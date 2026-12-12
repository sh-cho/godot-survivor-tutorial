extends Weapon
class_name RampageCombo
## Skill gem (Barbarian): a three-hit chain. Each use does the next step:
##   1. a wide forehand swing,
##   2. a backhand swing the other way,
##   3. an overhead slam - bigger, FINISHER_SHARE damage, a short stun.
## The chain starts over if you stop for RESET_TIME seconds. The slam
## shatters Earthshatter spikes.

const REACH := 50.0  # before attack size
const ARC := 120.0  # degrees
const SLAM_RADIUS := 48.0  # before attack size
const SLAM_REACH := 24.0
const FINISHER_SHARE := 1.8
const FINISHER_STUN := 0.4
const RESET_TIME := 2.0
const STEEL := Color(0.95, 0.95, 1.0)
const DUST_SHEET := "res://assets/vfx/slam_impact.json"

var _step := 0
var _last_time := -100.0


func _init() -> void:
	weapon_name = "Rampage Combo"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.STRIKE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.85
	weapon_speed_multiplier = 1.3
	attack_type = AttackType.MELEE
	attack_range = 45.0
	mana_cost = 4.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_time > RESET_TIME:
		_step = 0
	_last_time = now
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	match _step:
		0:
			_swing(aim, 1.0)
		1:
			_swing(aim, -1.0)
		2:
			_slam(aim)
	_step = (_step + 1) % 3


## A sweeping cut: side 1 sweeps one way, -1 the other.
func _swing(aim: Vector2, side: float) -> void:
	var wielder := get_wielder()
	var reach := REACH * get_attack_size()
	var half := deg_to_rad(ARC / 2.0)
	var fx := SlashFx.new()
	fx.aim = aim.angle()
	fx.side = side
	fx.reach = reach
	fx.half = half
	fx.palette = get_palette()
	fx.position = wielder.global_position + Vector2(0, -4)
	wielder.get_parent().add_child(fx)
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), wielder.global_position, reach):
		var to := c.global_position - wielder.global_position
		if to.length() < 8.0 or absf(angle_difference(aim.angle(), to.angle())) <= half:
			hit(c, get_damage())


func _slam(aim: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var centre := wielder.global_position + aim * SLAM_REACH
	var radius := SLAM_RADIUS * get_attack_size()
	var look := HeroAnimator.sheet_frames(DUST_SHEET)
	SkillPalette.apply(VfxBurst.spawn(world, centre + Vector2(0, 3), look["frames"], look["fps"], radius / 40.0), get_palette())
	var fx := SlamFx.new()
	fx.radius = radius
	fx.position = centre
	world.add_child(fx)
	Lighting.flash(world, centre, Color(1.0, 0.9, 0.7), radius * 2.2, 0.2)
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), centre, radius):
		hit(c, get_damage() * FINISHER_SHARE)
		if c.health > 0.0:
			c.apply_stun(FINISHER_STUN)
	Earthshatter.shatter_for(wielder)


## The swing: a bright crescent sweeping across, then fading.
class SlashFx extends Node2D:
	const SWEEP := 0.1
	const FADE := 0.18
	var aim := 0.0
	var side := 1.0
	var reach := 50.0
	var half := 1.0
	var palette: SkillPalette
	var _age := 0.0

	func _ready() -> void:
		z_index = 4
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	func _process(delta: float) -> void:
		_age += delta
		if _age >= SWEEP + FADE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var colour := palette.get_colour() if palette != null else RampageCombo.STEEL
		var u := clampf(_age / SWEEP, 0.0, 1.0)
		var alpha := clampf(1.0 - (_age - SWEEP) / FADE, 0.0, 1.0)
		var start := aim - half * side
		var end := start + half * 2.0 * side * u
		var a0 := minf(start, end)
		var a1 := maxf(start, end)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.7))
		# Thick soft band, thin bright edge, and the leading tip.
		draw_arc(Vector2.ZERO, reach * 0.75, a0, a1, 20, Color(colour, 0.25 * alpha), reach * 0.45)
		draw_arc(Vector2.ZERO, reach * 0.95, a0, a1, 20, Color(colour, 0.9 * alpha), 2.0)
		draw_arc(Vector2.ZERO, reach * 0.6, a0, a1, 20, Color(colour, 0.5 * alpha), 1.0)
		var tip := Vector2.RIGHT.rotated(end) * reach * 0.95
		draw_circle(tip, 2.5, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)


## The finisher: a shock ring, a flash and cracks spreading from the spot.
class SlamFx extends Node2D:
	const LIFE := 0.5
	var radius := 48.0
	var _age := 0.0
	var _cracks: Array = []

	func _ready() -> void:
		z_index = 0
		for i in 7:
			_cracks.append([randf() * TAU, randf_range(0.5, 0.9)])

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var u := _age / LIFE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, radius * 0.5, Color(1.0, 0.95, 0.8, 0.5 * (1.0 - u * 3.0)) if u < 0.33 else Color(0, 0, 0, 0))
		draw_arc(Vector2.ZERO, radius * (0.3 + 0.8 * u), 0.0, TAU, 32, Color(0.95, 0.85, 0.7, 1.0 - u), 3.0 * (1.0 - u) + 1.0)
		for c in _cracks:
			var dir := Vector2.RIGHT.rotated(c[0])
			var length: float = radius * c[1] * minf(u * 4.0, 1.0)
			var mid := dir * length * 0.5 + dir.orthogonal() * 2.0
			draw_polyline(PackedVector2Array([Vector2.ZERO, mid, dir * length]), Color(0.1, 0.06, 0.04, 0.8 * (1.0 - u)), 1.5)
		draw_set_transform(Vector2.ZERO)
