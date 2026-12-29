class_name PlayerInfo
extends RefCounted
## Всё, что игра знает об одном игроке. Здоровье и вещи считает хост, положение — сам игрок.

const CROUCH := 1
const RUN := 2
const LIGHT := 4
const AIR := 8
const PUSH := 16
const DESK := 32
## Занят ремонтом: руки у щитка, на антенне или на пиле.
const BUSY := 64

const HAND_EMPTY := 0
const HAND_LIGHT := 1
const HAND_GUN := 2
const HAND_TRAP := 3
const HAND_TOOLS := 4

var id := 0
var name := ""
var ready := false

var hp := Rules.HP_MAX
var alive := true
var flashlight := false
var shotgun := false
var loaded := 0
var shells := 0
var traps := 0
var tools := false

var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var flags := 0
var held := 0
var speed := 0.0
var last_hurt := -100.0

var avatar: Avatar = null


func head() -> Vector3:
	return pos + Vector3.UP * (1.05 if flags & CROUCH else 1.62)


func chest() -> Vector3:
	return pos + Vector3.UP * (0.7 if flags & CROUCH else 1.15)


func has(flag: int) -> bool:
	return flags & flag != 0


func pack() -> Array:
	return [name, hp, alive, flashlight, shotgun, loaded, shells, traps, tools]


func unpack(a: Array) -> void:
	name = a[0]
	hp = a[1]
	alive = a[2]
	flashlight = a[3]
	shotgun = a[4]
	loaded = a[5]
	shells = a[6]
	traps = a[7]
	tools = a[8]
