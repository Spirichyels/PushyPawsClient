extends Node3D

const SCENES := {
	"cat_decoy": preload("res://Effects/CatDecoy/CatDecoy.tscn"),
	"ice_lane": preload("res://Effects/IceLane/IceLane.tscn"),
	"swap": preload("res://Effects/Blink/Swap.tscn"),
	"reflect_pulse": preload("res://Effects/Reflection/ReflectPulse.tscn"),
	"meteor": preload("res://Effects/Meteor/Meteor.tscn"),
	"hook": preload("res://Effects/Hook/Hook.tscn"),
	"blink": preload("res://Effects/Blink/Blink.tscn"),
	"fireball": preload("res://Effects/Fireball/Fireball.tscn"),
	"frost_nova": preload("res://Effects/FrostNova/FrostNova.tscn"),
	"chain_lightning": preload("res://Effects/ChainLightning/ChainLightning.tscn"),
	"gravity_well": preload("res://Effects/GravityWell/GravityWell.tscn"),
	"shockwave": preload("res://Effects/Shockwave/Shockwave.tscn"),
	"dash": preload("res://Effects/Dash/Dash.tscn"),
	"regeneration": preload("res://Effects/Regeneration/Regeneration.tscn"),
	"mine": preload("res://Effects/Mine/Mine.tscn"),
}
const STATUS := preload("res://Effects/PlayerStatus/PlayerStatus.tscn")
var visuals := {}
var overlays := {}

func update_snapshot(snapshot: Dictionary) -> void:
	var keep := {}
	for effect in snapshot.get("effects", []):
		var kind: String = effect["kind"]
		if not SCENES.has(kind):
			continue
		var id := str(effect["id"])
		keep[id] = true
		if not visuals.has(id):
			visuals[id] = SCENES[kind].instantiate()
			add_child(visuals[id])
		visuals[id].apply_effect(effect, snapshot.get("players", {}))
	_prune(visuals, keep)
	var avatars: Dictionary = snapshot.get("players", {})
	_prune(overlays, avatars)
	for id in avatars:
		if not overlays.has(id):
			overlays[id] = STATUS.instantiate()
			add_child(overlays[id])
		overlays[id].apply_status(avatars[id])

func _prune(nodes: Dictionary, keep: Dictionary) -> void:
	for id in nodes.keys():
		if not keep.has(id):
			nodes[id].queue_free()
			nodes.erase(id)
