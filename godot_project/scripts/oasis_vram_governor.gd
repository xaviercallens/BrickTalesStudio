class_name OasisVRAMGovernor
extends Node

## Gouverneur de budget VRAM & performances adapté de `xaviercallens/ReadyPlayerTogether`
## (`Oasis/scripts/autoload/vram_governor.gd`).
## Maintient un budget GPU confortable sur RTX 2070 (8 Go VRAM, <= 6,5 Go utilisés)
## ainsi que sur Meta Quest 3S (OpenXR 72/90 Hz).

enum Phase {
	EXPLORE,
	COMBAT,
	CINEMATIC,
	VR_QUEST,
}

const PHASE_PROFILES := {
	Phase.EXPLORE:   {"voice_ai": true,  "jepa_npc": true,  "ssr": false, "msaa": Viewport.MSAA_2X},
	Phase.COMBAT:    {"voice_ai": true,  "jepa_npc": true,  "ssr": true,  "msaa": Viewport.MSAA_2X},
	Phase.CINEMATIC: {"voice_ai": true,  "jepa_npc": false, "ssr": true,  "msaa": Viewport.MSAA_4X},
	Phase.VR_QUEST:  {"voice_ai": true,  "jepa_npc": false, "ssr": false, "msaa": Viewport.MSAA_2X},
}

signal phase_changed(new_phase: Phase, profile: Dictionary)

var current_phase: Phase = Phase.EXPLORE


func set_phase(phase: Phase) -> void:
	if phase == current_phase:
		return
	current_phase = phase
	var profile: Dictionary = PHASE_PROFILES[phase]
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = int(profile.get("msaa", Viewport.MSAA_2X))
	phase_changed.emit(phase, profile)


func get_profile() -> Dictionary:
	return PHASE_PROFILES[current_phase]


func get_phase_name() -> String:
	return Phase.keys()[current_phase]
