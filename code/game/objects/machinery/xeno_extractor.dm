/**
 * Xeno extractor: turns a xenomorph part cut by the advanced cutter into a reagent in a beaker. The part is used up.
 *
 * NOTE: the extraction time is a placeholder, tune it. The sprite is a placeholder too.
 */

#define XENO_EXTRACTOR_TIME (10 SECONDS)

/obj/machinery/xeno_extractor
	name = "xeno extractor"
	desc = "Extracts a reagent from a xenomorph body part. Insert a part and a beaker."
	icon = 'icons/obj/machines/chemical_machines.dmi'
	icon_state = "mixer0"
	density = TRUE
	anchored = TRUE
	use_power = IDLE_POWER_USE
	idle_power_usage = 50
	active_power_usage = 500
	var/skill_type = SKILL_MEDICAL
	var/skill_threshold = SKILL_MEDICAL_EXPERT
	var/working = FALSE
	var/obj/item/xeno_part/part
	var/obj/item/reagent_containers/glass/beaker/beaker

/obj/machinery/xeno_extractor/Destroy()
	part = null
	beaker = null
	return ..()

/obj/machinery/xeno_extractor/attackby(obj/item/I, mob/user, params)
	. = ..()
	if(.)
		return
	if(working)
		balloon_alert(user, "Working")
		return
	if(istype(I, /obj/item/xeno_part))
		if(part)
			balloon_alert(user, "Part already loaded")
			return
		if(!user.transferItemToLoc(I, src))
			return
		part = I
		balloon_alert(user, "Part loaded")
	else if(istype(I, /obj/item/reagent_containers/glass/beaker))
		if(beaker)
			balloon_alert(user, "Beaker already loaded")
			return
		if(!user.transferItemToLoc(I, src))
			return
		beaker = I
		balloon_alert(user, "Beaker loaded")
	else
		return
	updateUsrDialog()

/obj/machinery/xeno_extractor/interact(mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(user) || user.skills.getRating(skill_type) < skill_threshold)
		balloon_alert(user, "Not skilled enough")
		return
	var/list/dat = list()
	dat += "<b>Part:</b> [part ? "[part.name] <a href='byond://?src=[text_ref(src)];eject_part=1'>Eject</a>" : "none"]<br>"
	dat += "<b>Beaker:</b> [beaker ? "[beaker.name] ([beaker.reagents.total_volume]/[beaker.reagents.maximum_volume] units) <a href='byond://?src=[text_ref(src)];eject_beaker=1'>Eject</a>" : "none"]<br><hr>"
	if(part?.part)
		var/datum/reagent/result = GLOB.chemical_reagents_list[part.part.reagent]
		dat += "Gives [part.part.amount] units of [result.name].<br>"
	dat += "<a href='byond://?src=[text_ref(src)];extract=1'>[working ? "Extracting..." : "Extract"]</a>"
	var/datum/browser/popup = new(user, "xeno_extractor", "<div align='center'>Xeno extractor</div>", 350, 300)
	popup.set_content(dat.Join())
	popup.open()

/obj/machinery/xeno_extractor/Topic(href, href_list)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user) || !Adjacent(user) || user.incapacitated() || user.skills.getRating(skill_type) < skill_threshold)
		return
	if(href_list["eject_part"] && part && !working)
		part.forceMove(drop_location())
		user.put_in_hands(part)
		part = null
	if(href_list["eject_beaker"] && beaker && !working)
		beaker.forceMove(drop_location())
		user.put_in_hands(beaker)
		beaker = null
	if(href_list["extract"])
		start_extraction(user)
	updateUsrDialog()

/obj/machinery/xeno_extractor/proc/start_extraction(mob/living/user)
	if(working)
		return
	if(!powered())
		balloon_alert(user, "No power")
		return
	if(!part?.part || !beaker)
		balloon_alert(user, "Insert a part and a beaker")
		return
	if(beaker.reagents.maximum_volume - beaker.reagents.total_volume < part.part.amount)
		balloon_alert(user, "Not enough room in the beaker")
		return
	working = TRUE
	use_power = ACTIVE_POWER_USE
	addtimer(CALLBACK(src, PROC_REF(finish_extraction)), XENO_EXTRACTOR_TIME)

/obj/machinery/xeno_extractor/proc/finish_extraction()
	working = FALSE
	use_power = IDLE_POWER_USE
	if(!part?.part || !beaker || beaker.reagents.maximum_volume - beaker.reagents.total_volume < part.part.amount)
		visible_message(span_warning("[src] stops: the part or the beaker is gone."))
		return
	beaker.reagents.add_reagent(part.part.reagent, part.part.amount)
	QDEL_NULL(part)
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	visible_message(span_notice("[src] pings: extraction finished."))
	updateUsrDialog()
