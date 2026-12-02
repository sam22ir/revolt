class_name FigureModel
extends RefCounted
## The camp's people (docs/camp-3d-plan.md, phase 3): which figure model each role is and which action it plays. Each figure is one
## skinned mesh on the shared skeleton (tools/blender/figures_export.py), and every figure carries the same actions. Pure: no nodes.

const ROOT := "res://art/camp_live/figures/"
## The roles: the troop types that are people (infantry and sniper; the tank and the truck are vehicles), and the camp's own people.
const INFANTRY := "infantry"
const SNIPER := "sniper"
const GUARD := "guard"
const FARMER := "farmer"
const RAIDER := "raider"
## The mule that pulls the cart (its own model: walk and idle only).
const MULE := "mule"
const ROLES := [INFANTRY, SNIPER, GUARD, FARMER, RAIDER, MULE]
const ACTIONS := ["idle", "walk", "run", "carry", "cheer", "attack", "fall"]
## The actions that repeat while they play. The fall is a single drop that holds its last pose.
const LOOPING := ["idle", "walk", "run", "carry", "cheer"]

## The model file of a role. A role the figures do not know is an infantryman (the camp's own soldier).
static func path_of(role: String) -> String:
	return ROOT + (role if ROLES.has(role) else INFANTRY) + ".glb"

## The action of a figure that is walking or standing still.
static func action_for(moving: bool) -> String:
	return "walk" if moving else "idle"

## Whether the figures' action set has this action.
static func has_action(action: String) -> bool:
	return ACTIONS.has(action)
