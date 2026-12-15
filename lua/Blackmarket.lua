-- Blackmarket / profile read helpers
LQS = LQS or {}
LQS.Blackmarket = LQS.Blackmarket or {}

local BM = LQS.Blackmarket

local function digest(value, with_default)
	if value == nil then
		return with_default
	end

	if managers.skilltree and managers.skilltree.digest_value then
		return managers.skilltree:digest_value(value, false, with_default)
	end

	return Application:digest_value(value, false)
end

local function weapon_from_crafted(crafted)
	if type(crafted) ~= "table" or not crafted.factory_id then
		return nil
	end

	local weapon = {
		factory_id = crafted.factory_id,
		blueprint = crafted.blueprint and deep_clone(crafted.blueprint) or {}
	}

	if type(crafted.cosmetics) == "table" and crafted.cosmetics.id then
		weapon.cosmetics = {
			id = crafted.cosmetics.id,
			quality = crafted.cosmetics.quality,
			bonus = crafted.cosmetics.bonus,
			wear = crafted.cosmetics.wear
		}
	end

	return weapon
end

local function mask_from_crafted(crafted)
	if type(crafted) ~= "table" or not crafted.mask_id then
		return nil
	end

	local blueprint = crafted.blueprint or {}
	local out = {
		mask_id = crafted.mask_id,
		blueprint = {}
	}

	if blueprint.pattern then
		out.blueprint.pattern = {
			id = type(blueprint.pattern) == "table" and blueprint.pattern.id or blueprint.pattern
		}
	end

	if blueprint.material then
		out.blueprint.material = {
			id = type(blueprint.material) == "table" and blueprint.material.id or blueprint.material
		}
	end

	if blueprint.color_a then
		out.blueprint.color_a = {
			id = type(blueprint.color_a) == "table" and blueprint.color_a.id or blueprint.color_a
		}
	end

	if blueprint.color_b then
		out.blueprint.color_b = {
			id = type(blueprint.color_b) == "table" and blueprint.color_b.id or blueprint.color_b
		}
	end

	return out
end

function BM.get_preferred_character()
	local blm = managers.blackmarket
	if not blm then
		return nil
	end

	if blm.get_preferred_character then
		return blm:get_preferred_character()
	end

	if blm.equipped_character then
		return blm:equipped_character()
	end

	return nil
end

function BM.read_skills_for_switch(skillset)
	local skills = {}
	local switch_data = nil

	if managers.skilltree and managers.skilltree._global and managers.skilltree._global.skill_switches then
		switch_data = managers.skilltree._global.skill_switches[skillset]
	end

	local tree_count = tweak_data and tweak_data.skilltree and tweak_data.skilltree.trees and #tweak_data.skilltree.trees or 15

	for tree = 1, tree_count do
		local points = 0
		if managers.skilltree and managers.skilltree.get_tree_progress_new then
			points = managers.skilltree:get_tree_progress_new(tree, switch_data) or 0
		end
		skills[tree] = tonumber(points) or 0
	end

	while #skills < 15 do
		skills[#skills + 1] = 0
	end

	return skills
end

function BM.read_perk_tier(deck)
	deck = tonumber(deck) or 0
	if deck < 1 or not managers.skilltree or not managers.skilltree._global then
		return 0
	end

	local tree_data = managers.skilltree._global.specializations and managers.skilltree._global.specializations[deck]
	if not tree_data or not tree_data.tiers then
		return 0
	end

	return tonumber(digest(tree_data.tiers.current_tier, 0)) or 0
end

function BM.payload_from_profile(index)
	if not managers.multi_profile or not managers.blackmarket then
		return nil, "no_managers"
	end

	-- Keep the active slot fresh before reading profile tables.
	if managers.multi_profile.save_current then
		managers.multi_profile:save_current()
	end

	local profile = managers.multi_profile:profile(index)
	if type(profile) ~= "table" then
		return nil, "missing_profile"
	end

	local blm = managers.blackmarket
	local payload = {}

	payload.character = BM.get_preferred_character()

	local skillset = tonumber(profile.skillset) or 1
	payload.skills = BM.read_skills_for_switch(skillset)

	local deck = tonumber(profile.perk_deck) or 1
	payload.specialization = {
		deck = deck,
		tier = BM.read_perk_tier(deck),
		skillset = skillset
	}

	payload.primary = weapon_from_crafted(blm:get_crafted_category_slot("primaries", profile.primary))
	payload.secondary = weapon_from_crafted(blm:get_crafted_category_slot("secondaries", profile.secondary))
	payload.mask = mask_from_crafted(blm:get_crafted_category_slot("masks", profile.mask))

	payload.melee = profile.melee
	payload.grenade = profile.throwable
	payload.deployable = profile.deployable
	payload.secondary_deployable = profile.deployable_secondary
	payload.armor = profile.armor
	payload.armor_skin = profile.armor_skin
	payload.player_style = profile.player_style
	payload.glove_id = profile.glove_id

	if profile.player_style and type(profile.suit_variations) == "table" then
		payload.suit_variation = profile.suit_variations[profile.player_style] or "default"
	elseif blm.get_suit_variation then
		payload.suit_variation = blm:get_suit_variation(profile.player_style)
	end

	return payload
end
