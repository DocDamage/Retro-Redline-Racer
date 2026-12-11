extends RefCounted
class_name RR_VehicleProfile
## Player-facing tier and specialty labels, spec sheets and the event focus that rewards a specialty.

const TIERS := {"economy":"Economy","sport":"Sport","performance":"Performance","grand_touring":"Grand Touring","supercar":"Supercar"}
const SPECIALTIES := {
	"balanced":{"label":"Balanced","focus":"","blurb":"No weak spot and no specialist bonus."},
	"sprinter":{"label":"Sprinter","focus":"drag","blurb":"Explosive launch, shorter gearing, lower top speed."},
	"speedster":{"label":"Top speed","focus":"circuit","blurb":"Highest top speed in its tier, slower to turn in."},
	"handler":{"label":"Grip handler","focus":"circuit","blurb":"Extra grip and steering lock, gives up top speed."},
	"drifter":{"label":"Drift","focus":"drift","blurb":"Loose rear, quick steering and slow tire wear."},
	"dirt":{"label":"Loose surface","focus":"rally","blurb":"Keeps grip on dirt, sand and grass; softer on asphalt."},
	"brawler":{"label":"Bruiser","focus":"elimination","blurb":"Heavy and armored; wins contact and shrugs off damage."},
	"stopper":{"label":"Late braker","focus":"circuit","blurb":"Brakes later than anything else in its tier."},
	"rain":{"label":"All-weather","focus":"rain","blurb":"Loses far less grip in the wet; slow tire wear."},
	"nitro":{"label":"Nitro","focus":"drag","blurb":"Stronger nitrous that refills faster."},
}
const FOCUS_NAMES := {"drag":"drag","circuit":"circuit","drift":"drift","rally":"rally and dirt","elimination":"elimination","rain":"wet-weather"}
## Payout multiplier when the car's specialty matches the event's focus.
const SPECIALIST_BONUS := 1.2

static func tier_label(definition: Dictionary) -> String:
	return str(TIERS.get(str(definition.get("tier","")),"Unrated"))

static func specialty(definition: Dictionary) -> String:
	var key := str(definition.get("specialty","balanced"))
	return key if SPECIALTIES.has(key) else "balanced"

static func specialty_label(definition: Dictionary) -> String:
	return str(SPECIALTIES[specialty(definition)].label)

## What a career event rewards. Wet events count as "rain" ahead of their race mode.
static func event_focus(event: Dictionary) -> String:
	if float(event.get("wetness",0.0)) >= 0.3 or str(event.get("weather_mode","")) == "rain":
		return "rain"
	var mode := str(event.get("mode","circuit"))
	if mode in ["drag","drift","elimination","rally"]:
		return mode
	if str(event.get("family","")) == "rally":
		return "rally"
	return "circuit"

static func matches_focus(definition: Dictionary, event: Dictionary) -> bool:
	var focus := str(SPECIALTIES[specialty(definition)].focus)
	return not focus.is_empty() and focus == event_focus(event)

static func spec_sheet(definition: Dictionary, stats: Dictionary = {}) -> String:
	var s: Dictionary = definition.get("stats",{}) if stats.is_empty() else stats
	var key := specialty(definition)
	var info: Dictionary = SPECIALTIES[key]
	var lines := PackedStringArray()
	lines.append("%s · %s" % [tier_label(definition),info.label])
	lines.append("Top %d km/h · Accel %.1f m/s² · Brake %.1f m/s²" % [roundi(float(s.top)*3.6),float(s.accel),float(s.brake)])
	var drive := "AWD" if float(s.front_drive) >= 0.3 and float(s.front_drive) < 0.9 else ("FWD" if float(s.front_drive) >= 0.9 else "RWD")
	lines.append("Grip %.2f · Dirt %.2f · %s · %d kg" % [float(s.mu),float(s.loose_grip),drive,int(s.mass)])
	lines.append("Nitro %.1f · Armor %.2f · Wet %.2f" % [float(s.get("boost_power",4.0)),float(s.get("durability",1.0)),float(s.get("wet_grip",1.0))])
	var focus := str(info.focus)
	lines.append(str(info.blurb) + ("" if focus.is_empty() else " +%d%% payout in %s events." % [roundi((SPECIALIST_BONUS-1.0)*100.0),FOCUS_NAMES[focus]]))
	return "\n".join(lines)
