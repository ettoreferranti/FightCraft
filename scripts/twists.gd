class_name Twists
## Silly rules that change a single round. Game.twist is this round's ("" for none).

const INFO := {
	"moon": ["Moon", "Hardly any gravity: jump high, send people sailing"],
	"heads": ["Big heads", "Easy to hit from above: jump on them, or chop"],
	"hammers": ["Hammer time", "Everybody gets a warhammer"],
	"glass": ["Glass", "One proper hit and you are out. Block, parry, dodge!"],
	"bouncy": ["Bouncy", "Every hit sends you flying, and walls throw you back"],
}
## What the host can choose: a rule for all rounds, or always the same twist.
const CHOICES := {"surprise": "Surprise", "always": "Always", "never": "Never"}
## Chance of a twist with "surprise" after 0, 1, 2... rounds without one: never more than three in a row.
const CHANCES := [0.15, 0.35, 0.6, 1.0]


static func all_choices() -> Array:
	return CHOICES.keys() + INFO.keys()


static func choice_name(choice: String) -> String:
	return CHOICES[choice] if CHOICES.has(choice) else INFO[choice][0]


## This round's twist. All of them come once, in any order, before one comes again: `bag` holds those
## still to come. Never the same one twice in a row, unless it was chosen.
static func pick(choice: String, last: String, plain := 0, bag := []) -> String:
	if INFO.has(choice):
		return choice
	if choice == "never" or choice == "surprise" and randf() > CHANCES[mini(plain, CHANCES.size() - 1)]:
		return ""
	if bag.is_empty():
		bag.append_array(INFO.keys())
		bag.shuffle()
		if bag[-1] == last:
			bag.push_front(bag.pop_back())
	return bag.pop_back()


## Compared to the usual gravity.
static func gravity() -> float:
	return 0.35 if Game.twist == "moon" else 1.0


static func hammer(loadout: Dictionary) -> Dictionary:
	return loadout.merged({"head": 3, "ranged": 0}, true)
