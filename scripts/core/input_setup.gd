extends RefCounted
## Registers the game's input actions in code (keyboard). Touch input goes
## through on-screen controls (GDD §9.5), never through these keys only.

const BINDINGS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
	"attack": [KEY_F],
	"map": [KEY_M],
	"run": [KEY_SHIFT],
	"crouch": [KEY_C],
	"diary": [KEY_J],
}


static func ensure_actions() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: Key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
