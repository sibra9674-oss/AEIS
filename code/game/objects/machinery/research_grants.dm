/**
 * Research grants.
 *
 * The researcher gets procedurally generated grants: "make a mixture of these reagents". Each grant has a random name and a random recipe
 * made of existing reagents. Mix it in a beaker, put the beaker into the grants console,
 * wait for the analysis and the requisitions get supply points.
 *
 * Tiers (by number of components; the upper tiers include xeno reagents, see xeno.dm, made from xenomorph parts):
 * - tier 1: 3 reagents, exact amounts shown
 * - tier 2: 4 reagents, only the proportions are hidden, the console tells what is off after a failed analysis
 * - tier 3: 5 reagents, one of them a xeno reagent
 * - tier 4: 6 reagents, two of them xeno reagents
 * NOTE: rewards, times, refresh time and volumes are placeholders, tune them (the tier table below and the GRANT_ defines).
 */

#define GRANT_TIER_COUNT 4
/// Recipe amounts come in multiples of this and a mixture may be off by this much per reagent
#define GRANT_UNIT 5
#define GRANT_TOLERANCE 1
/// Biggest total volume a recipe may have (what a regular beaker holds)
#define GRANT_MAX_VOLUME 120
/// How long a completed grant slot stays empty before a new grant appears
#define GRANT_REFRESH_TIME (10 MINUTES)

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

/// Xeno reagents a grant may ask for. They are inert, so they never react with the pool
GLOBAL_LIST_INIT(research_grant_xeno_pool, list(
	/datum/reagent/xeno_blood,
	/datum/reagent/hive_jelly,
	/datum/reagent/acid_concentrate,
	/datum/reagent/neural_extract,
))

/// Tier settings: number of reagents (xeno ones included), reward, analysis time, how many of the reagents are xeno ones, proportions hidden
GLOBAL_LIST_INIT(research_grant_tiers, list(
	list("components" = 3, "reward" = 15, "time" = 60 SECONDS, "xeno" = 0, "hidden" = FALSE),
	list("components" = 4, "reward" = 50, "time" = 90 SECONDS, "xeno" = 0, "hidden" = TRUE),
	list("components" = 5, "reward" = 150, "time" = 120 SECONDS, "xeno" = 1, "hidden" = TRUE),
	list("components" = 6, "reward" = 400, "time" = 180 SECONDS, "xeno" = 2, "hidden" = TRUE),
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

/// Makes a recipe (reagent typepath = units) with the given number of components, xeno_components of them xeno reagents, that does not react on its own, null if it could not
/proc/generate_grant_recipe(components, xeno_components = 0)
	for(var/attempt in 1 to 50)
		var/list/candidates = GLOB.research_grant_pool.Copy()
		var/list/picked = list()
		for(var/i in 1 to components - xeno_components)
			picked += pick_n_take(candidates)
		if(grant_set_reacts(picked))
			continue
		var/list/xeno_candidates = GLOB.research_grant_xeno_pool.Copy()
		for(var/i in 1 to xeno_components)
			picked += pick_n_take(xeno_candidates)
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
	/// If TRUE the console does not show the amounts
	var/hidden_amounts = FALSE
	/// Reagent typepath = units
	var/list/recipe

/datum/research_grant/New(_tier)
	tier = _tier
	var/list/settings = GLOB.research_grant_tiers[tier]
	reward = settings["reward"]
	analysis_time = settings["time"]
	hidden_amounts = settings["hidden"]
	recipe = generate_grant_recipe(settings["components"], settings["xeno"])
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
	desc = "Lists research grants and analyses mixtures for them. Insert a beaker with the mixture, and for the higher grants xeno reagents made from xenomorph parts."
	req_access = list(ACCESS_MARINE_RESEARCH)
	/// The beaker with the mixture
	var/obj/item/reagent_containers/glass/beaker/beaker
	var/analyzing = FALSE
	/// Which grant (tier) is selected
	var/selected_tier = 1
	/// Result of the last analysis: "ok", "fail" or "" (none yet), and its lines
	var/report_state = ""
	var/list/report = list()
	/// For the progress bar of the interface
	var/analysis_started = 0
	var/analysis_duration = 0

/obj/machinery/computer/research_grants/Initialize(mapload)
	. = ..()
	refresh_research_grants()

/obj/machinery/computer/research_grants/Destroy()
	beaker = null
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
		return

/obj/machinery/computer/research_grants/interact(mob/user)
	. = ..()
	if(.)
		return
	ui_interact(user)

/obj/machinery/computer/research_grants/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ResearchGrants", name)
		ui.open()

/obj/machinery/computer/research_grants/ui_data(mob/user)
	. = list()
	refresh_research_grants()
	.["fulton"] = GLOB.fulton_to_researcher
	.["analyzing"] = analyzing
	.["progress"] = analyzing && analysis_duration ? clamp((world.time - analysis_started) / analysis_duration, 0, 1) : 0
	.["selected"] = selected_tier
	.["reportState"] = report_state
	.["report"] = report
	var/list/beaker_data = null
	if(beaker)
		var/list/contents_data = list()
		for(var/datum/reagent/R AS in beaker.reagents.reagent_list)
			contents_data += list(list("name" = R.name, "volume" = R.volume, "color" = R.color))
		beaker_data = list("name" = beaker.name, "volume" = beaker.reagents.total_volume, "max" = beaker.reagents.maximum_volume, "contents" = contents_data)
	.["beaker"] = beaker_data
	var/list/grants_data = list()
	for(var/tier in 1 to GRANT_TIER_COUNT)
		var/datum/research_grant/grant = GLOB.research_grants[tier]
		if(!grant)
			grants_data += list(list("tier" = tier, "available" = FALSE, "refreshIn" = max(0, round((GLOB.research_grants_refresh_at[tier] - world.time) / 10))))
			continue
		var/list/components = list()
		for(var/reagent_type in grant.recipe)
			var/datum/reagent/wanted = GLOB.chemical_reagents_list[reagent_type]
			components += list(list(
				"name" = wanted.name,
				"color" = wanted.color,
				"units" = grant.hidden_amounts ? null : grant.recipe[reagent_type],
				"have" = beaker ? beaker.reagents.get_reagent_amount(reagent_type) : 0,
				"xeno" = (reagent_type in GLOB.research_grant_xeno_pool),
			))
		var/list/unexpected = list()
		if(beaker)
			for(var/datum/reagent/present AS in beaker.reagents.reagent_list)
				if(!(present.type in grant.recipe))
					unexpected += present.name
		grants_data += list(list(
			"tier" = tier,
			"available" = TRUE,
			"name" = grant.name,
			"reward" = grant.reward,
			"time" = round(grant.analysis_time / 10),
			"hidden" = grant.hidden_amounts,
			"components" = components,
			"unexpected" = unexpected,
		))
	.["grants"] = grants_data

/obj/machinery/computer/research_grants/ui_act(action, list/params)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user))
		return
	switch(action)
		if("toggle_fulton")
			GLOB.fulton_to_researcher = !GLOB.fulton_to_researcher
			log_game("[key_name(user)] switched fulton capture for research [GLOB.fulton_to_researcher ? "on" : "off"].")
			message_admins("[ADMIN_TPMONTY(user)] switched fulton capture for research [GLOB.fulton_to_researcher ? "on" : "off"].")
			return TRUE
		if("select")
			selected_tier = clamp(text2num(params["tier"]), 1, GRANT_TIER_COUNT)
			return TRUE
		if("eject_beaker")
			if(!beaker || analyzing)
				return
			beaker.forceMove(drop_location())
			user.put_in_hands(beaker)
			beaker = null
			return TRUE
		if("analyze")
			start_analysis(user)
			return TRUE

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
	analyzing = TRUE
	report_state = ""
	report = list()
	analysis_started = world.time
	analysis_duration = grant.analysis_time
	addtimer(CALLBACK(src, PROC_REF(finish_analysis), grant, user), grant.analysis_time)

/obj/machinery/computer/research_grants/proc/finish_analysis(datum/research_grant/grant, mob/living/user)
	analyzing = FALSE
	report_state = "fail"
	if(GLOB.research_grants[grant.tier] != grant)
		report = list("The grant is no longer available.")
		return
	if(!beaker)
		report = list("The analysis was interrupted, the samples were removed.")
		return
	var/list/problems = grant.check_mixture(beaker.reagents)
	if(length(problems))
		report = list("The mixture does not match [grant.name]:") + problems
		playsound(loc, 'sound/machines/buzz-two.ogg', 25, FALSE)
		return

	beaker.reagents.clear_reagents()
	var/faction = user?.faction || FACTION_TERRAGOV
	SSpoints.supply_points[faction] += grant.reward
	GLOB.round_statistics.points_from_research += grant.reward
	SSpoints.export_history += new /datum/export_report(grant.reward, "Research grant: [grant.name]", faction)
	report_state = "ok"
	report = list("Grant [grant.name] completed, [grant.reward] points were sent to requisitions.")
	visible_message(span_notice("[src] buzzes: Grant [grant.name] completed, [grant.reward] points."))
	playsound(loc, 'sound/machines/ping.ogg', 25, FALSE)
	GLOB.research_grants[grant.tier] = null
	GLOB.research_grants_refresh_at[grant.tier] = world.time + GRANT_REFRESH_TIME
	qdel(grant)

#undef GRANT_TIER_COUNT
#undef GRANT_UNIT
#undef GRANT_TOLERANCE
#undef GRANT_MAX_VOLUME
#undef GRANT_REFRESH_TIME
