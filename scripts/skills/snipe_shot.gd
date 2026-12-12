extends ProjectileWeapon
class_name SnipeShot
## Skill gem (Ranger): a slow-drawn, very fast, very long shot that always
## crits. It pierces every enemy in its path and ricochets off walls and
## rocks up to WALL_BOUNCES times (it can hit the same enemies again on the
## way back). Each wall hit throws sparks and stone chips and leaves a
## crack in the wall for a moment.

const WALL_BOUNCES := 3
const SHOT := Color(1.0, 0.92, 0.6)


func _init() -> void:
	weapon_name = "Snipe Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.5
	weapon_speed_multiplier = 0.6
	attack_type = AttackType.RANGED
	attack_range = 300.0
	mana_cost = 6.0
	projectile_speed = 650.0
	projectile_color = SHOT


## A snipe: every shot is a critical strike.
func get_crit_chance() -> float:
	return 1.0


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	projectile.pierce = -1
	projectile.wall_bounces = WALL_BOUNCES
	projectile.max_distance = get_attack_range() * 2.2
	projectile.hit_radius = 7.0 * get_attack_size()
	projectile.on_hit = func(p: Projectile, _t: BaseCharacter, _d: float):
		if p.get_parent() != null:
			Lighting.flash(p.get_parent(), p.global_position, SHOT, 30.0, 0.1)
	projectile.on_wall = func(at: Vector2, normal: Vector2):
		var world := projectile.get_parent()
		if world == null:
			return
		var fx := WallImpact.new()
		fx.normal = normal
		fx.incoming = projectile.direction
		fx.position = at
		world.add_child(fx)
		Lighting.flash(world, at, SHOT, 50.0, 0.15)


## Where the shot struck a wall: a flash, a fan of sparks bouncing off,
## stone chips falling, a puff of dust, and a crack that fades out.
class WallImpact extends Node2D:
	const LIFE := 1.4
	var normal := Vector2.LEFT
	var incoming := Vector2.RIGHT
	var _age := 0.0
	var _sparks: Array = []  # [velocity]
	var _chips: Array = []  # [velocity, spin]
	var _cracks: Array = []  # [angle, length]

	func _ready() -> void:
		z_index = 3
		var n := normal.normalized() if normal != Vector2.ZERO else -incoming
		for i in 10:
			_sparks.append(n.rotated(randf_range(-1.2, 1.2)) * randf_range(70.0, 160.0))
		for i in 5:
			_chips.append([n.rotated(randf_range(-0.9, 0.9)) * randf_range(25.0, 60.0) + Vector2(0, -30), randf_range(-8.0, 8.0)])
		for i in 6:
			_cracks.append([randf() * TAU, randf_range(3.0, 7.0)])

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := _age
		# The crack on the wall (stays a while).
		var crack_a := clampf(1.0 - (t - 0.6) / 0.8, 0.0, 1.0)
		for c in _cracks:
			var tip: Vector2 = Vector2.RIGHT.rotated(c[0]) * c[1]
			var mid: Vector2 = tip * 0.5 + Vector2.RIGHT.rotated(c[0] + 1.2) * 1.2
			draw_polyline(PackedVector2Array([Vector2.ZERO, mid, tip]), Color(0.1, 0.07, 0.05, 0.85 * crack_a), 1.0)
		draw_circle(Vector2.ZERO, 2.0, Color(0.12, 0.08, 0.06, crack_a))
		# Flash.
		if t < 0.12:
			var f := 1.0 - t / 0.12
			draw_circle(Vector2.ZERO, 9.0 * f + 2.0, Color(1.0, 0.95, 0.7, 0.8 * f))
		# Sparks: short streaks flying off and falling.
		if t < 0.35:
			var a := 1.0 - t / 0.35
			for v in _sparks:
				var p: Vector2 = v * t + Vector2(0, 120.0 * t * t)
				var tail: Vector2 = p - (v as Vector2).normalized() * 4.0
				draw_line(tail, p, Color(1.0, 0.85, 0.4, a), 1.2)
		# Stone chips tumbling down.
		if t < 0.7:
			var a := 1.0 - t / 0.7
			for chip in _chips:
				var p: Vector2 = chip[0] * t + Vector2(0, 160.0 * t * t)
				var s := 1.5
				var r: float = chip[1] * t
				draw_colored_polygon(PackedVector2Array([p + Vector2(-s, 0).rotated(r), p + Vector2(0, -s).rotated(r), p + Vector2(s, 0.5).rotated(r)]),
					Color(0.55, 0.5, 0.45, a))
		# Dust puff drifting out of the wall.
		if t < 0.9:
			var a := 1.0 - t / 0.9
			var drift := (normal if normal != Vector2.ZERO else -incoming).normalized() * 10.0 * t
			draw_circle(drift, 4.0 + 8.0 * t, Color(0.7, 0.65, 0.58, 0.35 * a))
