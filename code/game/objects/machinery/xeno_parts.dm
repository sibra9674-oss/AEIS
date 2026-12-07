/**
 * Xenomorph body parts.
 *
 * The advanced xenomorph cutter (xeno_cutter.dm) cuts selected parts out of a corpse, the xeno extractor (xeno_extractor.dm) turns a part into a reagent.
 * Every removed part lowers what requisitions pay for the corpse, see get_xeno_value_multiplier().
 *
 * NOTE: all numbers here (price shares, reagent amounts, times) are placeholders, tune them.
 */

/// A corpse never drops below this part of its price, however many parts are removed
#define XENO_MIN_VALUE_MULT 0.2
/// What requisitions pay for a corpse probed by the field analyzer, as a part of the normal price
#define XENO_PROBED_VALUE_MULT 0.75

/datum/xeno_part
	var/id
	var/name
	/// How much of the corpse price is lost when the part is removed (0.1 = 10%)
	var/price_share = 0.1
	/// Castes that have this part (typepaths, subtypes count). Null = every xenomorph
	var/list/castes
	/// Reagent typepath the extractor gives
	var/reagent
	/// Units of the reagent. For the blood see blood_by_tier
	var/amount = 30
	/// Icon state in icons/obj/items/organs.dmi of the cut part item (placeholder sprites)
	var/item_icon_state
	/// Item name of the cut part
	var/item_name

/datum/xeno_part/proc/fits(mob/living/carbon/xenomorph/corpse)
	if(!castes)
		return TRUE
	for(var/caste_type in castes)
		if(istype(corpse, caste_type))
			return TRUE
	return FALSE

/// Blood is drained into a beaker straight from the cutter, it has no item
/datum/xeno_part/blood
	id = "blood"
	name = "blood"
	price_share = 0.1
	reagent = /datum/reagent/xeno_blood

/// XENO_TIER_x -> units of blood
GLOBAL_LIST_INIT(xeno_blood_by_tier, list(
	XENO_TIER_ZERO = 15,
	XENO_TIER_ONE = 30,
	XENO_TIER_TWO = 60,
	XENO_TIER_THREE = 90,
	XENO_TIER_FOUR = 120,
))

/datum/xeno_part/neural
	id = "neural"
	name = "neural tissue"
	price_share = 0.3
	castes = list(/mob/living/carbon/xenomorph/shrike, /mob/living/carbon/xenomorph/warlock, /mob/living/carbon/xenomorph/hivemind, /mob/living/carbon/xenomorph/queen, /mob/living/carbon/xenomorph/king)
	reagent = /datum/reagent/neural_extract
	amount = 15
	item_icon_state = "eyes"
	item_name = "xenomorph neural tissue"

/datum/xeno_part/jelly
	id = "jelly"
	name = "jelly sac"
	price_share = 0.15
	castes = list(/mob/living/carbon/xenomorph/drone, /mob/living/carbon/xenomorph/hivelord)
	reagent = /datum/reagent/hive_jelly
	amount = 30
	item_icon_state = "stomach"
	item_name = "xenomorph jelly sac"

/datum/xeno_part/acid
	id = "acid"
	name = "acid sac"
	price_share = 0.15
	castes = list(/mob/living/carbon/xenomorph/spitter, /mob/living/carbon/xenomorph/boiler)
	reagent = /datum/reagent/acid_concentrate
	amount = 30
	item_icon_state = "liver"
	item_name = "xenomorph acid sac"

/// id -> /datum/xeno_part
GLOBAL_LIST_INIT(xeno_parts, init_xeno_parts())

/proc/init_xeno_parts()
	var/list/parts = list()
	for(var/part_type in subtypesof(/datum/xeno_part))
		var/datum/xeno_part/part = new part_type
		parts[part.id] = part
	return parts

/// The parts this corpse has that are not cut out yet
/proc/get_xeno_parts_left(mob/living/carbon/xenomorph/corpse)
	var/list/left = list()
	for(var/id in GLOB.xeno_parts)
		var/datum/xeno_part/part = GLOB.xeno_parts[id]
		if(part.fits(corpse) && !HAS_TRAIT_FROM(corpse, TRAIT_XENO_PART_REMOVED, part.id))
			left += part
	return left

/// Share of the normal price that requisitions pay for this corpse
/proc/get_xeno_value_multiplier(mob/living/carbon/xenomorph/corpse)
	var/multiplier = 1
	if(HAS_TRAIT(corpse, TRAIT_RESEARCHED))
		multiplier = XENO_PROBED_VALUE_MULT
	for(var/id in GLOB.xeno_parts)
		var/datum/xeno_part/part = GLOB.xeno_parts[id]
		if(HAS_TRAIT_FROM(corpse, TRAIT_XENO_PART_REMOVED, part.id))
			multiplier -= part.price_share
	return max(multiplier, XENO_MIN_VALUE_MULT)

/// A part cut from a xenomorph, goes into the extractor
/obj/item/xeno_part
	name = "xenomorph part"
	desc = "A part cut from a xenomorph. Put it into a xeno extractor to get the reagent out of it."
	icon = 'icons/obj/items/organs.dmi'
	icon_state = "stomach"
	w_class = WEIGHT_CLASS_SMALL
	var/datum/xeno_part/part

/obj/item/xeno_part/Initialize(mapload, datum/xeno_part/_part)
	. = ..()
	part = _part
	if(!part)
		return
	name = part.item_name
	icon_state = part.item_icon_state
