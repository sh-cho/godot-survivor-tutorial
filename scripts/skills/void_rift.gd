extends Weapon
class_name VoidRift
## Skill gem (Witch): tears open a rift by an enemy. For PULL_TIME seconds
## it drags enemies around it towards its centre (bosses don't budge),
## grazing them with chaos damage, then collapses in a burst that hits
## everything close to it hard. Needs a wand or staff.

const PULL_TIME := 1.2
const PULL_RADIUS := 80.0  # before attack size
const PULL_SPEED := 70.0  # pixels per second at the edge
const GRAZE_INTERVAL := 0.3
const GRAZE_SHARE := 0.2
const BURST_RADIUS := 46.0  # before attack size
const BURST_SHARE := 1.0
const VOID := Color(0.45, 0.15, 0.7)
const EDGE := Color(0.85, 0.5, 1.0)


func _init() -> void:
	weapon_name = "Void Rift"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.CHAOS]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 22.0
	max_damage = 34.0
	attacks_per_second = 0.45
	attack_range = 200.0
	mana_cost = 13.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var rift := Rift.new()
	rift.weapon = self
	rift.pull_radius = PULL_RADIUS * get_attack_size()
	rift.burst_radius = BURST_RADIUS * get_attack_size()
	rift.target_groups = wielder.get_target_groups()
	rift.palette = get_palette()
	rift.position = at
	wielder.get_parent().add_child(rift)


class Rift extends Node2D:
	const OPEN := 0.2
	const BURST_FX := 0.45
	var weapon: VoidRift
	var pull_radius := 80.0
	var burst_radius := 46.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _next_graze := 0.15
	var _burst := false
	var _motes: Array = []  # [angle, distance, speed]

	func _ready() -> void:
		z_index = 0
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		Lighting.attach_glow(self, VoidRift.EDGE, 60.0)
		for i in 24:
			_motes.append([randf() * TAU, randf_range(0.3, 1.0) * pull_radius, randf_range(0.6, 1.4)])

	func _physics_process(delta: float) -> void:
		_age += delta
		if not _burst:
			if not is_instance_valid(weapon) or weapon.get_wielder() == null:
				queue_free()
				return
			_pull(delta)
			for m in _motes:
				m[0] += delta * 3.0 * m[2]
				m[1] -= delta * pull_radius * 0.9 * m[2]
				if m[1] < 3.0:
					m[1] = pull_radius * randf_range(0.8, 1.0)
					m[0] = randf() * TAU
			_next_graze -= delta
			if _next_graze <= 0.0:
				_next_graze += VoidRift.GRAZE_INTERVAL
				for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, pull_radius):
					weapon.hit(c, weapon.get_damage() * VoidRift.GRAZE_SHARE)
			if _age >= VoidRift.PULL_TIME:
				_collapse()
		elif _age >= VoidRift.PULL_TIME + BURST_FX:
			queue_free()
		queue_redraw()

	func _pull(delta: float) -> void:
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, pull_radius):
			var enemy := c as Enemy
			if enemy != null and (enemy.enemy_type == Enemy.EnemyType.BOSS or enemy.knockback_chance <= 0.0):
				continue
			var to := global_position - c.global_position
			var d := to.length()
			if d < 4.0:
				continue
			# Stronger near the edge, easing off as they reach the middle;
			# swirling a little as they're sucked in.
			var strength := VoidRift.PULL_SPEED * clampf(d / pull_radius + 0.3, 0.3, 1.0)
			var step := to.normalized().rotated(0.35) * minf(strength * delta, d - 3.0)
			var next := c.global_position + step
			if Arena.current == null or Arena.current.is_walkable(next, 4.0):
				c.global_position = next

	func _collapse() -> void:
		_burst = true
		var world := get_parent()
		Lighting.flash(world, global_position, VoidRift.EDGE, burst_radius * 3.0, 0.35)
		AscFx.flash(world, global_position, "implode", VoidRift.EDGE, pull_radius, 0.25)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, burst_radius):
			weapon.hit(c, weapon.get_damage() * VoidRift.BURST_SHARE)

	func _draw() -> void:
		if _burst:
			# The collapse: a dark flash and a violet ring blasting outwards.
			var u := (_age - VoidRift.PULL_TIME) / BURST_FX
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, burst_radius * (0.3 + 0.8 * u), Color(VoidRift.VOID, 0.6 * (1.0 - u)))
			draw_arc(Vector2.ZERO, burst_radius * (0.4 + 0.9 * u), 0.0, TAU, 40, Color(VoidRift.EDGE, 1.0 - u), 3.0 * (1.0 - u) + 1.0)
			for i in 10:
				var a := TAU * i / 10.0
				draw_line(Vector2.RIGHT.rotated(a) * burst_radius * 0.3 * (1.0 + u),
					Vector2.RIGHT.rotated(a) * burst_radius * (0.6 + 0.8 * u), Color(1.0, 0.8, 1.0, 1.0 - u), 1.5)
			draw_set_transform(Vector2.ZERO)
			return
		var open := clampf(_age / OPEN, 0.0, 1.0)
		var squeeze := 1.0 - 0.25 * clampf((_age - (VoidRift.PULL_TIME - 0.3)) / 0.3, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		# The pull area, faint.
		draw_arc(Vector2.ZERO, pull_radius, 0.0, TAU, 48, Color(VoidRift.EDGE, 0.25 * open), 1.0)
		# Motes spiralling in.
		for m in _motes:
			var p: Vector2 = Vector2.RIGHT.rotated(m[0]) * m[1]
			draw_circle(p, 1.2, Color(0.9, 0.7, 1.0, 0.7 * open))
		# The tear itself: a dark eye with a burning violet rim, turning.
		var r := 16.0 * open * squeeze
		draw_circle(Vector2.ZERO, r * 1.8, Color(VoidRift.VOID, 0.25))
		draw_circle(Vector2.ZERO, r, Color(0.05, 0.0, 0.08, 0.95))
		for i in 3:
			var a := _age * (4.0 + i) + TAU * i / 3.0
			draw_arc(Vector2.ZERO, r * (1.0 + 0.15 * i), a, a + 2.2, 16, Color(VoidRift.EDGE, 0.85 - 0.2 * i), 2.0 - 0.4 * i)
		draw_set_transform(Vector2.ZERO)
