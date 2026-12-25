/**
 * Advanced xenomorph cutter: the ship-side second step of xeno research.
 *
 * A corpse is dragged in, then an expert medic cuts selected parts out of it (see xeno_parts.dm) or drains its blood into a beaker.
 * Cut parts are ground into reagents in an ordinary chemical grinder. Every removed part lowers what requisitions pay for the corpse.
 *
 * NOTE: the cutting time is a placeholder, tune it. The sprite is icons/obj/machines/xeno_cutter.dmi (96x64, 3x2 tiles).
 */

#define XENO_CUTTER_TIME (15 SECONDS)
/// Where the corpse is drawn on the machine sprite: the middle of the window (pixels from the machine origin; the sprite is 96x64, the window glass is x 29-66, y 16-45 from the top, big enough for a full-size 32x32 xenomorph)
#define XENO_CUTTER_BODY_X 32
#define XENO_CUTTER_BODY_Y 17


/obj/machinery/xeno_cutter
	name = "advanced xenomorph cutter"
	desc = "A heavy ship-side machine that cuts parts out of xenomorph corpses and drains their blood. Drag a corpse that was already probed with the xenomorph analyzer onto it."
	icon = 'icons/obj/machines/xeno_cutter.dmi'
	icon_state = "idle"
	density = TRUE
	anchored = TRUE
	use_power = IDLE_POWER_USE
	idle_power_usage = 100
	active_power_usage = 3000
	//3 tiles wide, 2 tall (the sprite is 96x64)
	bound_width = 96
	bound_height = 64
	/// Skill needed to operate it (same as the field analyzer)
	var/skill_type = SKILL_MEDICAL
	var/skill_threshold = SKILL_MEDICAL_EXPERT
	var/working = FALSE
	/// For the progress bar of the interface
	var/cut_started = 0
	var/cut_duration = 0
	var/cutting_name = ""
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
	update_appearance()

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

/obj/machinery/xeno_cutter/interact(mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(user) || user.skills.getRating(skill_type) < skill_threshold)
		balloon_alert(user, "Not skilled enough")
		return
	ui_interact(user)

/obj/machinery/xeno_cutter/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "XenoCutter", name)
		ui.open()

/obj/machinery/xeno_cutter/ui_data(mob/user)
	. = list()
	.["working"] = working
	.["cuttingName"] = cutting_name
	.["progress"] = working && cut_duration ? clamp((world.time - cut_started) / cut_duration, 0, 1) : 0
	.["hasCorpse"] = !!corpse
	var/list/beaker_data = null
	if(beaker)
		var/list/contents_data = list()
		for(var/datum/reagent/R AS in beaker.reagents.reagent_list)
			contents_data += list(list("name" = R.name, "volume" = R.volume, "color" = R.color))
		beaker_data = list("name" = beaker.name, "volume" = beaker.reagents.total_volume, "max" = beaker.reagents.maximum_volume, "contents" = contents_data)
	.["beaker"] = beaker_data
	if(!corpse)
		return
	.["corpseName"] = corpse.name
	.["corpseTier"] = corpse.tier
	.["priceMult"] = get_xeno_value_multiplier(corpse)
	var/list/parts_data = list()
	for(var/id in GLOB.xeno_parts)
		var/datum/xeno_part/part = GLOB.xeno_parts[id]
		if(!part.fits(corpse))
			continue
		var/datum/reagent/result = GLOB.chemical_reagents_list[part.reagent]
		parts_data += list(list(
			"id" = part.id,
			"reagent" = result.name,
			"reagentColor" = result.color,
			"name" = part.name,
			"share" = part.price_share,
			"isBlood" = part.id == "blood",
			"amount" = part.id == "blood" ? GLOB.xeno_blood_by_tier[corpse.tier] : part.amount,
			"removed" = !!HAS_TRAIT_FROM(corpse, TRAIT_XENO_PART_REMOVED, part.id),
		))
	.["parts"] = parts_data

/obj/machinery/xeno_cutter/ui_act(action, list/params)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user) || user.skills.getRating(skill_type) < skill_threshold)
		return
	switch(action)
		if("eject_beaker")
			if(!beaker || working)
				return
			beaker.forceMove(drop_location())
			user.put_in_hands(beaker)
			beaker = null
			return TRUE
		if("eject_corpse")
			if(!corpse || working)
				return
			corpse.forceMove(drop_location())
			corpse = null
			update_appearance()
			return TRUE
		if("cut")
			cut_part(user, params["id"])
			return TRUE

/obj/machinery/xeno_cutter/update_icon_state()
	. = ..()
	icon_state = working ? "working" : "idle"

/// The corpse is drawn on the table, with the manipulators over it
/obj/machinery/xeno_cutter/update_overlays()
	. = ..()
	if(corpse)
		var/mutable_appearance/body = mutable_appearance(corpse.icon, corpse.icon_state, layer + 0.1)
		body.pixel_x = XENO_CUTTER_BODY_X
		body.pixel_y = XENO_CUTTER_BODY_Y
		. += body
	. += mutable_appearance(icon, working ? "arms_working" : "arms", layer + 0.2)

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
	cut_started = world.time
	cut_duration = XENO_CUTTER_TIME
	cutting_name = part.name
	update_appearance()
	user.balloon_alert_to_viewers("Starts the cutter")
	var/success = do_after(user, XENO_CUTTER_TIME, NONE, src, BUSY_ICON_FRIENDLY)
	working = FALSE
	use_power = IDLE_POWER_USE
	update_appearance()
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
	update_appearance()
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	balloon_alert(user, "Done")
