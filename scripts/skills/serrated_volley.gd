extends ProjectileWeapon
class_name SerratedVolley
## Skill gem (Ranger): a fan of 5 jagged arrows. Each hit makes the enemy
## bleed, and the bleeding stacks: every arrow that lands adds more, up to
## MAX_STACKS arrows' worth.

const BLEED_SHARE := 0.3  # bleed per second, per arrow, of the hit
const BLEED_TIME := 4.0
const MAX_STACKS := 5.0


func _init() -> void:
	weapon_name = "Serrated Volley"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.55
	weapon_speed_multiplier = 0.9
	attack_type = AttackType.RANGED
	attack_range = 210.0
	mana_cost = 5.0
	projectile_count = 5
	spread_degrees = 9.0
	projectile_speed = 380.0
	projectile_color = Color(0.85, 0.3, 0.3)


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	projectile.on_hit = func(_p: Projectile, target: BaseCharacter, damage: float):
		if target.health <= 0.0:
			return
		var per_hit := damage * BLEED_SHARE
		var current: float = target.dots["bleed"][0] if target.dots.has("bleed") else 0.0
		target.apply_dot("bleed", minf(current + per_hit, per_hit * MAX_STACKS), BLEED_TIME)
