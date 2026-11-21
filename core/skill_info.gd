class_name SkillInfo
extends RefCounted
## Plain-language names and one-line reminders for each skill, used by the
## recap cards of practice and review.

const NAMES := {
	"gravity": "Gravity",
	"apoapsis": "Apoapsis",
	"orbit": "Orbits",
	"ellipse": "Ellipses",
	"escape": "Escape velocity",
	"burns": "Prograde and retrograde burns",
	"circularise": "Circularising",
	"adjust": "Adjusting after launch",
}
const REMINDERS := {
	"gravity": "Gravity pulls every throw back down, and launch speed and angle decide where it lands.",
	"apoapsis": "The highest point of a flight is the apoapsis, and throwing harder raises it fast.",
	"orbit": "An orbit is falling around the planet and always missing it, thanks to sideways speed.",
	"ellipse": "A stretched orbit has a low point, the periapsis, and a high point, the apoapsis.",
	"escape": "Past the escape velocity, gravity can never pull you back.",
	"burns": "Prograde burns raise the opposite side of your orbit, and retrograde burns lower it.",
	"circularise": "Burn at an apsis to round out an orbit.",
	"adjust": "A launch gets you close; a short burn afterwards trims the orbit onto the target.",
}


static func skill_name(skill: String) -> String:
	return NAMES.get(skill, skill.capitalize())


static func reminder(skill: String) -> String:
	return REMINDERS.get(skill, "Keep practising this skill.")
