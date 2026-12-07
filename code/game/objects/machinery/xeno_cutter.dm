/**
 * Advanced xenomorph cutter: the ship-side second step of xeno research.
 *
 * A corpse is dragged in, then an expert medic cuts selected parts out of it (see xeno_parts.dm) or drains its blood into a beaker.
 * Cut parts go to the xeno extractor (xeno_extractor.dm). Every removed part lowers what requisitions pay for the corpse.
 *
 * NOTE: the cutting time is a placeholder, tune it. The sprite is a placeholder too (2x3 tiles, bound box only).
 */

#define XENO_CUTTER_TIME (15 SECONDS)

/obj/machinery/xeno_cutter
	name = "advanced xenomorph cutter"
	desc = "A heavy ship-side machine that cuts parts out of xenomorph corpses and drains their blood. Drag a corpse that was already probed with the xenomorph analyzer onto it."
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
	/// The corpse inside
	var/mob/living/carbon/xenomorph/corpse
	/// The beaker for the drained blood
	var/obj/item/reagent_containers/glass/beaker/beaker

/obj/machinery/xeno_cutter/Destroy()
	if(corpse)
		corpse.forceMove(drop_location())
		corpse = null
	if(beaker)
		beaker.forceMove(drop_location())
		beaker = null
	return ..()

/obj/machinery/xeno_cutter/MouseDrop_T(atom/dropping, mob/user)
	. = ..()
	if(!isxeno(dropping) || !isliving(user))
		return
	if(!Adjacent(user) || user.incapacitated())
		return
	var/mob/living/carbon/xenomorph/target = dropping
	if(corpse)
		balloon_alert(user, "Already loaded")
		return
	if(!powered())
		balloon_alert(user, "No power")
		return
	if(user.skills.getRating(skill_type) < skill_threshold)
		balloon_alert(user, "Not skilled enough")
		return
	if(target.stat != DEAD)
		balloon_alert(user, "Target still alive")
		return
	if(!HAS_TRAIT(target, TRAIT_RESEARCHED))
		balloon_alert(user, "Probe it with the analyzer first")
		return
	target.forceMove(src)
	corpse = target
	balloon_alert(user, "Corpse loaded")
	updateUsrDialog()

/obj/machinery/xeno_cutter/attackby(obj/item/I, mob/user, params)
	. = ..()
	if(.)
		return
	if(!istype(I, /obj/item/reagent_containers/glass/beaker))
		return
	if(beaker)
		balloon_alert(user, "Beaker already loaded")
		return
	if(!user.transferItemToLoc(I, src))
		return
	beaker = I
	balloon_alert(user, "Beaker loaded")
	updateUsrDialog()

/obj/machinery/xeno_cutter/interact(mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(user) || user.skills.getRating(skill_type) < skill_threshold)
		balloon_alert(user, "Not skilled enough")
		return
	var/list/dat = list()
	dat += "<b>Beaker:</b> [beaker ? "[beaker.name] ([beaker.reagents.total_volume]/[beaker.reagents.maximum_volume] units) <a href='byond://?src=[text_ref(src)];eject_beaker=1'>Eject</a>" : "none"]<br>"
	if(!corpse)
		dat += "<b>Corpse:</b> none, drag a probed xenomorph corpse onto the machine."
	else
		dat += "<b>Corpse:</b> [corpse.name] <a href='byond://?src=[text_ref(src)];eject_corpse=1'>Eject</a><br>"
		dat += "<b>Requisitions would pay now:</b> [round(get_xeno_value_multiplier(corpse) * 100)]% of the full price<hr>"
		var/list/left = get_xeno_parts_left(corpse)
		if(!length(left))
			dat += "Nothing is left to cut."
		for(var/datum/xeno_part/part AS in left)
			if(part.id == "blood")
				dat += "Blood: [GLOB.xeno_blood_by_tier[corpse.tier]] units, -[round(part.price_share * 100)]% price <a href='byond://?src=[text_ref(src)];cut=[part.id]'>Drain into the beaker</a><br>"
			else
				dat += "[capitalize(part.name)]: -[round(part.price_share * 100)]% price <a href='byond://?src=[text_ref(src)];cut=[part.id]'>Cut out</a><br>"
	var/datum/browser/popup = new(user, "xeno_cutter", "<div align='center'>Advanced xenomorph cutter</div>", 400, 400)
	popup.set_content(dat.Join())
	popup.open()

/obj/machinery/xeno_cutter/Topic(href, href_list)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user) || !Adjacent(user) || user.incapacitated() || user.skills.getRating(skill_type) < skill_threshold)
		return
	if(href_list["eject_beaker"] && beaker && !working)
		beaker.forceMove(drop_location())
		user.put_in_hands(beaker)
		beaker = null
	if(href_list["eject_corpse"] && corpse && !working)
		corpse.forceMove(drop_location())
		corpse = null
	if(href_list["cut"])
		cut_part(user, href_list["cut"])
	updateUsrDialog()

/obj/machinery/xeno_cutter/proc/cut_part(mob/living/user, part_id)
	if(working || !corpse || !powered())
		return
	var/datum/xeno_part/part = GLOB.xeno_parts[part_id]
	if(!part || !part.fits(corpse) || HAS_TRAIT_FROM(corpse, TRAIT_XENO_PART_REMOVED, part.id))
		return
	var/blood_units = 0
	if(part.id == "blood")
		blood_units = GLOB.xeno_blood_by_tier[corpse.tier]
		if(!beaker)
			balloon_alert(user, "Insert a beaker first")
			return
		if(beaker.reagents.maximum_volume - beaker.reagents.total_volume < blood_units)
			balloon_alert(user, "Not enough room in the beaker")
			return
	working = TRUE
	use_power = ACTIVE_POWER_USE
	user.balloon_alert_to_viewers("Starts the cutter")
	var/success = do_after(user, XENO_CUTTER_TIME, NONE, src, BUSY_ICON_FRIENDLY)
	working = FALSE
	use_power = IDLE_POWER_USE
	//everything may have changed while we waited
	if(!success || QDELETED(corpse) || !powered())
		return
	if(part.id == "blood")
		if(!beaker || beaker.reagents.maximum_volume - beaker.reagents.total_volume < blood_units)
			return
		beaker.reagents.add_reagent(part.reagent, blood_units)
	else
		new /obj/item/xeno_part(drop_location(), part)
	ADD_TRAIT(corpse, TRAIT_XENO_PART_REMOVED, part.id)
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	balloon_alert(user, "Done")
