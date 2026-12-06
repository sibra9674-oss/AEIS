/**
 * Advanced xenomorph cutter: the ship-side second step of xeno research.
 *
 * The field analyzer (research_tools.dm) cuts a corpse roughly and gives the first research material.
 * The corpse is then brought here and an expert medic extracts the last pieces: one more research material of the same tier.
 * Every step lowers what requisitions pay for the corpse (see get_export_value in supply_export.dm).
 *
 * NOTE: the numbers below are placeholders, tune them. The sprite is a placeholder too (2x3 tiles, bound box only).
 */

/// What requisitions pay for a corpse probed by the field analyzer, as a part of the normal price
#define XENO_PROBED_VALUE_MULT 0.75
/// Same, after the advanced cutter took the leftovers (instead of, not on top of, the probed multiplier)
#define XENO_DISSECTED_VALUE_MULT 0.5
#define XENO_CUTTER_TIME (20 SECONDS)

/// Same tiers as the field analyzer: xeno tier -> research material
GLOBAL_LIST_INIT(xeno_cutter_rewards, list(
	XENO_TIER_ZERO = /obj/item/research_resource/xeno/tier_one,
	XENO_TIER_ONE = /obj/item/research_resource/xeno/tier_one,
	XENO_TIER_TWO = /obj/item/research_resource/xeno/tier_two,
	XENO_TIER_THREE = /obj/item/research_resource/xeno/tier_three,
	XENO_TIER_FOUR = /obj/item/research_resource/xeno/tier_four,
))

/obj/machinery/xeno_cutter
	name = "advanced xenomorph cutter"
	desc = "A heavy ship-side machine that extracts the last research material from xenomorph corpses. Drag a corpse that was already probed with the xenomorph analyzer onto it."
	icon = 'icons/obj/machines/bepis.dmi'
	icon_state = "chamber"
	density = TRUE
	anchored = TRUE
	use_power = IDLE_POWER_USE
	idle_power_usage = 100
	active_power_usage = 3000
	//2 tiles wide, 3 tall
	bound_width = 64
	bound_height = 96
	/// Skill needed to operate it (same as the field analyzer)
	var/skill_type = SKILL_MEDICAL
	var/skill_threshold = SKILL_MEDICAL_EXPERT
	var/working = FALSE

/obj/machinery/xeno_cutter/MouseDrop_T(atom/dropping, mob/user)
	. = ..()
	if(!isxeno(dropping) || !isliving(user))
		return
	if(!Adjacent(user) || user.incapacitated())
		return
	var/mob/living/carbon/xenomorph/corpse = dropping
	if(working)
		balloon_alert(user, "Already working")
		return
	if(!powered())
		balloon_alert(user, "No power")
		return
	if(user.skills.getRating(skill_type) < skill_threshold)
		balloon_alert(user, "Not skilled enough")
		return
	if(corpse.stat != DEAD)
		balloon_alert(user, "Target still alive")
		return
	if(!GLOB.xeno_cutter_rewards[corpse.tier])
		balloon_alert(user, "Nothing to extract")
		return
	if(!HAS_TRAIT(corpse, TRAIT_RESEARCHED))
		balloon_alert(user, "Probe it with the analyzer first")
		return
	if(HAS_TRAIT(corpse, TRAIT_XENO_DISSECTED))
		balloon_alert(user, "Already dissected")
		return

	working = TRUE
	use_power = ACTIVE_POWER_USE
	corpse.forceMove(src)
	user.balloon_alert_to_viewers("Starts the cutter")
	if(!do_after(user, XENO_CUTTER_TIME, NONE, src, BUSY_ICON_FRIENDLY))
		release(corpse)
		return
	release(corpse)
	ADD_TRAIT(corpse, TRAIT_XENO_DISSECTED, TRAIT_XENO_DISSECTED)
	var/reward_typepath = GLOB.xeno_cutter_rewards[corpse.tier]
	new reward_typepath(drop_location())
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	balloon_alert(user, "Extracted")

/// Puts the corpse back next to the machine and frees it
/obj/machinery/xeno_cutter/proc/release(atom/movable/corpse)
	corpse.forceMove(drop_location())
	working = FALSE
	use_power = IDLE_POWER_USE
