//Chemical explosions and fires for custom ordnance.
//Ported from CM-SS13 code/modules/reagents/Chemistry-Holder.dm (handle_volatiles / explode / combust) and adapted to the TGMC APIs:
//- cell_explosion / create_shrapnel / flame_radius instead of the CM versions (TGMC has no cause_data and no flame shapes)
//- reagent ids replaced with typepaths
//- not ported yet: incendiary/hornet/neuro shrapnel (no such ammo in TGMC) and star/irregular flame shapes
//Reagents take part when they set the vars below (in CM those are set by chemical properties).

#define CHEM_FIRE_PENETRATION_THRESHOLD 10
#define CHEM_FIRE_PHOSPHORUS_PER_RADIUS 10
#define EXPLOSION_MIN_FALLOFF 25
#define EXPLOSION_BASE_SHARDS 4

/datum/reagent
	/// Does this reagent contribute to chemical explosions
	var/explosive = FALSE
	/// Explosive power per unit of volume
	var/power = 0
	/// Change of the explosion falloff per unit of volume
	var/falloff_modifier = 0
	/// Does this reagent contribute to chemical fires
	var/chemfiresupp = FALSE
	/// Fire intensity / duration / radius per unit of volume
	var/intensitymod = 0
	var/durationmod = 0
	var/radiusmod = 0
	/// Fire from this reagent ignores armour when enough of it is present
	var/fire_penetrating = FALSE

/datum/reagents
	/// Set by the casing when the contents are mixed, makes handle_volatiles go off
	var/trigger_volatiles = FALSE
	/// TRUE once an explosion or fire has used the contents up
	var/exploded = FALSE
	var/datum/weakref/source_mob
	var/max_ex_power = 175
	var/base_ex_falloff = 75
	var/max_ex_shards = 32
	var/max_fire_rad = 5
	var/max_fire_int = 20
	var/max_fire_dur = 24
	var/min_fire_rad = 1
	var/min_fire_int = 3
	var/min_fire_dur = 3

/obj/item/explosive
	/// Shape of the blast falloff
	var/falloff_mode = EXPLOSION_FALLOFF_SHAPE_LINEAR
	/// Spread angle for shrapnels
	var/shrapnel_spread = 360
	/// Whether both explosions and shrapnels use directions
	var/use_dir = FALSE

/turf
	/// Prevents explosions stacking on the same turf (grenade stacking)
	var/chemexploded = FALSE

/turf/proc/reset_chemexploded()
	chemexploded = FALSE

/datum/reagents/proc/handle_volatiles()
	var/atom/holder_atom = get_holder()
	if(isliving(holder_atom))
		return
	var/turf/sourceturf = get_turf(holder_atom)
	//For explosion
	var/ex_power = 0
	var/ex_falloff = base_ex_falloff
	var/ex_falloff_shape = EXPLOSION_FALLOFF_SHAPE_LINEAR
	var/dir = null
	var/shrapnel_spread = 360
	//For chemical fire
	var/radius = 0
	var/intensity = 0
	var/duration = 0
	var/smokerad = 0
	var/fire_pen = FALSE

	var/list/supplements = list()
	for(var/datum/reagent/R in reagent_list)
		if(R.explosive)
			ex_power += R.volume * R.power
			ex_falloff += R.volume * R.falloff_modifier
		if(R.chemfiresupp)
			supplements += R
			intensity += R.intensitymod * R.volume
			duration += R.durationmod * R.volume
			radius += R.radiusmod * R.volume
			if(R.fire_penetrating && R.volume >= CHEM_FIRE_PENETRATION_THRESHOLD)
				fire_pen = TRUE
		if(istype(R, /datum/reagent/phosphorus))
			smokerad = min(R.volume / CHEM_FIRE_PHOSPHORUS_PER_RADIUS, max_fire_rad - 1)
	if(istype(holder_atom, /obj/item/explosive))
		var/obj/item/explosive/E = holder_atom
		ex_falloff_shape = E.falloff_mode
		shrapnel_spread = E.shrapnel_spread
		if(E.use_dir)
			dir = E.dir

	//only integers please
	radius = floor(radius)
	intensity = floor(intensity)
	duration = floor(duration)
	if(ex_power > 0)
		explode(sourceturf, ex_power, ex_falloff, ex_falloff_shape, dir, shrapnel_spread)
	if(intensity > 0)
		combust(sourceturf, radius, intensity, duration, smokerad, fire_pen)
	if(exploded && sourceturf)
		sourceturf.chemexploded = TRUE // to prevent grenade stacking
		addtimer(CALLBACK(sourceturf, TYPE_PROC_REF(/turf, reset_chemexploded)), 2 SECONDS)
		clear_reagents()
	trigger_volatiles = FALSE
	return exploded

/datum/reagents/proc/explode(turf/sourceturf, ex_power, ex_falloff, ex_falloff_shape, dir, shrapnel_angle)
	if(!sourceturf)
		return
	if(sourceturf.chemexploded)
		return // Has recently exploded, so no explosion this time. Prevents instagib satchel charges.

	var/atom/holder_atom = get_holder()
	var/shards = EXPLOSION_BASE_SHARDS // Because explosions are messy
	var/shard_type = /datum/ammo/bullet/shrapnel
	var/atom/source_atom = source_mob?.resolve()

	if(ishuman(holder_atom))
		message_admins("WARNING: Ingestion based explosion attempted in containing mob [ADMIN_TPMONTY(holder_atom)] made by [source_atom ? ADMIN_TPMONTY(source_atom) : "unknown"].")
		exploded = TRUE
		return

	if(holder_atom) //It exists outside of null space.
		for(var/datum/reagent/reagent in reagent_list) // if you want to do extra stuff when other chems are present, do it here
			if(istype(reagent, /datum/reagent/iron))
				shards += floor(reagent.volume)

		// some upper limits
		if(shards > max_ex_shards)
			shards = max_ex_shards
		if(ex_power > max_ex_power)
			ex_power = max_ex_power
		if(ex_falloff < EXPLOSION_MIN_FALLOFF)
			ex_falloff = EXPLOSION_MIN_FALLOFF

		log_game("Chemical explosion (power [ex_power], falloff [ex_falloff]) at [AREACOORD(sourceturf)], made by [source_atom ? key_name(source_atom) : "unknown"].")
		create_shrapnel(sourceturf, shards, dir, shrapnel_angle, shard_type)
		if((istype(holder_atom, /obj/item/explosive/plastique) || istype(holder_atom, /obj/item/explosive/grenade)) && (ismob(holder_atom.loc) || isstructure(holder_atom.loc)))
			addtimer(CALLBACK(holder_atom.loc, TYPE_PROC_REF(/atom, ex_act), ex_power), 0.2 SECONDS)
			ex_power = ex_power / 2
		addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(cell_explosion), sourceturf, ex_power, ex_falloff, ex_falloff_shape, null, dir), 0.2 SECONDS)

		exploded = TRUE // clears reagents after all reactions processed

	return exploded

/datum/reagents/proc/combust(turf/sourceturf, radius, intensity, duration, smokerad, fire_pen)
	if(!sourceturf)
		return
	if(sourceturf.chemexploded)
		return // Has recently exploded, so no explosion this time. Prevents instagib satchel charges.

	// some upper and lower limits
	radius = clamp(radius, min_fire_rad, max_fire_rad)
	intensity = clamp(intensity, min_fire_int, max_fire_int)
	duration = clamp(duration, min_fire_dur, max_fire_dur)

	// smoke
	if(smokerad)
		var/datum/effect_system/smoke_spread/phosphorus/smoke = new
		smoke.set_up(max(smokerad, 1), sourceturf, 6)
		smoke.start()

	exploded = TRUE // clears reagents after all reactions processed

	var/atom/source_atom = source_mob?.resolve()
	log_game("Chemical fire (intensity [intensity], duration [duration], radius [radius]) at [AREACOORD(sourceturf)], made by [source_atom ? key_name(source_atom) : "unknown"].")
	flame_radius(radius, sourceturf, intensity, duration)
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(playsound), sourceturf, 'sound/weapons/guns/fire/flamethrower1.ogg', 25, 1), 0.5 SECONDS)

/// Ported from CM: swaps the listed reagents for a result, only if all of them are present in full
/datum/reagents/proc/replace_with(list/replacing, result, amount)
	for(var/reagent_type in replacing)
		if(get_reagent_amount(reagent_type) < replacing[reagent_type])
			return FALSE
	for(var/reagent_type in replacing)
		remove_reagent(reagent_type, replacing[reagent_type])
	add_reagent(result, amount)
	return TRUE
