extends Weapon
class_name ArcaneShards
## Skill gem (Witch): fires SHARDS glowing shards in a wide fan. Each picks
## a different enemy (the closest ones first; doubles up only when there
## are fewer enemies than shards) and curves in on it. A shard whose enemy
## dies turns to the nearest other one. Needs a wand or staff.

const SHARDS := 5
const SPEED := 260.0
const TURN := 7.0  # radians per second
const FAN := 120.0  # degrees
const RANGE := 320.0
const ARCANE := Color(0.6, 0.55, 1.0)


func _init() -> void:
	weapon_name = "Arcane Shards"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 5.0
	max_damage = 8.0
	attacks_per_second = 0.9
	attack_range = 200.0
	mana_cost = 8.0


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var count := SHARDS + maxi(get_projectile_count() - 1, 0)
	var targets := Weapon.sort_by_distance(BaseCharacter.find_living_near(get_tree(),
		wielder.get_target_groups(), wielder.global_position, get_attack_range() * 1.3), wielder.global_position)
	if targets.is_empty():
		targets = [target]
	var aim := wielder.global_position.direction_to(target.global_position)
	for i in count:
		var shard := Shard.new()
		shard.chosen = targets[i % targets.size()]
		shard.turn = TURN
		var spread := 0.0 if count == 1 else -FAN / 2.0 + FAN * i / (count - 1)
		shard.direction = aim.rotated(deg_to_rad(spread))
		shard.speed = SPEED
		shard.damage = get_damage()
		shard.crit = _last_roll_crit
		shard.elements = get_elements()
		shard.damage_type = get_main_damage_type()
		shard.target_groups = wielder.get_target_groups()
		shard.hit_radius = 7.0 * get_attack_size()
		shard.scale = Vector2.ONE * get_attack_size()
		shard.max_distance = RANGE * get_attack_range() / attack_range
		shard.color = ARCANE
		shard.chain_bounces = get_chain_bounces()
		shard.source = wielder
		shard.skill_tags = tags
		var palette := get_palette()
		if palette != null:
			shard.palette = palette
			shard.material = palette.get_material()
		wielder.modify_projectile(shard, self)
		wielder.get_parent().add_child(shard)
		shard.global_position = wielder.global_position + Vector2(0, -6)


## A shard that homes in on its own chosen enemy and leaves a sparkle trail.
class Shard extends Projectile:
	var chosen: BaseCharacter
	var turn := 7.0
	var _trail: Array[Vector2] = []
	var _spin := 0.0

	func _ready() -> void:
		super()
		Lighting.attach_glow(self, ArcaneShards.ARCANE, 35.0)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(chosen) or chosen.health <= 0.0:
			chosen = null
			var best := 200.0
			for c in BaseCharacter.find_living(get_tree(), target_groups):
				if _already_hit.has(c):
					continue
				var d := c.global_position.distance_to(global_position)
				if d < best:
					best = d
					chosen = c
		if chosen != null:
			var wanted := global_position.direction_to(chosen.global_position).angle()
			var step := clampf(angle_difference(direction.angle(), wanted), -turn * delta, turn * delta)
			direction = direction.rotated(step)
		_spin += delta * 14.0
		_trail.push_front(global_position)
		if _trail.size() > 7:
			_trail.pop_back()
		super(delta)
		rotation = 0.0
		queue_redraw()

	func _draw() -> void:
		for i in range(1, _trail.size()):
			var f := 1.0 - float(i) / _trail.size()
			draw_circle(_trail[i] - global_position, 2.2 * f, Color(ArcaneShards.ARCANE, 0.5 * f))
		super()

	func _draw_body() -> void:
		var p := PackedVector2Array()
		for k in 4:
			var r := 4.5 if k % 2 == 0 else 2.0
			p.append(Vector2.RIGHT.rotated(_spin + k * PI / 2.0) * r)
		draw_circle(Vector2.ZERO, 5.0, Color(ArcaneShards.ARCANE, 0.25))
		draw_colored_polygon(p, ArcaneShards.ARCANE)
		draw_circle(Vector2.ZERO, 1.5, Color(1, 1, 1, 0.95))
