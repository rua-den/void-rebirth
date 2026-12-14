class_name RigSpec
extends RefCounted
## Geometry contract of the shared player rig. Units are rig-local pixels (feet centre is the
## origin, +X is forward, +Y is down). Local axes: every limb joint node is drawn along its own
## +Y axis, so rotation 0 hangs straight down and a POSITIVE rotation swings the free end
## backward (-X). The torso is drawn along -Y; a positive torso rotation leans it forward.

const THIGH: float = 16.2
const SHIN: float = 16.2
## Ankle joint height above the sole.
const ANKLE_H: float = 3.0
const TORSO: float = 17.0
const UPPER_ARM: float = 11.0
const FOREARM: float = 10.5
const HEAD_R: float = 6.4
## Offset from the neck joint (torso tip) to the head centre, in torso space.
const HEAD_OFFSET: Vector2 = Vector2(1.4, -6.2)
## Distance from the head centre to the top of helmet and hair (plume excluded).
const HEAD_TOP: float = 9.6
const SHOULDER_Y: float = -15.0
const SHOULDER_DEPTH: float = 1.6
const STAND_HIP_H: float = 34.0
const MAX_REACH: float = THIGH + SHIN - 0.15

## Distance travelled (rig-local units) per full run cycle (two steps); the stance foot moves back
## exactly STRIDE_STANCE units relative to the body while it is planted.
const STRIDE_STANCE: float = 28.0
const STANCE_DUTY: float = 0.46
const CYCLE_LENGTH: float = STRIDE_STANCE / STANCE_DUTY
## The documented measurement view: arena display scale 2.0 under the normal shell fit of 0.72.
const REFERENCE_VIEW_SCALE: float = 0.72
const MOVE_EPSILON: float = 0.04

## z_index of each drawn layer (back to front, art bible order).
const Z_BACK_ARM: int = 1
const Z_BACK_LEG: int = 2
const Z_CAPE: int = 3
const Z_TORSO: int = 4
const Z_GEAR: int = 5
const Z_FRONT_LEG: int = 6
const Z_HEAD: int = 7
const Z_HELMET: int = 8
const Z_FRONT_ARM: int = 9
const Z_WEAPON: int = 10
const Z_FX: int = 11

const ANCHORS: Array[StringName] = [
	&"HipAnchor", &"BodyAnchor", &"NeckAnchor", &"HeadAnchor", &"TrinketAnchor",
	&"BackShoulderAnchor", &"FrontShoulderAnchor", &"BackElbowAnchor", &"FrontElbowAnchor",
	&"BackHand", &"FrontHand", &"WeaponAnchor",
	&"BackKneeAnchor", &"FrontKneeAnchor", &"BackAnkleAnchor", &"FrontAnkleAnchor",
]
const GEAR_NODES: Array[StringName] = [
	&"WeaponGear", &"BodyGear", &"HelmetGear", &"TrinketGear",
	&"FrontShoulderGear", &"BackShoulderGear", &"FrontArmGear", &"BackArmGear",
	&"FrontLegGear", &"BackLegGear",
]
