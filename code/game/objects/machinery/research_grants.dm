/**
 * Research grants.
 *
 * The researcher gets procedurally generated grants: "make a mixture of these reagents". Each grant has a random name and a random recipe
 * made of existing reagents. Mix it in a beaker, put the beaker (and for the upper tiers an alien research material) into the grants console,
 * wait for the analysis and the requisitions get supply points.
 *
 * Tiers (by number of components, the xeno material is required from tier 3):
 * - tier 1: 2 reagents, exact amounts shown
 * - tier 2: 3 reagents, only the proportions are hidden, the console tells what is off after a failed analysis
 * - tier 3: 4 reagents + alien material tier 2 or better
 * - tier 4: 5 reagents + alien material tier 3 or better
 * The rewards use the same scale as the research console (research.dm).
 */

#define GRANT_TIER_COUNT 4
/// Recipe amounts come in multiples of this and a mixture may be off by this much per reagent
#define GRANT_UNIT 5
#define GRANT_TOLERANCE 1
/// Biggest total volume a recipe may have (what a regular beaker holds)
#define GRANT_MAX_VOLUME 60
/// How long a completed grant slot stays empty before a new grant appears
#define GRANT_REFRESH_TIME (5 MINUTES)

/// tier (list index) -> /datum/research_grant, null while the slot waits for a refresh
GLOBAL_LIST_INIT(research_grants, new /list(GRANT_TIER_COUNT))
/// tier (list index) -> world.time when the slot may get a new grant
GLOBAL_LIST_INIT(research_grants_refresh_at, new /list(GRANT_TIER_COUNT))

/// Reagents the generator may use: plain elements that the chem dispensers can give. Sets that would react are rejected, see grant_set_reacts()
GLOBAL_LIST_INIT(research_grant_pool, list(
	/datum/reagent/aluminum,
	/datum/reagent/carbon,
	/datum/reagent/copper,
	/datum/reagent/iron,
	/datum/reagent/lithium,
	/datum/reagent/mercury,
	/datum/reagent/silicon,
	/datum/reagent/sulfur,
	/datum/reagent/sodium,
	/datum/reagent/potassium,
	/datum/reagent/chlorine,
	/datum/reagent/phosphorus,
	/datum/reagent/fluorine,
	/datum/reagent/nitrogen,
	/datum/reagent/oxygen,
	/datum/reagent/hydrogen,
	/datum/reagent/silver,
	/datum/reagent/water,
))

/// Alien research materials and their level, a grant may ask for a minimum level
GLOBAL_LIST_INIT(research_grant_xeno_levels, list(
	/obj/item/research_resource/xeno/tier_one = 1,
	/obj/item/research_resource/xeno/tier_two = 2,
	/obj/item/research_resource/xeno/tier_three = 3,
	/obj/item/research_resource/xeno/tier_four = 4,
))

/// Tier settings: number of reagents, reward, analysis time, minimum alien material level (0 = none), proportions hidden
GLOBAL_LIST_INIT(research_grant_tiers, list(
	list("components" = 2, "reward" = 50, "time" = 30 SECONDS, "xeno" = 0, "hidden" = FALSE),
	list("components" = 3, "reward" = 150, "time" = 60 SECONDS, "xeno" = 0, "hidden" = TRUE),
	list("components" = 4, "reward" = 250, "time" = 90 SECONDS, "xeno" = 2, "hidden" = TRUE),
	list("components" = 5, "reward" = 800, "time" = 120 SECONDS, "xeno" = 3, "hidden" = TRUE),
))

/// TRUE if any chemical reaction could happen between the reagents of this list (a reaction needs only reagents from the list)
/proc/grant_set_reacts(list/reagent_types)
	for(var/id in GLOB.chemical_reactions_list)
		for(var/datum/chemical_reaction/reaction AS in GLOB.chemical_reactions_list[id])
			var/reacts = TRUE
			for(var/required in reaction.required_reagents)
				if(!(required in reagent_types))
					reacts = FALSE
					break
			if(reacts)
				return TRUE
	return FALSE

/// Makes a recipe (reagent typepath = units) with the given number of components that does not react on its own, null if it could not
/proc/generate_grant_recipe(components)
	for(var/attempt in 1 to 50)
		var/list/candidates = GLOB.research_grant_pool.Copy()
		var/list/picked = list()
		for(var/i in 1 to components)
			picked += pick_n_take(candidates)
		if(grant_set_reacts(picked))
			continue
		var/list/recipe = list()
		var/total = 0
		for(var/reagent_type in picked)
			var/units = rand(1, 3) * GRANT_UNIT
			recipe[reagent_type] = units
			total += units
		if(total > GRANT_MAX_VOLUME)
			continue
		return recipe
	return null

/// When TRUE the researcher has switched fultons to "capture": alien corpses are delivered to the research room instead of being sold.
/// Nothing switches it back automatically, a researcher who forgets it (or leaves the round) leaves requisitions without those points.
GLOBAL_VAR_INIT(fulton_to_researcher, FALSE)
/// Where fultoned alien corpses land, put one on the researcher's table
GLOBAL_LIST_EMPTY(research_fulton_drops)

/obj/effect/landmark/research_fulton_drop
	name = "research fulton drop"
	icon_state = "clockwork_orange"

/obj/effect/landmark/research_fulton_drop/Initialize(mapload)
	. = ..()
	GLOB.research_fulton_drops += src

/obj/effect/landmark/research_fulton_drop/Destroy()
	GLOB.research_fulton_drops -= src
	return ..()

/// The turf a fultoned alien corpse goes to, null if the switch is off or the map has no drop point (then it is sold as usual)
/proc/get_research_fulton_drop()
	if(!GLOB.fulton_to_researcher || !length(GLOB.research_fulton_drops))
		return null
	var/obj/effect/landmark/research_fulton_drop/drop = pick(GLOB.research_fulton_drops)
	return get_turf(drop)

/// Called by the fulton pack when the balloon is gone
/proc/deliver_fultoned_corpse(atom/movable/corpse, turf/destination, trait_source)
	if(QDELETED(corpse))
		return
	if(isliving(corpse))
		REMOVE_TRAIT(corpse, TRAIT_IMMOBILE, trait_source)
	corpse.forceMove(destination)
	destination.visible_message(span_notice("[corpse] lands here, delivered by a fulton."))

/// An export pad for the research room that cannot be unbolted
/obj/machinery/exportpad/research
	anchored = TRUE
	wrenchable = FALSE

/// Fills every empty grant slot whose refresh time has passed
/proc/refresh_research_grants()
	for(var/tier in 1 to GRANT_TIER_COUNT)
		if(GLOB.research_grants[tier])
			continue
		if(world.time < GLOB.research_grants_refresh_at[tier])
			continue
		var/datum/research_grant/grant = new(tier)
		if(grant.recipe)
			GLOB.research_grants[tier] = grant
		else
			qdel(grant)

/datum/research_grant
	var/name
	var/tier
	var/reward
	var/analysis_time
	/// Minimum alien material level, 0 if none is needed
	var/xeno_level = 0
	/// If TRUE the console does not show the amounts
	var/hidden_amounts = FALSE
	/// Reagent typepath = units
	var/list/recipe

/datum/research_grant/New(_tier)
	tier = _tier
	var/list/settings = GLOB.research_grant_tiers[tier]
	reward = settings["reward"]
	analysis_time = settings["time"]
	xeno_level = settings["xeno"]
	hidden_amounts = settings["hidden"]
	recipe = generate_grant_recipe(settings["components"])
	name = "[pick("Xa", "Vor", "Kel", "Ny", "Zar", "Mo", "Tev", "Ira")][pick("lo", "mir", "dex", "thane", "quin", "bal")]-[rand(10, 99)]"

/// Returns a list of problems with the mixture, empty if it is right
/datum/research_grant/proc/check_mixture(datum/reagents/mixture)
	var/list/problems = list()
	for(var/datum/reagent/present AS in mixture.reagent_list)
		if(!(present.type in recipe))
			problems += "unexpected substance: [present.name]"
	for(var/reagent_type in recipe)
		var/datum/reagent/wanted = GLOB.chemical_reagents_list[reagent_type]
		var/have = mixture.get_reagent_amount(reagent_type)
		var/needed = recipe[reagent_type]
		if(have < needed - GRANT_TOLERANCE)
			problems += "[wanted.name] is too low"
		else if(have > needed + GRANT_TOLERANCE)
			problems += "[wanted.name] is too high"
	return problems

/obj/machinery/computer/research_grants
	name = "research grants console"
	desc = "Lists research grants and analyses mixtures for them. Insert a beaker with the mixture, and for the higher grants an alien research material."
	req_access = list(ACCESS_MARINE_RESEARCH)
	/// The beaker with the mixture
	var/obj/item/reagent_containers/glass/beaker/beaker
	/// The alien research material that is used up together with the mixture
	var/obj/item/research_resource/xeno/material
	var/analyzing = FALSE
	/// Which grant (tier) is selected
	var/selected_tier = 1
	/// Message from the last analysis
	var/report = ""

/obj/machinery/computer/research_grants/Initialize(mapload)
	. = ..()
	refresh_research_grants()

/obj/machinery/computer/research_grants/Destroy()
	beaker = null
	material = null
	return ..()

/obj/machinery/computer/research_grants/attackby(obj/item/I, mob/user, params)
	. = ..()
	if(.)
		return
	if(analyzing)
		balloon_alert(user, "Analysis in progress")
		return
	if(istype(I, /obj/item/reagent_containers/glass/beaker))
		if(beaker)
			balloon_alert(user, "Beaker already loaded")
			return
		if(!user.transferItemToLoc(I, src))
			return
		beaker = I
		balloon_alert(user, "Beaker loaded")
		updateUsrDialog()
		return
	if(istype(I, /obj/item/research_resource/xeno))
		if(material)
			balloon_alert(user, "Material already loaded")
			return
		if(!user.transferItemToLoc(I, src))
			return
		material = I
		balloon_alert(user, "Material loaded")
		updateUsrDialog()

/obj/machinery/computer/research_grants/interact(mob/user)
	. = ..()
	if(.)
		return
	refresh_research_grants()
	var/list/dat = list()
	dat += "<b>Fulton capture:</b> [GLOB.fulton_to_researcher ? "ON, alien corpses go to the research room, requisitions get no points" : "off, corpses are sold to requisitions"] <a href='byond://?src=[text_ref(src)];toggle_fulton=1'>Switch</a><br><hr>"
	dat += "<b>Beaker:</b> [beaker ? "[beaker.name] ([beaker.reagents.total_volume] units) <a href='byond://?src=[text_ref(src)];eject_beaker=1'>Eject</a>" : "none"]<br>"
	dat += "<b>Alien material:</b> [material ? "[material.name] <a href='byond://?src=[text_ref(src)];eject_material=1'>Eject</a>" : "none"]<br><hr>"
	for(var/tier in 1 to GRANT_TIER_COUNT)
		var/datum/research_grant/grant = GLOB.research_grants[tier]
		if(!grant)
			var/seconds_left = max(0, round((GLOB.research_grants_refresh_at[tier] - world.time) / 10))
			dat += "<p><b>Grant [tier]:</b> a new grant will appear in about [seconds_left] seconds.</p>"
			continue
		dat += "<p><b>[tier == selected_tier ? "&gt;&gt; " : ""]Grant [tier]: [grant.name]</b> - reward [grant.reward] points, analysis [round(grant.analysis_time / 10)] s"
		dat += "<br>[grant.xeno_level ? "Needs an alien research material of tier [grant.xeno_level] or better.<br>" : ""]"
		for(var/reagent_type in grant.recipe)
			var/datum/reagent/wanted = GLOB.chemical_reagents_list[reagent_type]
			dat += "- [wanted.name][grant.hidden_amounts ? "" : ": [grant.recipe[reagent_type]] units"]<br>"
		dat += "[grant.hidden_amounts ? "(proportions unknown, find them by trying)<br>" : ""]"
		dat += "<a href='byond://?src=[text_ref(src)];select=[tier]'>Select</a></p>"
	if(report)
		dat += "<hr><b>Last report:</b><br>[report]<hr>"
	dat += "<a href='byond://?src=[text_ref(src)];analyze=1'>[analyzing ? "Analysing..." : "Analyse the selected grant"]</a>"
	var/datum/browser/popup = new(user, "research_grants", "<div align='center'>Research grants</div>", 500, 600)
	popup.set_content(dat.Join())
	popup.open()

/obj/machinery/computer/research_grants/Topic(href, href_list)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user))
		return

	if(href_list["toggle_fulton"])
		GLOB.fulton_to_researcher = !GLOB.fulton_to_researcher
		log_game("[key_name(user)] switched fulton capture for research [GLOB.fulton_to_researcher ? "on" : "off"].")
		message_admins("[ADMIN_TPMONTY(user)] switched fulton capture for research [GLOB.fulton_to_researcher ? "on" : "off"].")
	if(href_list["select"])
		selected_tier = clamp(text2num(href_list["select"]), 1, GRANT_TIER_COUNT)
	if(href_list["eject_beaker"] && beaker && !analyzing)
		beaker.forceMove(drop_location())
		user.put_in_hands(beaker)
		beaker = null
	if(href_list["eject_material"] && material && !analyzing)
		material.forceMove(drop_location())
		user.put_in_hands(material)
		material = null
	if(href_list["analyze"])
		start_analysis(user)
	updateUsrDialog()

/obj/machinery/computer/research_grants/proc/start_analysis(mob/living/user)
	if(analyzing)
		return
	var/datum/research_grant/grant = GLOB.research_grants[selected_tier]
	if(!grant)
		balloon_alert(user, "No such grant right now")
		return
	if(!beaker || !beaker.reagents.total_volume)
		balloon_alert(user, "Insert a beaker with the mixture")
		return
	if(grant.xeno_level && grant_material_level(material) < grant.xeno_level)
		balloon_alert(user, "Alien material of tier [grant.xeno_level]+ needed")
		return
	analyzing = TRUE
	report = "Analysing [grant.name]..."
	addtimer(CALLBACK(src, PROC_REF(finish_analysis), grant, user), grant.analysis_time)

/// Alien material level of the item, 0 if there is none
/obj/machinery/computer/research_grants/proc/grant_material_level(obj/item/research_resource/xeno/checked)
	if(!checked)
		return 0
	return GLOB.research_grant_xeno_levels[checked.type] || 0

/obj/machinery/computer/research_grants/proc/finish_analysis(datum/research_grant/grant, mob/living/user)
	analyzing = FALSE
	if(GLOB.research_grants[grant.tier] != grant)
		report = "The grant is no longer available."
		updateUsrDialog()
		return
	if(!beaker || (grant.xeno_level && grant_material_level(material) < grant.xeno_level))
		report = "The analysis was interrupted, the samples were removed."
		updateUsrDialog()
		return
	var/list/problems = grant.check_mixture(beaker.reagents)
	if(length(problems))
		report = "The mixture does not match [grant.name]:<br>[problems.Join("<br>")]"
		playsound(loc, 'sound/machines/buzz-two.ogg', 25, FALSE)
		updateUsrDialog()
		return

	beaker.reagents.clear_reagents()
	if(grant.xeno_level)
		QDEL_NULL(material)
	var/faction = user?.faction || FACTION_TERRAGOV
	SSpoints.supply_points[faction] += grant.reward
	GLOB.round_statistics.points_from_research += grant.reward
	SSpoints.export_history += new /datum/export_report(grant.reward, "Research grant: [grant.name]", faction)
	report = "Grant [grant.name] completed, [grant.reward] points were sent to requisitions."
	visible_message(span_notice("[src] buzzes: Grant [grant.name] completed, [grant.reward] points."))
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	GLOB.research_grants[grant.tier] = null
	GLOB.research_grants_refresh_at[grant.tier] = world.time + GRANT_REFRESH_TIME
	qdel(grant)
	updateUsrDialog()

#undef GRANT_TIER_COUNT
#undef GRANT_UNIT
#undef GRANT_TOLERANCE
#undef GRANT_MAX_VOLUME
#undef GRANT_REFRESH_TIME
