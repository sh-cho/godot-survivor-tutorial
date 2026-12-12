extends Weapon
class_name MoltenBall
## Skill gem (Barbarian): conjures a ball of molten rock that rolls slowly
## towards an enemy, shoving aside and burning everyone it rolls into.
## After TRAVEL pixels (or at a wall) it bursts: a big fiery blast that
## throws enemies back. Can ignite. Needs no weapon.

const SPEED := 58.0
const TRAVEL := 190.0
const BALL_RADIUS := 13.0  # before attack size
const TOUCH_SHARE := 0.5
const TOUCH_COOLDOWN := 0.6  # per enemy
const TOUCH_PUSH := 22.0
const BLAST_RADIUS := 52.0  # before attack size
const BLAST_SHARE := 1.6
const BLAST_PUSH := 40.0
const MAGMA := Color(1.0, 0.45, 0.1)


func _init() -> void:
	weapon_name = "Molten Ball"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.SPELL
	min_damage = 10.0
	max_damage = 16.0
	attacks_per_second = 0.5
	attack_range = 180.0
	mana_cost = 10.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var count := maxi(get_projectile_count(), 1)
	for i in count:
		var ball := Ball.new()
		ball.weapon = self
		ball.direction = aim.rotated(deg_to_rad((i - (count - 1) / 2.0) * 18.0))
		ball.size = get_attack_size()
		ball.travel = TRAVEL * get_attack_range() / attack_range
		ball.target_groups = wielder.get_target_groups()
		ball.palette = get_palette()
		ball.position = wielder.global_position + ball.direction * 10.0
		wielder.get_parent().add_child(ball)


class Ball extends Node2D:
	var weapon: MoltenBall
	var direction := Vector2.RIGHT
	var size := 1.0
	var travel := 190.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _moved := 0.0
	var _touched := {}  # enemy -> seconds until it can be hit again
	var _done := false

	func _ready() -> void:
		z_index = 1
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		Lighting.attach_glow(self, MoltenBall.MAGMA, 70.0)

	func _radius() -> float:
		return MoltenBall.BALL_RADIUS * size * minf(_age / 0.2, 1.0)

	func _physics_process(delta: float) -> void:
		_age += delta
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			queue_free()
			return
		var step := MoltenBall.SPEED * delta
		var next := global_position + direction * step
		if Arena.current != null and Arena.current.is_blocked(next + direction * _radius() * 0.5):
			_burst()
			return
		global_position = next
		_moved += step
		for enemy in _touched.keys():
			_touched[enemy] -= delta
			if _touched[enemy] <= 0.0 or not is_instance_valid(enemy):
				_touched.erase(enemy)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, _radius() + 6.0):
			if _touched.has(c):
				continue
			_touched[c] = MoltenBall.TOUCH_COOLDOWN
			weapon.hit(c, weapon.get_damage() * MoltenBall.TOUCH_SHARE)
			var away := (c.global_position - global_position).normalized()
			if away == Vector2.ZERO:
				away = direction
			# Pushed off to the side it was on, and a bit forwards.
			c.apply_knockback((away + direction * 0.5).normalized(), AscFx.push_distance(c, MoltenBall.TOUCH_PUSH))
		if _moved >= travel:
			_burst()
			return
		queue_redraw()

	func _burst() -> void:
		if _done:
			return
		_done = true
		var world := get_parent()
		var radius := MoltenBall.BLAST_RADIUS * size
		for sheet in ["res://assets/vfx/explosion_a.json", "res://assets/vfx/fire_burst_a.json"]:
			var look := HeroAnimator.sheet_frames(sheet)
			if not look["frames"].is_empty():
				SkillPalette.apply(VfxBurst.spawn(world, global_position, look["frames"], look["fps"], radius / 22.0, true), palette)
		var splash := Splash.new()
		splash.radius = radius
		splash.position = global_position
		world.add_child(splash)
		Lighting.flash(world, global_position, MoltenBall.MAGMA, radius * 3.0, 0.4)
		AscFx.flash(world, global_position, "ring", MoltenBall.MAGMA, radius, 0.3)
		AscFx.flash(world, global_position, "circle", Color(1.0, 0.6, 0.2, 0.35), radius, 0.2)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			weapon.hit(c, weapon.get_damage() * MoltenBall.BLAST_SHARE)
			var away := (c.global_position - global_position).normalized()
			if away == Vector2.ZERO:
				away = direction
			c.apply_knockback(away, AscFx.push_distance(c, MoltenBall.BLAST_PUSH))
		queue_free()

	func _draw() -> void:
		var r := _radius()
		draw_set_transform(Vector2(0, r * 0.7), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)
		var body := Vector2(0, -r * 0.3)
		draw_circle(body, r * 1.35, Color(1.0, 0.4, 0.05, 0.18))
		draw_circle(body, r, Color(0.35, 0.12, 0.05))
		# Glowing cracks turning as it rolls.
		var roll := _moved / maxf(r, 1.0) * signf(direction.x if absf(direction.x) > 0.1 else 1.0)
		for i in 5:
			var a := roll + TAU * i / 5.0
			var p1 := body + Vector2.RIGHT.rotated(a) * r * 0.2
			var p2 := body + Vector2.RIGHT.rotated(a + 0.4) * r * 0.85
			draw_line(p1, p2, Color(1.0, 0.6, 0.15), 1.6)
		var pulse := 0.5 + 0.5 * sin(_age * 8.0)
		draw_circle(body, r * 0.45, Color(1.0, 0.7, 0.25, 0.55 + 0.3 * pulse))
		draw_arc(body, r, 0.0, TAU, 24, Color(1.0, 0.45, 0.1, 0.7), 1.2)


## The burst's leftovers: a shockwave of heat, globs of lava flung out in
## arcs that splat where they land, and a scorched patch that cools down.
class Splash extends Node2D:
	const LIFE := 2.0
	const FLIGHT := 0.45
	var radius := 52.0
	var _age := 0.0
	var _globs: Array = []  # [landing offset, arc height, size]

	func _ready() -> void:
		z_index = 0
		for i in 12:
			var a := TAU * i / 12.0 + randf_range(-0.2, 0.2)
			var d := radius * randf_range(0.6, 1.15)
			_globs.append([Vector2(cos(a) * d, sin(a) * d * 0.6), randf_range(18.0, 34.0), randf_range(1.8, 3.2)])

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := _age
		var cool := clampf(1.0 - (t - 0.4) / (LIFE - 0.4), 0.0, 1.0)
		# Scorched ground: dark, with a glowing rim that cools.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, radius * 0.75, Color(0.12, 0.05, 0.02, 0.55 * cool))
		draw_arc(Vector2.ZERO, radius * 0.75, 0.0, TAU, 32, Color(1.0, 0.4, 0.05, 0.6 * cool * cool), 2.0)
		draw_circle(Vector2.ZERO, radius * 0.35, Color(1.0, 0.45, 0.1, 0.4 * cool * cool))
		# Heat shockwave.
		if t < 0.3:
			var u := t / 0.3
			draw_arc(Vector2.ZERO, radius * (0.4 + 0.9 * u), 0.0, TAU, 40, Color(1.0, 0.8, 0.4, 0.7 * (1.0 - u)), 3.0 * (1.0 - u) + 1.0)
		draw_set_transform(Vector2.ZERO)
		# Lava globs: fly in arcs, then lie glowing where they landed.
		for g in _globs:
			var land: Vector2 = g[0]
			var size: float = g[2]
			if t < FLIGHT:
				var u := t / FLIGHT
				var p: Vector2 = land * u + Vector2(0, -sin(u * PI) * g[1])
				draw_circle(p, size, Color(1.0, 0.55, 0.15))
				draw_circle(p, size * 0.5, Color(1.0, 0.9, 0.5))
				draw_line(p, p - land.normalized() * 5.0, Color(1.0, 0.45, 0.1, 0.5), size)
			else:
				var glow := clampf(1.0 - (t - FLIGHT) / (LIFE - FLIGHT), 0.0, 1.0)
				draw_set_transform(land, 0.0, Vector2(1.0, 0.6))
				draw_circle(Vector2.ZERO, size * 1.6, Color(0.2, 0.07, 0.03, 0.6 * glow))
				draw_circle(Vector2.ZERO, size * 0.9, Color(1.0, 0.45, 0.1, glow))
				draw_set_transform(Vector2.ZERO)
