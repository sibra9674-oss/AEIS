//Explosive reagents ported from CM-SS13 (chemistry_reagents/other.dm); values are the CM ones.

/datum/reagent/anfo
	name = "Ammonium nitrate fuel oil"
	description = "Ammonium nitrate fuel oil (ANFO) is a low cost bulk explosive commonly used for mining and construction operations."
	color = "#E0E0E0"
	explosive = TRUE
	power = 1
	falloff_modifier = -0.6

/datum/reagent/cyclonite
	name = "Cyclonite"
	description = "Cyclonite is a low sensitivity highly explosive compound, commonly known as RDX. It is considered as one of the most energetic military high explosives. It is also sometimes used as a rat poison by civilians."
	reagent_state = SOLID
	color = "#E3E0BA"
	explosive = TRUE
	power = 1.5
	falloff_modifier = -0.4

/datum/reagent/cyclonite/on_mob_life(mob/living/L, metabolism)
	L.adjust_tox_loss(1)
	return ..()

/datum/reagent/octogen
	name = "Octogen"
	description = "Octogen, also known as HMX or Her Majesty's Explosive, is a powerful and relatively insensitive explosive. It is one of the most potent chemical explosives available, exceeding that of cyclonite (RDX)."
	reagent_state = SOLID
	color = "#F5F5F5"
	explosive = TRUE
	power = 2
	falloff_modifier = -0.2
	chemfiresupp = TRUE
	properties = list(PROPERTY_OXIDIZING = 2)

/datum/reagent/ammonium_nitrate
	name = "Ammonium Nitrate"
	description = "A white crystalline compound that is used in agriculture as a high-nitrogen fertilizer. On its own, ammonium nitrate is not explosive, but rapidly becomes so when mixed with fuel oil."
	reagent_state = SOLID
	color = "#E5E5E5"
	explosive = TRUE
	power = 0.4
	falloff_modifier = 1.5
	chemfiresupp = TRUE
	durationmod = -0.2
	intensitymod = 0.5

/datum/reagent/hexamine
	name = "Hexamine"
	description = "A crystalline compound that sees many uses varying from food additives, making plastics, treating urinary tract infections, as a smokeless heating element in military rations and as an ingredient in explosives."
	reagent_state = SOLID
	color = "#F0F0F0"
	chemfiresupp = TRUE
	durationmod = 0.5

/datum/reagent/formaldehyde
	name = "Formaldehyde"
	description = "Formaldehyde is a toxic organic gas that is mostly used in making resins, polymers and explosives. It is known to be a natural carcinogen."
	color = COLOR_GRAY
	reagent_state = GAS

/datum/reagent/paraformaldehyde
	name = "Paraformaldehyde"
	description = "A polymerized form of formaldehyde, that is slowly formed in a cold aqueous solution."
	color = "#E0E0E0"
	reagent_state = SOLID
