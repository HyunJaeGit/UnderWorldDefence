class_name TowerCatalog
extends RefCounted

enum AttackType { MELEE_SINGLE, MELEE_AREA, RANGED_SINGLE, RANGED_AREA }
enum EnemyFamily { ANIMAL, HUMAN, DIVINE }

const GUMIHO_TOWER := 5
const DOKKAEBI_TOWER := 6
const SPIRIT_SPLASH_RADIUS := 1.8
const AREA_ATTACK_RADIUS_BONUS := 0.45
const PROJECTILES = {
	0: {"scene": preload("res://assets/vfx/police_soul_bolt.glb"), "speed": 23.0, "scale": 0.88,
		"color": Color("ffdf87"), "trail_radius": 0.047, "impact_radius": 0.45},
	1: {"scene": preload("res://assets/vfx/reaper_crescent.glb"), "speed": 16.0, "scale": 0.78,
		"color": Color("fa9aff"), "trail_radius": 0.047, "impact_radius": 0.78},
	2: {"scene": preload("res://assets/vfx/ghost_spirit_orb.glb"), "speed": 13.0, "scale": 1.18,
		"color": Color("8d83ff"), "trail_radius": 0.082, "impact_radius": SPIRIT_SPLASH_RADIUS + AREA_ATTACK_RADIUS_BONUS},
	GUMIHO_TOWER: {"scene": preload("res://assets/vfx/gumiho_foxfire.tscn"), "speed": 20.0, "scale": 1.28,
		"color": Color("ff85cc"), "trail_radius": 0.068, "impact_radius": 0.58},
	DOKKAEBI_TOWER: {"scene": preload("res://assets/vfx/dokkaebi_shockwave.tscn"), "speed": 12.0, "scale": 1.12,
		"color": Color("f3bb62"), "trail_radius": 0.075, "impact_radius": 2.3 + AREA_ATTACK_RADIUS_BONUS, "grounded": true},
}
const BOXING_TOWER := 4
const BOXING_FOLLOW_UP := 6.0 / 30.0
const TOWER_RANK_NAMES := ["NORMAL", "RARE", "UNIQUE", "EPIC", "LEGEND"]
const COLORS = [Color("e6edf2"), Color("45a8ff"), Color("ffd44a"), Color("ff525b"), Color("cda3ff")]
const ENEMY_NAMES = ["뿔짐승", "질주병", "신성 결정"]
const UPGRADE_NAMES = ["근거리", "원거리"]
const ATTACK_TYPE_NAMES = ["근거리 단일", "근거리 범위", "원거리 단일", "원거리 범위"]
const ENEMY_TYPES = ["동물계", "인간계", "신계"]
const FAMILY_COLORS = [Color("ef9260"), Color("67d9c6"), Color("c093ff")]

# Array order matches the tower kind and the portrait atlas index.
const TOWERS: Array[Dictionary] = [
	{
		"title": "해골 경찰", "attack_name": "영혼 봉쇄", "description": "경관봉으로 혼령을 봉쇄합니다.",
		"model": preload("res://assets/combat/police_skeleton.glb"),
		"attack_type": AttackType.RANGED_SINGLE, "damage": 24.0, "reach": 5.2,
		"animation": &"attack_baton", "windup": 7.0 / 30.0, "cooldown": 0.53,
		"swipe_sound": true,
	},
	{
		"title": "저승사자", "attack_name": "사신의 낫", "description": "낫으로 혼을 가르는 일격입니다.",
		"model": preload("res://assets/combat/reaper.glb"),
		"attack_type": AttackType.RANGED_SINGLE, "damage": 66.0, "reach": 6.2,
		"animation": &"attack_reaper", "windup": 14.0 / 30.0, "cooldown": 1.5,
		"swipe_sound": true,
	},
	{
		"title": "처녀귀신", "attack_name": "원혼 파동", "description": "원혼의 파동으로 주변을 공격합니다.",
		"model": preload("res://assets/combat/maiden_ghost.glb"),
		"attack_type": AttackType.RANGED_AREA, "damage": 22.0, "reach": 4.6,
		"animation": &"attack_wail", "windup": 12.0 / 30.0, "cooldown": 1.0,
		"swipe_sound": false,
	},
	{
		"title": "늑대인간", "attack_name": "쌍발톱 난무", "description": "양쪽 발톱을 교차해 벱니다.",
		"model": preload("res://assets/combat/werewolf.glb"),
		"attack_type": AttackType.MELEE_SINGLE, "damage": 30.0, "reach": 3.2,
		"animation": &"attack_claws", "windup": 10.0 / 30.0, "cooldown": 0.62,
		"swipe_sound": true,
	},
	{
		"title": "나백수", "attack_name": "연속 복싱", "description": "잽과 크로스를 이어서 날립니다.",
		"model": preload("res://assets/combat/na_baeksu.glb"),
		"attack_type": AttackType.MELEE_SINGLE, "damage": 34.0, "reach": 3.5,
		"animation": &"attack_boxing", "windup": 8.0 / 30.0, "cooldown": 0.66,
		"swipe_sound": false,
	},
	{
		"title": "구미호", "attack_name": "여우불 탄환", "description": "여우불을 응축해 발사합니다.",
		"model": preload("res://assets/combat/gumiho.glb"),
		"attack_type": AttackType.RANGED_SINGLE, "damage": 36.0, "reach": 5.6,
		"animation": &"attack_foxfire", "windup": 13.0 / 24.0, "cooldown": 1.10,
		"swipe_sound": false,
	},
	{
		"title": "도깨비", "attack_name": "대지 강타", "description": "방망이 충격파로 주변을 내리칩니다.",
		"model": preload("res://assets/combat/dokkaebi.glb"),
		"attack_type": AttackType.MELEE_AREA, "damage": 48.0, "reach": 3.6,
		"animation": &"attack_club", "windup": 14.0 / 24.0, "cooldown": 0.90,
		"swipe_sound": true,
	},
]
