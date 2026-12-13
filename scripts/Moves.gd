extends RefCounted

const STRAIGHT := 0
const HOOK := 1
const LIFT := 2
const CROSS := 3
const AIR := 4
const DASH := 5
const VORTEX := 6
const ORBIT := 7
const COMET := 8
const METEOR := 9
const DELAY_FRAMES := 21
const CHAIN_FRAMES := 48
const COMET_INTERVAL := 8
const ORBIT_RANGE := 150.0
const SKILL_COOLDOWN := 10.0
const READY_DURATION := 1.35
const VORTEX_RANGE := 360.0
const METEOR_TIMES := [0.50, 0.82, 1.30]
const METEOR_DAMAGE := [24, 24, 88]
const METEOR_DURATION := 1.90
const METEOR_HITSTOP := 8

# These frames also select the contact key pose in FighterRig.
const ATTACKS := [
	{"name": "直拳", "contact": 6, "total": 16, "stop": 3, "damage": 11, "advance": 5.0, "sound": "straight"},
	{"name": "摆拳", "contact": 8, "total": 19, "stop": 4, "damage": 15, "advance": 10.0, "sound": "hook"},
	{"name": "上挑斩", "contact": 9, "total": 20, "stop": 5, "damage": 19, "advance": 14.0, "sound": "edge"},
	{"name": "双刃终结", "contact": 10, "total": 26, "stop": 7, "damage": 23, "advance": 29.0, "sound": "cross"},
	{"name": "空中斩击", "contact": 6, "total": 19, "stop": 4, "damage": 18, "advance": 0.0, "sound": "edge"},
	{"name": "疾光突进", "contact": 8, "total": 22, "stop": 5, "damage": 18, "advance": 80.0, "sound": "dash"},
	{"name": "引力星爆", "contact": 24, "total": 45, "stop": 7, "damage": 54, "advance": 0.0, "sound": "cross"},
	{"name": "星环回旋", "contact": 9, "total": 27, "stop": 6, "damage": 34, "advance": 0.0, "sound": "cross"},
	{"name": "流星连拳", "contact": 4, "total": 30, "stop": 2, "damage": 10, "advance": 22.0, "sound": "straight"},
]

static func next_attack(previous: int, gap: int, moving: bool) -> int:
	if gap <= CHAIN_FRAMES:
		match previous:
			STRAIGHT, DASH:
				return COMET if gap >= DELAY_FRAMES else HOOK
			HOOK:
				return ORBIT if gap >= DELAY_FRAMES else LIFT
			LIFT, COMET:
				return CROSS
	return DASH if moving else STRAIGHT

static func comet_frame(frame: int) -> int:
	return frame - mini(2, maxi(0, frame - 1) / COMET_INTERVAL) * COMET_INTERVAL

static func far_punch(frame: int) -> bool:
	return frame > COMET_INTERVAL and frame <= COMET_INTERVAL * 2
