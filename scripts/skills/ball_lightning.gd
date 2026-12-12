extends Weapon
class_name BallLightning
## Skill gem (Witch): a slow, crackling ball of lightning that rolls
## towards an enemy, passing through everything. It never hits by touch:
## every ZAP_INTERVAL seconds it zaps up to ZAP_TARGETS enemies within
## ZAP_RADIUS with small bolts. Gone after TRAVEL pixels or at a wall.
## Can shock. Up to MAX_BALLS at once. Needs a wand or staff.

const SPEED := 55.0
const TRAVEL := 260.0
const ZAP_INTERVAL := 0.25
const ZAP_RADIUS := 58.0
const ZAP_TARGETS := 3
const MAX_BALLS := 3
const LIGHTNING := Color(0.75, 0.85, 1.0)

var _balls: Array = []


func _init() -> void:
	weapon_name = "Ball Lightning"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.AREA, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 3.0
	max_damage = 7.0
	attacks_per_second = 0.6
	attack_range = 210.0
	mana_cost = 9.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	_balls = _balls.filter(func(b): return is_instance_valid(b))
	if _balls.size() >= MAX_BALLS:
		_balls.pop_front().finish()
	var count := maxi(get_projectile_count(), 1)
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	for i in count:
		var ball := Ball.new()
		ball.weapon = self
		ball.source = wielder
		ball.direction = aim.rotated(deg_to_rad((i - (count - 1) / 2.0) * 20.0))
		ball.size = get_attack_size()
		ball.travel = TRAVEL * get_attack_range() / attack_range
		ball.target_groups = wielder.get_target_groups()
		ball.palette = get_palette()
		ball.position = wielder.global_position + Vector2(0, -4)
		wielder.get_parent().add_child(ball)
		_balls.append(ball)


func _exit_tree() -> void:
	for ball in _balls:
		if is_instance_valid(ball):
			ball.queue_free()


class Ball extends Node2D:
	const FADE := 0.3
	var weapon: BallLightning
	var source: BaseCharacter
	var direction := Vector2.RIGHT
	var size := 1.0
	var travel := 260.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _moved := 0.0
	var _next_zap := 0.1
	var _ending := -1.0

	func finish() -> void:
		if _ending < 0.0:
			_ending = _age

	func _ready() -> void:
		z_index = 2
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		Lighting.attach_glow(self, _colour(), 70.0)

	func _colour() -> Color:
		return palette.get_colour() if palette != null else BallLightning.LIGHTNING

	func _physics_process(delta: float) -> void:
		_age += delta
		if _ending >= 0.0:
			if _age - _ending >= FADE:
				queue_free()
			queue_redraw()
			return
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			finish()
			return
		var step := BallLightning.SPEED * delta
		var next := global_position + direction * step
		if Arena.current != null and Arena.current.is_blocked(next):
			finish()
			return
		global_position = next
		_moved += step
		if _moved >= travel:
			finish()
		_next_zap -= delta
		if _next_zap <= 0.0:
			_next_zap += BallLightning.ZAP_INTERVAL
			_zap()
		queue_redraw()

	func _zap() -> void:
		var near := BaseCharacter.find_living_near(get_tree(), target_groups, global_position, BallLightning.ZAP_RADIUS * size)
		near.shuffle()
		var world := get_parent()
		for i in mini(near.size(), BallLightning.ZAP_TARGETS):
			var c: BaseCharacter = near[i]
			AscFx.bolt(world, global_position + Vector2(0, -4), c.global_position, _colour(), 1)
			weapon.hit(c, weapon.get_damage())

	func _draw() -> void:
		var alpha := 1.0
		if _ending >= 0.0:
			alpha = clampf(1.0 - (_age - _ending) / FADE, 0.0, 1.0)
		var r := 6.0 * size * (1.0 + (1.0 - alpha) * 0.6)
		var c := _colour()
		var lift := Vector2(0, -4)
		draw_set_transform(Vector2(0, 10), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.22 * alpha))
		draw_set_transform(Vector2.ZERO)
		draw_circle(lift, r * 2.0, Color(c, 0.15 * alpha))
		draw_circle(lift, r * 1.25, Color(c, 0.45 * alpha))
		draw_circle(lift, r * 0.8, Color(0.95, 0.97, 1.0, 0.95 * alpha))
		# Little arcs crackling round the surface, changing every frame.
		for i in 4:
			var a := randf() * TAU
			var p1 := lift + Vector2.RIGHT.rotated(a) * r * 0.6
			var p2 := lift + Vector2.RIGHT.rotated(a + randf_range(-0.6, 0.6)) * r * randf_range(1.4, 2.1)
			var mid := (p1 + p2) / 2.0 + Vector2(randf_range(-2, 2), randf_range(-2, 2))
			draw_polyline(PackedVector2Array([p1, mid, p2]), Color(1, 1, 1, 0.85 * alpha), 1.0)
