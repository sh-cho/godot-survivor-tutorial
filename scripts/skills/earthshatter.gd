extends Weapon
class_name Earthshatter
## Skill gem (Barbarian): slam the ground in front of you, hitting
## everything there and driving SPIKES stone spikes up in a fan ahead. The
## spikes stay for SPIKE_TIME seconds. The next slam you make (any Slam
## skill, Earthshatter included, or a Rampage Combo finisher) shatters
## every spike: each bursts, hitting the enemies around it.

const SLAM_RADIUS := 40.0  # before attack size
const SLAM_REACH := 26.0
const SPIKES := 5
const SPIKE_TIME := 6.0
const ARM_TIME := 0.35  # a spike can't be shattered by the slam that made it
const SHATTER_RADIUS := 30.0  # before attack size
const SHATTER_SHARE := 0.9
const STONE := Color(0.6, 0.55, 0.5)
const GLOW := Color(1.0, 0.6, 0.25)
const DUST_SHEET := "res://assets/vfx/slam_impact.json"

## Every spike in the world (each knows whose it is).
static var spikes: Array = []


func _init() -> void:
	weapon_name = "Earthshatter"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.9
	weapon_speed_multiplier = 0.75
	attack_type = AttackType.MELEE
	attack_range = 60.0
	mana_cost = 8.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var centre := wielder.global_position + aim * SLAM_REACH
	var radius := SLAM_RADIUS * get_attack_size()
	var look := HeroAnimator.sheet_frames(DUST_SHEET)
	SkillPalette.apply(VfxBurst.spawn(world, centre + Vector2(0, 3), look["frames"], look["fps"], radius / 45.0), get_palette())
	AscFx.flash(world, centre, "ring", STONE, radius, 0.3)
	var hits: Array = []
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), centre, radius):
		hit(c, get_damage())
		hits.append(c)
	trigger_super_slam(centre, centre + Vector2(0, 6), radius)
	trigger_volcano(Weapon.sort_by_distance(hits, centre))
	# Spikes in a fan ahead, the middle ones furthest out.
	for i in SPIKES:
		var t := float(i) / (SPIKES - 1) - 0.5
		var spot := wielder.global_position + aim.rotated(t * 1.4) * (SLAM_REACH + 30.0 + 22.0 * (1.0 - absf(t) * 2.0)) * get_attack_size()
		if Arena.current != null and not Arena.current.is_walkable(spot, 4.0):
			continue
		var spike := Spike.new()
		spike.weapon = self
		spike.owner_character = wielder
		spike.delay = 0.05 * i
		spike.position = spot
		world.add_child(spike)


## Called when the character makes a slam: every armed spike of theirs bursts.
static func shatter_for(character: BaseCharacter) -> void:
	for spike in spikes.duplicate():
		if is_instance_valid(spike) and spike.owner_character == character and spike.is_armed():
			spike.shatter()


class Spike extends Node2D:
	const RISE := 0.12
	var weapon: Earthshatter
	var owner_character: BaseCharacter
	var delay := 0.0
	var _age := 0.0
	var _shattered := -1.0
	var _height := randf_range(13.0, 18.0)
	var _lean := randf_range(-0.25, 0.25)
	var _chunks: Array = []  # [velocity]

	func _ready() -> void:
		z_index = 0
		Earthshatter.spikes.append(self)

	func _exit_tree() -> void:
		Earthshatter.spikes.erase(self)

	func is_armed() -> bool:
		return _shattered < 0.0 and _age >= delay + Earthshatter.ARM_TIME

	func shatter() -> void:
		if _shattered >= 0.0:
			return
		_shattered = _age
		for i in 8:
			_chunks.append(Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 90.0) + Vector2(0, -60))
		var world := get_parent()
		var size := weapon.get_attack_size() if is_instance_valid(weapon) else 1.0
		var radius := Earthshatter.SHATTER_RADIUS * size
		Lighting.flash(world, global_position, Earthshatter.GLOW, radius * 2.5, 0.25)
		AscFx.flash(world, global_position, "ring", Earthshatter.GLOW, radius, 0.3)
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			for c in BaseCharacter.find_living_near(get_tree(), weapon.get_wielder().get_target_groups(), global_position, radius):
				weapon.hit(c, weapon.get_damage() * Earthshatter.SHATTER_SHARE)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _shattered >= 0.0:
			if _age - _shattered > 0.6:
				queue_free()
		elif _age > delay + Earthshatter.SPIKE_TIME or not is_instance_valid(owner_character):
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if _age < delay:
			return
		if _shattered >= 0.0:
			var t := _age - _shattered
			var u := t / 0.6
			draw_circle(Vector2(0, -4), 5.0 + 10.0 * u, Color(0.75, 0.68, 0.6, 0.4 * (1.0 - u)))
			for v in _chunks:
				var p: Vector2 = v * t + Vector2(0, 220.0 * t * t)
				draw_rect(Rect2(p - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color(Earthshatter.STONE, 1.0 - u))
				draw_rect(Rect2(p - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), Color(Earthshatter.GLOW, 1.0 - u))
			return
		var grow := clampf((_age - delay) / RISE, 0.0, 1.0)
		var h := _height * grow
		var fade := clampf((delay + Earthshatter.SPIKE_TIME - _age) / 0.4, 0.0, 1.0)
		var tip := Vector2(_lean * h, -h)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 6.0, Color(0.15, 0.1, 0.08, 0.5 * fade))
		draw_set_transform(Vector2.ZERO)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), tip, Vector2(5, 0)]), Color(Earthshatter.STONE.darkened(0.15), fade))
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), tip, Vector2(-1, 0)]), Color(Earthshatter.STONE.lightened(0.15), fade))
		# Glowing cracks: brighter once armed, pulsing.
		if is_armed():
			var pulse := 0.6 + 0.4 * sin(_age * 6.0)
			draw_line(Vector2(0, -1), tip * 0.55 + Vector2(1, 0), Color(Earthshatter.GLOW, pulse * fade), 1.0)
			draw_line(tip * 0.4, tip * 0.4 + Vector2(-2, -2), Color(Earthshatter.GLOW, pulse * fade), 1.0)
