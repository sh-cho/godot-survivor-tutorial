extends Weapon
class_name BoneSpear
## Skill gem (Witch): hurls a spear of bone that flies through every enemy
## in a line. When it passes over a corpse it shatters it and splits off
## SPLIT_COUNT more spears (angled SPLIT_ANGLE degrees off its path).
## Split spears don't split again. Needs a wand or staff.

const SPEED := 330.0
const RANGE := 260.0
const SPLIT_COUNT := 2
const SPLIT_ANGLE := 28.0
const SPLIT_DAMAGE := 0.7
const CORPSE_REACH := 12.0
const BONE := Color(0.93, 0.9, 0.8)


func _init() -> void:
	weapon_name = "Bone Spear"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 9.0
	max_damage = 14.0
	attacks_per_second = 0.9
	attack_range = 220.0
	mana_cost = 7.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var count := maxi(get_projectile_count(), 1)
	for i in count:
		fire(wielder.global_position, aim.rotated(deg_to_rad((i - (count - 1) / 2.0) * 10.0)), 1.0, true)


func fire(from: Vector2, direction: Vector2, damage_share: float, can_split: bool, max_distance: float = -1.0) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var spear := Spear.new()
	spear.weapon = self
	spear.can_split = can_split
	spear.direction = direction.normalized()
	spear.speed = SPEED
	spear.damage = get_damage() * damage_share
	spear.crit = _last_roll_crit
	spear.elements = get_elements()
	spear.damage_type = get_main_damage_type()
	spear.target_groups = wielder.get_target_groups()
	spear.hit_radius = 7.0 * get_attack_size()
	spear.scale = Vector2.ONE * get_attack_size()
	spear.max_distance = max_distance if max_distance > 0.0 else RANGE * get_attack_range() / attack_range
	spear.pierce = -1
	spear.color = BONE
	spear.chain_bounces = get_chain_bounces()
	spear.source = wielder
	spear.skill_tags = tags
	var palette := get_palette()
	if palette != null:
		spear.palette = palette
		spear.material = palette.get_material()
	wielder.modify_projectile(spear, self)
	wielder.get_parent().add_child(spear)
	spear.global_position = from


class Spear extends Projectile:
	var weapon: BoneSpear
	var can_split := true

	func _physics_process(delta: float) -> void:
		super(delta)
		if not can_split or is_queued_for_deletion() or not is_instance_valid(weapon):
			return
		var corpses := Corpse.find_near(get_tree(), global_position, BoneSpear.CORPSE_REACH)
		if corpses.is_empty():
			return
		can_split = false  # one split per spear
		corpses[0].consume("explode")
		AscFx.flash(get_parent(), global_position, "ring", BoneSpear.BONE, 14.0, 0.25)
		var left := maxf(max_distance - _distance_travelled, 80.0)
		for i in BoneSpear.SPLIT_COUNT:
			var side := -1.0 if i % 2 == 0 else 1.0
			var angle := deg_to_rad(BoneSpear.SPLIT_ANGLE) * side * (1.0 + floorf(i / 2.0))
			weapon.fire(global_position, direction.rotated(angle), BoneSpear.SPLIT_DAMAGE, false, left)

	func _draw_body() -> void:
		# A long bone shaft with a jagged tip and a knobbly end.
		draw_line(Vector2(-13, 0), Vector2(7, 0), Color(0.55, 0.5, 0.42), 3.5)
		draw_line(Vector2(-13, 0), Vector2(7, 0), BoneSpear.BONE, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(6, -3), Vector2(14, 0), Vector2(6, 3), Vector2(8, 0)]), BoneSpear.BONE)
		draw_circle(Vector2(-13, -1.2), 1.8, BoneSpear.BONE)
		draw_circle(Vector2(-13, 1.2), 1.8, BoneSpear.BONE)
