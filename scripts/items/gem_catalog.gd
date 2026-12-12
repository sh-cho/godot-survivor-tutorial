class_name GemCatalog
## Every skill and support gem. The shop sells the skills that suit your
## class (plus auras, which anyone can use).

const T := SkillTags.Tag

## [name, script path, description, classes ("" = any class)]
const SKILLS := [
	["Magic Bolt", "res://scripts/skills/magic_bolt.gd", "Fires a slow magic bolt.", "Witch"],
	["Fireball", "res://scripts/skills/fireball.gd", "Hurls a ball of fire.", "Witch"],
	["Corpse Explosion", "res://scripts/ascendancy/corpse_explosion.gd", "Blows up to 4 corpses near you, hurting\nenemies around them (more for bigger corpses).", "Witch"],
	["Spark", "res://scripts/skills/spark.gd", "Fires 4 slow sparks that crackle along a\nwandering path, hitting each enemy once.\nThey bounce off walls.", "Witch"],
	["Summon Skeletons", "res://scripts/skills/summon_skeletons.gd", "Raises skeleton warriors from corpses\nnear you (2, +1 every 5 gem levels).\nWeaker than Ethereal Summonings.\nOnly Minion supports fit.", "Witch"],
	["Zap", "res://scripts/skills/zap.gd", "A thunder strike hits an enemy, then\nlightning jumps to the next closest\nenemy, up to 3 times. Can shock.", "Witch"],
	["Ice Trap", "res://scripts/skills/ice_trap.gd", "Throws an ice trap by an enemy. When an\nenemy steps on it, it blows up in a frost\nexplosion. Chills.", "Witch"],
	["Ice Pillar", "res://scripts/skills/ice_pillar.gd", "Raises an ice pillar in the enemies' way.\nBreak it yourself: it shatters in a frost\nexplosion and a ring of ice spikes.", "Witch"],
	["Frost Nova", "res://scripts/skills/frost_nova.gd", "Every 3 seconds, while enemies are near,\na ring of frost bursts out around you.\nChills.", "Witch"],
	["Ice Bolt", "res://scripts/skills/ice_bolt.gd", "A fast shard of ice. Chills. Cold hits\non a chilled enemy build up until it\nfreezes solid (2s; less for magic, rare\nand bosses). Then it can't be chilled\nor frozen again for 4s.", "Witch"],
	["Ball Lightning", "res://scripts/skills/ball_lightning.gd", "A slow, crackling ball of lightning\nrolls towards an enemy through\neverything. Every 0.25s it zaps up to 3\nenemies near it. Can shock. Up to 3.", "Witch"],
	["Thunderstorm", "res://scripts/skills/thunderstorm.gd", "Summons a wide storm cloud over an enemy.\nFor 5s lightning hits a random spot under\nit every 0.3s, blasting everything around\nthe spot. Can shock.", "Witch"],
	["Contagion", "res://scripts/skills/contagion.gd", "Infects enemies in a small area: true\ndamage every 0.25s for 3s, ignoring\nresistances and energy shield. When an\ninfected enemy dies, it spreads to the\nenemies near it.", "Witch"],
	["Comet", "res://scripts/skills/comet.gd", "Calls down a comet on an enemy:\nbig cold damage in an area.", "Witch"],
	["Ailment Bomb", "res://scripts/skills/ailment_bomb.gd", "Targets only enemies with an ailment\n(burning, chilled, frozen, shocked,\npoisoned, bleeding, infected), the one\nwith the most first. It explodes: enemies\naround take 60% of the hit and catch\nevery ailment it had. More ailments,\na bigger blast.", "Witch"],
	["Frost Orb", "res://scripts/skills/frost_orb.gd", "An orb of ice drifts slowly towards an\nenemy for 4s, firing ice shards one at\na time round all 8 directions (from\nstraight down, anticlockwise). Chills.\nUp to 2 orbs.", "Witch"],
	["Fire Wall", "res://scripts/skills/fire_wall.gd", "Raises an arc of flames in front of you\nfor 4s. Enemies in it burn. Your own\nprojectiles that fly through it gain\nadded fire damage (not Aerial ones,\nminions' or falling ones). Up to 2.", "Witch"],
	["Phantom Ravens", "res://scripts/skills/phantom_ravens.gd", "3 ghostly ravens burst out together (4\nfrom gem level 10) and circle you, diving\nonto enemies to peck them and flying\nback. Fallen ravens return. Minion spell: needs no weapon.\nOnly Minion supports fit.", "Witch"],
	["Meteor Shower", "res://scripts/skills/meteor_shower.gd", "6 burning rocks rain down around you\nover 1.8s, aimed at nearby enemies. Each\ncrashes in a fiery blast and leaves a\nburning patch for 1.5s. Can ignite.", "Witch"],
	["Blight Bloom", "res://scripts/skills/blight_bloom.gd", "Plants a cursed flower by an enemy. For\n4s it puffs a blight cloud every 0.5s:\nchaos damage to all in it. Each kill in\nthe cloud makes it grow. Up to 2.", "Witch"],
	["Bone Spear", "res://scripts/skills/bone_spear.gd", "Hurls a spear of bone through every\nenemy in a line. Passing over a corpse\nshatters it and splits off 2 more spears\n(70% damage).", "Witch"],
	["Void Rift", "res://scripts/skills/void_rift.gd", "Tears open a rift by an enemy. For 1.2s\nit drags enemies around it inwards,\ngrazing them, then collapses in a burst\nthat hits everything close hard. Chaos.", "Witch"],
	["Arcane Shards", "res://scripts/skills/arcane_shards.gd", "Fires 5 shards in a wide fan. Each picks\na different enemy and curves in on it.", "Witch"],
	["Starfall Lance", "res://scripts/skills/starfall_lance.gd", "A bolt of light from the heavens comes\ndown on an enemy and follows it for 3s,\nburning everything at its foot every\n0.2s. Can shock. Up to 2.", "Witch"],
	["Power Shot", "res://scripts/skills/power_shot.gd", "Fires a powerful arrow.", "Ranger"],
	["Split Shot", "res://scripts/skills/split_shot.gd", "Fires 3 arrows in a fan.", "Ranger"],
	["Mirror Shot", "res://scripts/skills/mirror_shot.gd", "An arrow that bounces between\nup to 3 enemies.", "Ranger"],
	["Burning Arrow", "res://scripts/skills/burning_arrow.gd", "A flaming arrow that can ignite.", "Ranger"],
	["Arrow Barrage", "res://scripts/skills/arrow_barrage.gd", "Kneel and fire a volley into the sky:\narrows rain on an area in 3 waves,\n0.25s apart. Each wave hits everything\nin the area. You can't move while firing.", "Ranger"],
	["Bomb Barrage", "res://scripts/skills/bomb_barrage.gd", "Kneel and lob a bomb arrow: it explodes\non the target, then 4 smaller blasts go\noff around it in an X, turned 45 degrees\nfrom your shot. Fire damage.\nYou can't move while firing.", "Ranger"],
	["Mines", "res://scripts/skills/frost_mines.gd", "Kneel and fire 3 mines that land around\nyou (up to 9). An enemy stepping on one\nsets off a frost nova. Chills.\nYou can't move while firing.", "Ranger"],
	["Mirror Arrow", "res://scripts/skills/mirror_arrow.gd", "Every 15s, summons a clone with 15% of\nyour stats that taunts enemies.\nPut a skill gem that costs mana (not an\naura) in its FIRST socket: the clone uses\nit, with the other supports.", "Ranger"],
	["Barrage", "res://scripts/skills/barrage.gd", "Fires a volley of 3 arrows spread\nacross a 45 degree cone. More\nprojectiles fill the cone in; it\nnever gets wider.", "Ranger"],
	["Guiding Arrow", "res://scripts/skills/guiding_arrow.gd", "A homing arrow that curves in on\nthe nearest enemy, then turns to the\nnext closest one, hitting up to 3.\nGone when no enemy is close.", "Ranger"],
	["Cyclone Shot", "res://scripts/skills/cyclone_shot.gd", "Shoots an arrow wrapped in wind that\nbursts into a ball of wind after 75px.\nFor 2s it fires the skill in its FIRST\nsocket at the nearest enemy every 0.4s\n(50% damage). Takes arrows shot\nstraight (not Aerial ones).", "Ranger"],
	["Escape Shot", "res://scripts/skills/escape_shot.gd", "Fire an ice arrow and spring backwards.\nWhere it lands it bursts in a frost\nexplosion and leaves frozen ground for\n3s that slows enemies. Can't be hit\nmid-jump.", "Ranger"],
	["Frost Cone", "res://scripts/skills/frost_cone.gd", "Draw for 0.2s, then loose a very thin,\nvery long cone of frost. Cold damage,\na deep chill (60% slow for 3s) and a\nbig push towards freezing.", "Ranger"],
	["Tornado Shot", "res://scripts/skills/tornado_shot.gd", "An arrow that whips up a tornado where\nit lands. For 4s it wanders in loose,\nrandom circles, hitting enemies it\npasses through. Up to 3 at once.", "Ranger"],
	["Lightning Shot", "res://scripts/skills/lightning_shot.gd", "A lightning arrow. When it hits, the\nlightning bursts on through the enemy\nin a cone, hitting everyone inside for\nthe same damage. Can shock.", "Ranger"],
	["Toxic Wave", "res://scripts/skills/toxic_wave.gd", "Shoot a poison arrow into the ground: a\nwave of sludge rolls out along your aim,\nhitting and poisoning every enemy it\npasses (chaos damage). It leaves a trail\nof poison puddles for 2.5s that poison\nanyone standing in them.", "Ranger"],
	["Summon Companions", "res://scripts/skills/summon_companions.gd", "Calls a falcon, a prowler cat and a cave\nbear (2 of each from gem level 10). The\nfalcon dashes through enemies, slashing\nall around where it ends; the cat swipes,\nmaking them bleed; the bear slams the\nground, shoving back all around it. Minion spell: needs\nno weapon. Only Minion supports fit.", "Ranger"],
	["Blade Trap", "res://scripts/skills/blade_trap.gd", "Throws a blade trap in front of an enemy.\nWhen stepped on it flings a ring of\nspinning blades: damage around it, and\nall hit bleed. Up to 3 traps.", "Ranger"],
	["Snipe Shot", "res://scripts/skills/snipe_shot.gd", "A slow-drawn, very fast and long shot\nthat always crits, pierces every enemy and ricochets\noff walls and rocks up to 3 times.", "Ranger"],
	["Serrated Volley", "res://scripts/skills/serrated_volley.gd", "A fan of 5 jagged arrows. Each hit makes\nthe enemy bleed, stacking up to 5\narrows' worth.", "Ranger"],
	["Explosive Arrow", "res://scripts/skills/explosive_arrow.gd", "An arrow with a lit charge that sticks in\nthe enemy. 1s after the first lands, all\nthe charges in it go off in one fire\nblast: more arrows, a bigger blast.", "Ranger"],
	["Boomerang Glaive", "res://scripts/skills/boomerang_glaive.gd", "Hurls a spinning glaive that flies out,\nstops, and whips back to you, hitting\nevery enemy it passes both ways.", "Ranger"],
	["Heavy Strike", "res://scripts/skills/heavy_strike.gd", "A slow, heavy melee hit.", "Barbarian"],
	["Cleave", "res://scripts/skills/cleave.gd", "Hits the target and enemies around it.", "Barbarian"],
	["Leap Slam", "res://scripts/skills/leap_slam.gd", "Leap to an enemy and slam the ground,\nhitting all around and knocking them\nback (80% x the enemy's knockback\nchance; bosses never). Can't be hit\nin the air.", "Barbarian"],
	["Cyclone", "res://scripts/skills/cyclone.gd", "Spin, rapidly hitting every\nenemy around you. Each hit has a\nsmall chance to knock back (10% x the\nenemy's knockback chance; bosses never).", "Barbarian"],
	["Quake", "res://scripts/skills/quake.gd", "An upward swing that sends 5 waves\nof stone spikes out in a cone (1 to 5\nclusters). Each wave hits an enemy\nonce, with a 25% x the enemy's\nknockback chance to knock it back\n(bosses never).", "Barbarian"],
	["Earthquake", "res://scripts/skills/earthquake.gd", "A heavy slam into the ground sets off\na tremor that runs underground to an\nenemy and erupts under it, then on to\nanother enemy it hasn't hit yet, up to\n4 eruptions.", "Barbarian"],
	["Punt", "res://scripts/skills/punt.gd", "Kick the enemy in front of you into the\nbiggest group nearby. It crashes down,\nhitting and briefly stunning everything\naround where it lands. Bosses are too\nheavy: they take the crash where they stand.", "Barbarian"],
	["Hammer Drop", "res://scripts/skills/hammer_drop.gd", "Slam the ground: a giant hammer falls\non an enemy, crushing everything in a\nlarge area and stunning survivors.", "Barbarian"],
	["Earthen Roar", "res://scripts/skills/earthen_roar.gd", "Roar and the earth erupts: for 3s, rock\nspires burst up around you and shoot\nfire. Enemies in a burning spire take\nfire damage. Can ignite.", "Barbarian"],
	["Whirling Axes", "res://scripts/skills/whirling_axes.gd", "3 axes spin around you for 6s, hitting\nevery enemy they touch.", "Barbarian"],
	["Earth Wall", "res://scripts/skills/earth_wall.gd", "A stone wall bursts up beside a group of\nenemies, shoving and stunning any in its\nway, then topples onto the group:\nheavy damage and a stun.", "Barbarian"],
	["Reap", "res://scripts/skills/reap.gd", "A wide sweeping swing. Enemies caught\nright at the tip of the blade (the outer\nedge of its reach) take double damage.", "Barbarian"],
	["Steel Skin Charge", "res://scripts/skills/steel_skin_charge.gd", "Your skin turns to steel and you charge\nan enemy, throwing aside and hitting\neveryone in your path. For 5s: 50% less\ndamage taken and a shield (25% of your\nlife) that soaks up hits.", "Barbarian"],
	["Lightning Strike", "res://scripts/skills/lightning_strike.gd", "Two crackling slashes cut diagonally\nthrough an enemy, 0.3s apart, hitting\neverything along them with lightning.\nCan shock.", "Barbarian"],
	["Strength of Toukohama", "res://scripts/skills/strength_of_toukohama.gd", "Vanish and reappear behind an enemy\n(as far past it as you were in front,\nup to 70px), and the earth explodes\nunder it: massive damage in a large area.", "Barbarian"],
	["Flame Totems", "res://scripts/skills/flame_totems.gd", "Raises 3 flame totems around you. Each\nbreathes a stream of fire at the closest\nenemy until it dies or gets away. Minion spell: needs no\nweapon. Only Minion supports fit.", "Barbarian"],
	["Molten Ball", "res://scripts/skills/molten_ball.gd", "Conjures a ball of molten rock that rolls\nslowly at an enemy, shoving aside and\nburning all it touches. It bursts after a\nwhile (or at a wall), blasting enemies\nback. Spell: needs no weapon.", "Barbarian"],
	["Ground Slam", "res://scripts/skills/ground_slam.gd", "Slam a shockwave forwards in a long\nstrip. Enemies hit are launched and hang\nin the air for 1.6s, stunned; their next\nhit up there deals double damage.\nBosses are only staggered.", "Barbarian"],
	["Seismic Stomp", "res://scripts/skills/seismic_stomp.gd", "Stomp 3 times, each a bigger ring of\nforce. The third is the strongest and\nstuns for 1s. You stand still meanwhile.", "Barbarian"],
	["Sunder", "res://scripts/skills/sunder.gd", "Split the ground: a crack races forwards,\nhitting enemies along it. Each enemy hit\nerupts in a burst of rock that hits the\nenemies around it (50%).", "Barbarian"],
	["Earthshatter", "res://scripts/skills/earthshatter.gd", "Slam the ground and drive 5 stone spikes\nup ahead (6s). Your next slam shatters\nthem all: each bursts, hitting enemies\naround it.", "Barbarian"],
	["Rampage Combo", "res://scripts/skills/rampage_combo.gd", "A 3-hit chain: forehand swing, backhand\nswing, then an overhead slam (180%, short\nstun). Resets after 2s idle. The slam\nshatters Earthshatter spikes.", "Barbarian"],
	["Burning Aura", "res://scripts/skills/burning_aura.gd", "Burns enemies around you.\nCan ignite them.", ""],
	["Frost Aura", "res://scripts/skills/frost_aura.gd", "Chills (slows) enemies around you.", ""],
	["Storm Aura", "res://scripts/skills/storm_aura.gd", "Lightning around you that can shock\nenemies (they take more damage).", ""],
	["Haste", "res://scripts/skills/haste_aura.gd", "+15% attack and cast speed,\n+10% movement speed.", ""],
]


## A skill gem by name (null if there's none).
static func create_by_name(gem_name: String) -> SkillGem:
	for row in SKILLS:
		if row[0] == gem_name:
			return create_skill(row)
	return null


## Class skills need the class's main attribute: 20, +3 per gem level.
## Any-class auras need a little of one attribute: 0, +2 per level.
const CLASS_ATTRIBUTE := {"Witch": "intelligence", "Ranger": "dexterity", "Barbarian": "strength"}
const AURA_ATTRIBUTE := {"Burning Aura": "strength", "Frost Aura": "intelligence",
	"Storm Aura": "intelligence", "Haste": "dexterity"}


static func create_skill(row: Array) -> SkillGem:
	if row[3] == "":
		return SkillGem.create(row[0], load(row[1]), row[2], AURA_ATTRIBUTE.get(row[0], ""), 0, 2)
	return SkillGem.create(row[0], load(row[1]), row[2], CLASS_ATTRIBUTE.get(row[3], ""))


static func all_skills() -> Array[Item]:
	var gems: Array[Item] = []
	for row in SKILLS:
		gems.append(create_skill(row))
	return gems


## Skill gems for a class (by character_name), including any-class ones.
static func skills_for_class(class_name_: String) -> Array[Item]:
	var gems: Array[Item] = []
	for row in SKILLS:
		if row[3] == "" or row[3] == class_name_:
			gems.append(create_skill(row))
	return gems


## Support gems: name, supported tags (empty = any skill), then effects
## (the normal version's; see make_tier for Lesser and Greater).
const SUPPORTS := [
	["Multiple Projectiles", [T.PROJECTILE], {"added_projectiles": 2, "damage_multiplier": 0.75, "mana_cost_multiplier": 1.3}],
	["Brutality", [], {"damage_multiplier": 1.3, "mana_cost_multiplier": 1.2}],
	["Faster Attacks", [T.ATTACK], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}],
	["Faster Casting", [T.SPELL], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}],
	["Enlarge", [T.AREA, T.PROJECTILE], {"attack_size_multiplier": 1.5}],
	["Heavy Blows", [T.MELEE], {"damage_multiplier": 1.4, "attack_speed_multiplier": 0.9}],
	["Searing Heat", [T.FIRE], {"damage_multiplier": 1.35}],
	["Wide Aura", [T.AURA], {"attack_size_multiplier": 1.4}],
	["Minion Life", [T.MINION], {"minion_life_multiplier": 1.6}],
	["Chain Lightning", [T.SPELL, T.ATTACK], {"chain_bounces": 3, "mana_cost_multiplier": 1.2}],
	["Minion Damage", [T.MINION], {"minion_damage_multiplier": 1.5, "mana_cost_multiplier": 1.2}],
	["Super Slam", [T.SLAM], {"super_slam_damage": 0.8, "mana_cost_multiplier": 1.2}],
	["Ancestral Slam", [T.SLAM], {"ancestral_damage": 0.6, "mana_cost_multiplier": 1.3}],
	["Volcano Eruption", [T.SLAM], {"volcano_damage": 0.35, "mana_cost_multiplier": 1.25}],
]
const ALL_TIERS: Array = [SupportGem.Tier.LESSER, SupportGem.Tier.NORMAL, SupportGem.Tier.GREATER]
## How strong each tier's effects are next to the normal version's: every
## bonus (and drawback, and extra mana cost) is scaled by this much.
## Lesser: half, Greater: 1.5x. E.g. Multiple Projectiles: +1 / +2 / +3
## projectiles at 87% / 75% / 63% damage.
const TIER_STRENGTH := [0.5, 1.0, 1.5]
const TIER_PREFIX := ["Lesser ", "", "Greater "]
## How often each tier drops or is in the shop (Lesser is the most common).
const TIER_WEIGHT := [5, 3, 1]


## Every support gem, in the given tiers (default: all three).
static func all_supports(tiers: Array = ALL_TIERS) -> Array[Item]:
	var gems: Array[Item] = []
	for row in SUPPORTS:
		for tier in tiers:
			gems.append(make_tier(row, tier))
	return gems


## One support (a SUPPORTS row) in one tier.
static func make_tier(row: Array, tier: SupportGem.Tier) -> SupportGem:
	var strength: float = TIER_STRENGTH[tier]
	var effects := {}
	for property in row[2]:
		var value = row[2][property]
		if value is int:
			effects[property] = maxi(roundi(value * strength), 1)
		elif property.ends_with("_multiplier"):
			effects[property] = 1.0 + (value - 1.0) * strength
		else:
			effects[property] = value * strength
	var gem := _support(TIER_PREFIX[tier] + row[0], row[1], effects)
	gem.family = row[0]
	gem.tier = tier
	gem.rarity = int(tier) as Item.Rarity  # name colour: Lesser white, normal blue, Greater yellow
	return gem


## A random support gem in a random tier (Lesser most often).
static func random_support() -> SupportGem:
	var total := 0
	for weight in TIER_WEIGHT:
		total += weight
	var roll := randi() % total
	var tier := 0
	while roll >= TIER_WEIGHT[tier]:
		roll -= TIER_WEIGHT[tier]
		tier += 1
	return make_tier(SUPPORTS.pick_random(), tier)


static func _support(name: String, supported_tags: Array, effects: Dictionary) -> SupportGem:
	var gem := SupportGem.new()
	gem.item_name = name
	gem.supported_tags.assign(supported_tags)
	for property in effects:
		gem.set(property, effects[property])
	return gem
