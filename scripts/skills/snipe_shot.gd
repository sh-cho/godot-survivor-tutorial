extends ProjectileWeapon
class_name SnipeShot
## Skill gem (Ranger): a slow-drawn, very fast, very long shot that
## pierces every enemy in its path and ricochets off walls and rocks up to
## WALL_BOUNCES times (it can hit the same enemies again on the way back).

const WALL_BOUNCES := 3
const SHOT := Color(1.0, 0.92, 0.6)


func _init() -> void:
	weapon_name = "Snipe Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.7
	weapon_speed_multiplier = 0.6
	attack_type = AttackType.RANGED
	attack_range = 300.0
	mana_cost = 6.0
	projectile_speed = 650.0
	projectile_color = SHOT


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	projectile.pierce = -1
	projectile.wall_bounces = WALL_BOUNCES
	projectile.max_distance = get_attack_range() * 2.2
	projectile.hit_radius = 7.0 * get_attack_size()
	projectile.on_hit = func(p: Projectile, _t: BaseCharacter, _d: float):
		if p.get_parent() != null:
			Lighting.flash(p.get_parent(), p.global_position, SHOT, 30.0, 0.1)
