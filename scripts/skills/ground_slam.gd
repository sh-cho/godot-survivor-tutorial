extends Weapon
class_name GroundSlam
## Skill gem (Barbarian): slams the ground and sends a shockwave forwards
## in a long strip. Everything in it is hit and launched into the air,
## where it hangs for AIR_TIME seconds (stunned) before dropping. The next
## hit a launched enemy takes while in the air deals double damage.
## Bosses are too heavy to launch: they're only staggered briefly.

const LENGTH := 115.0  # before attack size
const HALF_WIDTH := 26.0  # before attack size
const WAVE_TIME := 0.16  # the shockwave runs the length of the strip
const AIR_TIME := 1.6
const LIFT := 40.0
const AIR_BONUS := 2.0
const BOSS_STAGGER := 0.3
const EARTH := Color(0.8, 0.65, 0.45)
const DUST_SHEET := "res://assets/vfx/slam_impact.json"


func _init() -> void:
	weapon_name = "Ground Slam"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.0
	weapon_speed_multiplier = 0.8
	attack_type = AttackType.MELEE
	attack_range = 70.0
	mana_cost = 7.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var wave := Wave.new()
	wave.weapon = self
	wave.aim = aim
	wave.length = LENGTH * get_attack_size()
	wave.half_width = HALF_WIDTH * get_attack_size()
	wave.target_groups = wielder.get_target_groups()
	wave.palette = get_palette()
	wave.position = wielder.global_position + aim * 6.0
	wielder.get_parent().add_child(wave)
	var look := HeroAnimator.sheet_frames(DUST_SHEET)
	SkillPalette.apply(VfxBurst.spawn(wielder.get_parent(), wave.position + Vector2(0, 2), look["frames"], look["fps"], 0.7), wave.palette)


## Throws an enemy up and holds it there; see Juggle.
static func launch(c: BaseCharacter) -> void:
	var enemy := c as Enemy
	if enemy == null or enemy.enemy_type == Enemy.EnemyType.BOSS or enemy.knockback_chance <= 0.0:
		c.apply_stun(BOSS_STAGGER)
		return
	var existing: Node = c.get_meta("juggle") if c.has_meta("juggle") else null
	if is_instance_valid(existing):
		existing.relaunch()
		return
	var juggle := Juggle.new()
	juggle.target = c
	c.add_child(juggle)


## The shockwave: rolls forward along the strip, hitting what it reaches.
class Wave extends Node2D:
	const FADE := 0.45
	var weapon: GroundSlam
	var aim := Vector2.RIGHT
	var length := 115.0
	var half_width := 26.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _hit: Array = []
	var _rocks: Array = []  # [distance along, side offset, size]
	var _done_hits := false

	func _ready() -> void:
		z_index = 0
		var d := 8.0
		while d < length:
			_rocks.append([d, randf_range(-half_width, half_width) * 0.7, randf_range(2.0, 4.5)])
			d += randf_range(6.0, 10.0)

	func _physics_process(delta: float) -> void:
		_age += delta
		if not _done_hits:
			var reach := length * minf(_age / GroundSlam.WAVE_TIME, 1.0)
			var hits: Array = []
			for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position + aim * length * 0.5, length * 0.5 + half_width):
				if _hit.has(c):
					continue
				var local := c.global_position - global_position
				var along := local.dot(aim)
				var side := absf(local.dot(aim.orthogonal()))
				if along < -8.0 or along > reach or side > half_width:
					continue
				_hit.append(c)
				hits.append(c)
				if is_instance_valid(weapon) and weapon.get_wielder() != null:
					weapon.hit(c, weapon.get_damage())
				if c.health > 0.0:
					GroundSlam.launch(c)
			if _age >= GroundSlam.WAVE_TIME:
				_done_hits = true
				if is_instance_valid(weapon) and weapon.get_wielder() != null:
					var end := global_position + aim * length * 0.6
					weapon.trigger_super_slam(end, end + Vector2(0, 6), length * 0.5)
					weapon.trigger_volcano(Weapon.sort_by_distance(_hit, global_position))
		if _age >= GroundSlam.WAVE_TIME + FADE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var reach := length * minf(_age / GroundSlam.WAVE_TIME, 1.0)
		var fade := clampf(1.0 - (_age - GroundSlam.WAVE_TIME) / FADE, 0.0, 1.0)
		var side := aim.orthogonal()
		# A crack down the middle and chunks of rock jutting up behind the wave.
		draw_line(Vector2.ZERO, aim * reach, Color(0.2, 0.12, 0.08, 0.7 * fade), 2.0)
		for rock in _rocks:
			if rock[0] > reach:
				continue
			var at: Vector2 = aim * rock[0] + side * rock[1]
			var since: float = (_age - rock[0] / length * GroundSlam.WAVE_TIME)
			var h: float = rock[2] * (1.0 + 1.5 * clampf(1.0 - since * 4.0, 0.0, 1.0))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-rock[2], 0), at + Vector2(0, -h * 1.6), at + Vector2(rock[2], 0)]),
				Color(GroundSlam.EARTH.darkened(0.25), fade))
			draw_line(at + Vector2(-rock[2], 0), at + Vector2(0, -h * 1.6), Color(GroundSlam.EARTH.lightened(0.2), fade), 1.0)
		# Dust at the wave front.
		if _age < GroundSlam.WAVE_TIME + 0.1:
			var front := aim * reach
			draw_circle(front, half_width * 0.6, Color(0.85, 0.75, 0.6, 0.35))


## Holds an enemy up in the air: up fast, hangs (stunned) for most of
## AIR_TIME, drops at the end. The first hit it takes up there is doubled.
class Juggle extends Node:
	const RISE := 0.22
	const DROP := 0.22
	var target: BaseCharacter
	var _age := 0.0

	func _ready() -> void:
		target.set_meta("juggle", self)
		target.apply_stun(GroundSlam.AIR_TIME)
		target.velocity = Vector2.ZERO
		target.next_hit_multiplier = GroundSlam.AIR_BONUS

	## Hit again while up: stays up for another full AIR_TIME.
	func relaunch() -> void:
		_age = minf(_age, RISE)
		target.apply_stun(GroundSlam.AIR_TIME)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(target):
			queue_free()
			return
		_age += delta
		var h: float
		if _age < RISE:
			var u := _age / RISE
			h = 1.0 - (1.0 - u) * (1.0 - u)
		elif _age < GroundSlam.AIR_TIME - DROP:
			h = 1.0 + 0.06 * sin((_age - RISE) * 5.0)
		elif _age < GroundSlam.AIR_TIME:
			var u := (_age - (GroundSlam.AIR_TIME - DROP)) / DROP
			h = 1.0 - u * u
		else:
			h = 0.0
		target.air_lift = h * GroundSlam.LIFT
		target.air_scale = 1.0 + h * 0.15
		target.air_rotation = sin(_age * 3.0) * 0.25 * h
		if _age >= GroundSlam.AIR_TIME or target.health <= 0.0:
			_land()

	func _land() -> void:
		if is_instance_valid(target):
			target.next_hit_multiplier = 1.0  # unused bonus is lost on landing
			target.air_lift = 0.0
			target.air_scale = 1.0
			target.air_rotation = 0.0
			target.remove_meta("juggle")
			if target.health > 0.0 and target.get_parent() != null:
				AscFx.flash(target.get_parent(), target.global_position, "ring", Color(0.85, 0.75, 0.6), 12.0, 0.25)
		queue_free()
