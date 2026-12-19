-- Blackmarket / profile read+apply helpers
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

local function blueprint_equal(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end

	if #a ~= #b then
		return false
	end

	local counts = {}
	for _, part_id in ipairs(a) do
		counts[part_id] = (counts[part_id] or 0) + 1
	end

	for _, part_id in ipairs(b) do
		if not counts[part_id] or counts[part_id] < 1 then
			return false
		end
		counts[part_id] = counts[part_id] - 1
	end

	return true
end

local function summary_new()
	return {
		applied = {},
		skipped = {},
		notes = {},
		missing_attachments = {},
		bought_attachments = {},
		installed_attachments = {}
	}
end

local function mark_applied(summary, key)
	summary.applied[#summary.applied + 1] = key
end

local function mark_skipped(summary, key, reason, detail)
	summary.skipped[#summary.skipped + 1] = {
		key = key,
		reason = reason,
		detail = detail
	}
end

local function is_unlocked_table(group, id)
	local data = Global.blackmarket_manager and Global.blackmarket_manager[group] and Global.blackmarket_manager[group][id]
	return data and data.unlocked
end

local skill_upgrade_map = nil

local function payload_skill_level(payload, skill_id)
	if type(payload) ~= "table" or type(payload.skill_unlocks) ~= "table" or not skill_id then
		return 0
	end

	for _, entry in ipairs(payload.skill_unlocks) do
		if entry and entry.id == skill_id then
			return tonumber(entry.level) or 0
		end
	end

	return 0
end

local function build_skill_upgrade_map()
	local map = {}
	local skills = tweak_data and tweak_data.skilltree and tweak_data.skilltree.skills
	if type(skills) ~= "table" then
		return map
	end

	for skill_id, skill in pairs(skills) do
		if type(skill) == "table" then
			for step = 1, 2 do
				local data = skill[step]
				if data and type(data.upgrades) == "table" then
					for _, upgrade_id in ipairs(data.upgrades) do
						if not map[upgrade_id] then
							map[upgrade_id] = {
								skill_id = skill_id,
								step = step
							}
						end
					end
				end
			end
		end
	end

	return map
end

function BM.find_unlock_skill(upgrade_id)
	if not upgrade_id then
		return nil, nil
	end

	if not skill_upgrade_map then
		skill_upgrade_map = build_skill_upgrade_map()
	end

	local info = skill_upgrade_map[upgrade_id]
	if not info then
		return nil, nil
	end

	return info.skill_id, info.step
end

function BM.payload_unlocks_skill_item(payload, upgrade_id)
	local skill_id, step = BM.find_unlock_skill(upgrade_id)
	if not skill_id then
		return false
	end

	return payload_skill_level(payload, skill_id) >= (tonumber(step) or 1)
end

local function diagnose_skill_lock(upgrade_id, payload, alt_id)
	-- Skill-unlock items stay gated by the imported loadout, even when requirements are relaxed.
	if BM.payload_unlocks_skill_item(payload, upgrade_id) then
		return true, nil, nil
	end
	if alt_id and alt_id ~= upgrade_id and BM.payload_unlocks_skill_item(payload, alt_id) then
		return true, nil, nil
	end

	return false, "skill_locked", nil
end

function BM.grant_bm_unlock(group, id)
	local data = Global.blackmarket_manager and Global.blackmarket_manager[group] and Global.blackmarket_manager[group][id]
	if not data then
		return false
	end

	data.unlocked = true
	if group == "melee_weapons" then
		data.owned = true
	end
	if group == "grenades" then
		data.amount = math.max(tonumber(data.amount) or 0, 3)
	end

	return true
end

local function diagnose_bm_item_lock(group, id, tweak_category, payload)
	local data = Global.blackmarket_manager and Global.blackmarket_manager[group] and Global.blackmarket_manager[group][id]
	local td = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket[tweak_category or group] and tweak_data.blackmarket[tweak_category or group][id]
	local dlc = td and (td.dlc or td.global_value)
	if dlc and dlc ~= "normal" and dlc ~= "infamous" and not BM.is_dlc_content_unlocked(dlc) then
		return false, "dlc_locked", {
			dlc = dlc,
			dlc_name = BM.dlc_display_name(dlc)
		}
	end

	if data and data.skill_based then
		local ok, reason, detail = diagnose_skill_lock(id, payload)
		if not ok then
			return ok, reason, detail
		end
	elseif is_unlocked_table(group, id) then
		return true, nil, nil
	end

	local required_level = data and tonumber(data.level) or 0
	local player_level = managers.experience and managers.experience:current_level() or 0
	if required_level > 0 and player_level < required_level then
		if LQS.relax_requirements() then
			return true, "level_relaxed", {
				required_level = required_level,
				player_level = player_level
			}
		end

		return false, "level_locked", {
			required_level = required_level,
			player_level = player_level
		}
	end

	if is_unlocked_table(group, id) or (data and data.skill_based and BM.payload_unlocks_skill_item(payload, id)) then
		return true, nil, nil
	end

	if LQS.relax_requirements() then
		return true, "level_relaxed", nil
	end

	return false, "locked", nil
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

function BM.read_skill_unlocks(skillset)
	local unlocks = {}
	local switch_data = managers.skilltree and managers.skilltree._global and managers.skilltree._global.skill_switches and managers.skilltree._global.skill_switches[skillset]

	if not switch_data or type(switch_data.skills) ~= "table" then
		return unlocks
	end

	for skill_id, data in pairs(switch_data.skills) do
		local level = tonumber(data and data.unlocked) or 0
		if level > 0 then
			unlocks[#unlocks + 1] = {
				id = skill_id,
				level = level
			}
		end
	end

	table.sort(unlocks, function(a, b)
		return tostring(a.id) < tostring(b.id)
	end)

	return unlocks
end

local function skilltree_set_digest(container, key, value)
	if not container then
		return
	end

	if managers.skilltree and managers.skilltree.digest_value then
		container[key] = managers.skilltree:digest_value(value, true)
	else
		container[key] = Application:digest_value(value, true)
	end
end

function BM.skill_points_for_switch(skillset_index)
	local skt = managers.skilltree
	if not skt then
		return 0
	end

	local switch_data = skt._global and skt._global.skill_switches and skt._global.skill_switches[skillset_index]
	local unspent = 0
	local spent = 0

	if skt.points then
		unspent = tonumber(skt:points(switch_data)) or 0
	end
	if skt.total_points_spent then
		spent = tonumber(skt:total_points_spent(switch_data)) or 0
	end

	return math.floor(unspent + spent)
end

function BM.skill_points_needed(payload)
	local skt = managers.skilltree
	if not skt or type(payload) ~= "table" or type(payload.skill_unlocks) ~= "table" then
		return 0
	end

	local wanted = {}
	for _, entry in ipairs(payload.skill_unlocks) do
		if entry and entry.id and (tonumber(entry.level) or 0) > 0 then
			wanted[entry.id] = math.min(tonumber(entry.level) or 0, 2)
		end
	end

	local need = 0
	for _, tree in ipairs(tweak_data.skilltree.trees) do
		if tree.tiers then
			for tier_idx, tier in ipairs(tree.tiers) do
				for _, skill_id in ipairs(tier) do
					local target = wanted[skill_id] or 0
					for step = 1, target do
						need = need + (tonumber(skt:skill_cost(tier_idx, step)) or 0)
					end
				end
			end
		end
	end

	return need
end

function BM.perk_points_needed(deck, wanted_tier)
	deck = tonumber(deck) or 0
	wanted_tier = tonumber(wanted_tier) or 0
	local local_tier = BM.read_perk_tier(deck)
	if deck < 1 or wanted_tier <= local_tier then
		return 0
	end

	local spec = tweak_data and tweak_data.skilltree and tweak_data.skilltree.specializations and tweak_data.skilltree.specializations[deck]
	if not spec then
		return 0
	end

	local tree_data = managers.skilltree and managers.skilltree._global and managers.skilltree._global.specializations and managers.skilltree._global.specializations[deck]
	local current_points = 0
	if tree_data and tree_data.tiers and tree_data.tiers.next_tier_data then
		current_points = tonumber(digest(tree_data.tiers.next_tier_data.current_points, 0)) or 0
	end

	local need = 0
	for tier = local_tier + 1, wanted_tier do
		local cost = spec[tier] and tonumber(spec[tier].cost) or 0
		if tier == local_tier + 1 then
			need = need + math.max(0, cost - current_points)
		else
			need = need + cost
		end
	end

	return need
end

local function grant_skill_points(missing)
	missing = math.max(0, math.floor(tonumber(missing) or 0))
	local skt = managers.skilltree
	if missing <= 0 or not skt or not skt._set_points then
		return
	end

	skt:_set_points((tonumber(skt:points()) or 0) + missing)
end

local function grant_specialization_points(missing)
	missing = math.max(0, math.floor(tonumber(missing) or 0))
	local skt = managers.skilltree
	if missing <= 0 or not skt or not skt._global or not skt._global.specializations then
		return
	end

	local have = tonumber(skt:specialization_points()) or 0
	skilltree_set_digest(skt._global.specializations, "points", have + missing)
end

function BM.apply_skills_payload(payload, summary, skillset_index, options)
	summary = summary or summary_new()
	options = options or {}
	if type(skillset_index) == "table" then
		options = skillset_index
		skillset_index = options.skillset_index
	end
	local skt = managers.skilltree

	if not skt then
		mark_skipped(summary, "skills", "no_skilltree")
		return summary
	end

	skillset_index = tonumber(skillset_index)
	if skillset_index and skillset_index > 0 then
		local switch_data = skt._global.skill_switches and skt._global.skill_switches[skillset_index]
		if not switch_data or not switch_data.unlocked then
			mark_skipped(summary, "skillset", "locked")
		elseif skt:get_selected_skill_switch() == skillset_index then
			mark_applied(summary, "skillset")
		else
			local switched = skt:switch_skills(skillset_index)
			if switched then
				mark_applied(summary, "skillset")
			else
				mark_skipped(summary, "skillset", "switch_failed")
			end
		end
	end

	local unlocks = payload and payload.skill_unlocks
	if type(unlocks) ~= "table" or #unlocks == 0 then
		mark_skipped(summary, "skills", "no_unlock_data")
		summary.notes[#summary.notes + 1] = "skills_need_lqs1_v3"
	else
		for tree_id in ipairs(tweak_data.skilltree.trees) do
			skt:on_respec_tree(tree_id)
		end

		local wanted = {}
		for _, entry in ipairs(unlocks) do
			if entry and entry.id and (tonumber(entry.level) or 0) > 0 then
				wanted[entry.id] = math.min(tonumber(entry.level) or 0, 2)
			end
		end

		local applied_steps = 0
		local skipped_steps = 0
		local force_skills = options.skill_mode == "force"

		if force_skills then
			local have = math.floor(tonumber(skt:points()) or 0)
			local need = BM.skill_points_needed(payload)
			if need > have then
				grant_skill_points(need - have)
				summary.notes[#summary.notes + 1] = "skills_forced"
			end
		end

		for tree_id, tree in ipairs(tweak_data.skilltree.trees) do
			if tree.tiers then
				for tier_idx, tier in ipairs(tree.tiers) do
					for _, skill_id in ipairs(tier) do
						local target = wanted[skill_id] or 0
						while target > 0 and skt:skill_step(skill_id) < target do
							if not skt:skill_unlocked(tree_id, skill_id) then
								skipped_steps = skipped_steps + 1
								break
							end

							if not force_skills and not skt:has_enough_skill_points(skill_id) then
								skipped_steps = skipped_steps + 1
								break
							end

							if force_skills and not skt:has_enough_skill_points(skill_id) then
								local step = skt:next_skill_step(skill_id)
								local cost = skt:skill_cost(tier_idx, step) or 0
								grant_skill_points(cost)
							end

							if not skt:unlock(skill_id) then
								skipped_steps = skipped_steps + 1
								break
							end

							local step = skt:skill_step(skill_id)
							local cost = skt:skill_cost(tier_idx, step) or 0
							skt:spend_points(cost)
							skt:_set_points_spent(tree_id, skt:points_spent(tree_id) + cost)
							applied_steps = applied_steps + 1
						end
					end
				end
			end
		end

		if applied_steps > 0 then
			mark_applied(summary, "skills")
		end

		if skipped_steps > 0 then
			mark_skipped(summary, "skills_partial", "missing_points_or_tier")
		end

		if applied_steps == 0 and skipped_steps == 0 then
			mark_skipped(summary, "skills", "nothing_applied")
		end
	end

	local deck = payload and payload.specialization and tonumber(payload.specialization.deck)
	if deck and deck > 0 then
		local dlc = tweak_data:get_raw_value("skilltree", "specializations", deck, "dlc")
		if dlc and not BM.is_dlc_content_unlocked(dlc) then
			mark_skipped(summary, "perk_deck", "dlc_locked", {
				dlc = dlc,
				dlc_name = BM.dlc_display_name(dlc)
			})
		else
			skt:set_current_specialization(deck)
			local current = digest(skt._global.specializations.current_specialization, 0)
			if tonumber(current) == deck then
				mark_applied(summary, "perk_deck")
				local local_tier = BM.read_perk_tier(deck)
				local wanted_tier = payload.specialization and tonumber(payload.specialization.tier) or 0
				if options.perk_mode == "fill" and wanted_tier > local_tier then
					local need = BM.perk_points_needed(deck, wanted_tier)
					local have = math.floor(tonumber(skt:specialization_points()) or 0)
					if need > have then
						grant_specialization_points(need - have)
						summary.notes[#summary.notes + 1] = "perk_points_granted"
					end
					if need > 0 and skt.spend_specialization_points then
						skt:spend_specialization_points(need, deck)
					end
					local new_tier = BM.read_perk_tier(deck)
					if new_tier >= wanted_tier then
						mark_applied(summary, "perk_tier")
					else
						mark_skipped(summary, "perk_tier", "missing_points_or_tier")
					end
				elseif wanted_tier > local_tier then
					summary.notes[#summary.notes + 1] = "perk_tier_kept_local"
				end
			else
				mark_skipped(summary, "perk_deck", "equip_failed")
			end
		end
	end

	if managers.player and managers.player.check_skills then
		managers.player:check_skills()
	end

	return summary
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
	payload.skill_unlocks = BM.read_skill_unlocks(skillset)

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

function BM.part_global_value(part_id)
	local td = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.weapon_mods and tweak_data.blackmarket.weapon_mods[part_id]
	if not td then
		return "normal"
	end

	if td.infamous then
		return "infamous"
	end

	return td.global_value or "normal"
end

-- BeardLib customs set `custom = true`. Missing IDs (mod not installed) also count as unavailable.
function BM.factory_availability(factory_id)
	if not factory_id then
		return false, "missing_data"
	end

	local fac = tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory[factory_id]
	if not fac then
		return false, "custom_missing"
	end

	if fac.custom then
		return true, "custom_present"
	end

	return true, nil
end

function BM.part_availability(part_id)
	if not part_id then
		return false, "missing_data"
	end

	local part = tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory.parts and tweak_data.weapon.factory.parts[part_id]
	if not part then
		return false, "custom_missing"
	end

	if part.custom then
		return true, "custom_present"
	end

	return true, nil
end

function BM.tweak_item_availability(group, id)
	if not id then
		return false, "missing_data"
	end

	local td = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket[group] and tweak_data.blackmarket[group][id]
	if not td then
		-- Some throwables live under projectiles
		if group == "projectiles" or group == "grenades" then
			td = tweak_data.blackmarket and (tweak_data.blackmarket.projectiles and tweak_data.blackmarket.projectiles[id])
		end
	end

	if not td then
		return false, "custom_missing"
	end

	if td.custom then
		return true, "custom_present"
	end

	return true, nil
end

function BM.scan_payload_customs(payload)
	local blocked = {}
	if type(payload) ~= "table" then
		return blocked
	end

	local function add(key, id, reason)
		blocked[#blocked + 1] = {
			key = key,
			id = id,
			name = tostring(id),
			reason = reason or "custom_missing"
		}
	end

	for _, key in ipairs({
		"primary",
		"secondary"
	}) do
		local wanted = payload[key]
		if type(wanted) == "table" and wanted.factory_id then
			local ok, reason = BM.factory_availability(wanted.factory_id)
			if not ok then
				add(key, wanted.factory_id, reason)
			else
				for _, part_id in ipairs(wanted.blueprint or {}) do
					if not BM.is_default_part(wanted.factory_id, part_id) then
						local part_ok, part_reason = BM.part_availability(part_id)
						if not part_ok then
							add(key .. "_attachment", part_id, part_reason)
						end
					end
				end
			end
		end
	end

	if payload.mask and payload.mask.mask_id then
		local ok, reason = BM.tweak_item_availability("masks", payload.mask.mask_id)
		if not ok then
			add("mask", payload.mask.mask_id, reason)
		end
	end

	if payload.melee then
		local ok, reason = BM.tweak_item_availability("melee_weapons", payload.melee)
		if not ok then
			add("melee", payload.melee, reason)
		end
	end

	if payload.grenade then
		local ok, reason = BM.tweak_item_availability("projectiles", payload.grenade)
		if not ok then
			add("grenade", payload.grenade, reason)
		end
	end

	if payload.player_style then
		local ok, reason = BM.tweak_item_availability("player_styles", payload.player_style)
		if not ok then
			add("player_style", payload.player_style, reason)
		end
	end

	if payload.glove_id then
		local ok, reason = BM.tweak_item_availability("gloves", payload.glove_id)
		if not ok then
			add("glove_id", payload.glove_id, reason)
		end
	end

	return blocked
end

function BM.is_default_part(factory_id, part_id)
	if not factory_id or not part_id or not managers.weapon_factory then
		return false
	end

	local defaults = managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id) or {}
	return table.contains(defaults, part_id)
end

function BM.is_part_owned(part_id)
	local blm = managers.blackmarket
	if not blm or not part_id then
		return false
	end

	local gv = BM.part_global_value(part_id)
	if blm.has_inventory_item then
		return blm:has_inventory_item(gv, "weapon_mods", part_id) and true or false
	end

	return blm:get_item_amount(gv, "weapon_mods", part_id, true) > 0
end

function BM.part_display_name(part_id)
	local td = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.weapon_mods and tweak_data.blackmarket.weapon_mods[part_id]
	if td and td.name_id and managers.localization then
		return managers.localization:text(td.name_id)
	end

	return tostring(part_id)
end

function BM.part_modify_price(weapon_id, part_id, global_value)
	if managers.money and managers.money.get_weapon_modify_price and weapon_id and part_id then
		return managers.money:get_weapon_modify_price(weapon_id, part_id, global_value or BM.part_global_value(part_id)) or 0
	end

	return 0
end

function BM.part_coin_cost(part_id)
	local factory_part = tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory.parts and tweak_data.weapon.factory.parts[part_id]
	local prices = tweak_data and tweak_data.safehouse and tweak_data.safehouse.prices
	local cost = 6
	if prices then
		if factory_part and factory_part.is_event_mod then
			cost = prices.event_weapon_mod or prices.weapon_mod or 6
		else
			cost = prices.weapon_mod or 6
		end
	end

	return math.floor(tonumber(cost) or 6)
end

function BM.coins_total()
	if managers.custom_safehouse and managers.custom_safehouse.coins then
		-- Digest values can be floats; UI and prices use whole coins.
		return math.floor(managers.custom_safehouse:coins() or 0)
	end
	return 0
end

function BM.cash_total()
	if managers.money and managers.money.total then
		return math.floor(managers.money:total() or 0)
	end
	return 0
end

function BM.format_amount(value)
	return tostring(math.floor(tonumber(value) or 0))
end

function BM.can_unlock_part_with_coins(part_id)
	if not part_id then
		return false, "missing_part"
	end

	if managers.custom_safehouse and managers.custom_safehouse.unlocked and not managers.custom_safehouse:unlocked() then
		if not LQS.relax_requirements() then
			return false, "safehouse_locked"
		end
	end

	local factory_part = tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory.parts and tweak_data.weapon.factory.parts[part_id]
	if not factory_part then
		return false, "unknown_part"
	end

	-- Achievement / unlockable parts cannot be bought with Continental Coins.
	if factory_part.is_a_unlockable == true then
		return false, "unlockable_only"
	end

	-- Event mods that are still locked cannot be purchased yet.
	if factory_part.is_event_mod and type(factory_part.is_event_mod) == "string" then
		return false, "event_locked"
	end

	local global_value = BM.part_global_value(part_id)
	if global_value and managers.dlc and tweak_data.lootdrop and tweak_data.lootdrop.global_values then
		local gv = tweak_data.lootdrop.global_values[global_value]
		if gv and gv.dlc and not managers.dlc:is_dlc_unlocked(global_value) then
			return false, "dlc_locked"
		end
	end

	return true
end

function BM.make_missing_attachment_entry(weapon_key, factory_id, weapon_id, part_id)
	local global_value = BM.part_global_value(part_id)
	local can_unlock, unlock_reason = BM.can_unlock_part_with_coins(part_id)
	local detail = nil
	if unlock_reason == "dlc_locked" then
		detail = {
			dlc = global_value,
			dlc_name = BM.dlc_display_name(global_value)
		}
	end

	return {
		part_id = part_id,
		weapon_key = weapon_key,
		factory_id = factory_id,
		weapon_id = weapon_id,
		global_value = global_value,
		name = BM.part_display_name(part_id),
		cc_price = BM.part_coin_cost(part_id),
		cash_price = BM.part_modify_price(weapon_id, part_id, global_value),
		-- legacy alias used by older summary formatters
		price = BM.part_modify_price(weapon_id, part_id, global_value),
		can_unlock_cc = can_unlock == true,
		unlock_reason = unlock_reason,
		detail = detail
	}
end

function BM.analyze_weapon_attachments(weapon_key, wanted)
	local result = {
		weapon_key = weapon_key,
		owned = {},
		missing = {},
		default = {}
	}

	if type(wanted) ~= "table" or not wanted.factory_id then
		return result
	end

	local factory_id = wanted.factory_id
	local weapon_id = managers.weapon_factory and managers.weapon_factory:get_weapon_id_by_factory_id(factory_id)
	local blueprint = wanted.blueprint or {}
	local category = weapon_key == "secondary" and "secondaries" or "primaries"
	local slot = BM.find_weapon_slot(category, wanted)
	local crafted = slot and managers.blackmarket:get_crafted_category_slot(category, slot)
	local crafted_bp = crafted and crafted.blueprint or {}

	for _, part_id in ipairs(blueprint) do
		if BM.is_default_part(factory_id, part_id) then
			result.default[#result.default + 1] = part_id
		elseif table.contains(crafted_bp, part_id) then
			result.owned[#result.owned + 1] = part_id
		elseif BM.is_part_owned(part_id) then
			result.owned[#result.owned + 1] = part_id
		else
			local part_ok, part_reason = BM.part_availability(part_id)
			local entry = BM.make_missing_attachment_entry(weapon_key, factory_id, weapon_id, part_id)
			if not part_ok then
				entry.can_unlock_cc = false
				entry.unlock_reason = part_reason or "custom_missing"
				entry.custom_blocked = true
			end
			result.missing[#result.missing + 1] = entry
		end
	end

	return result
end

function BM.collect_missing_attachments(payload)
	local missing = {}
	if type(payload) ~= "table" then
		return missing
	end

	for _, key in ipairs({
		"primary",
		"secondary"
	}) do
		local analysis = BM.analyze_weapon_attachments(key, payload[key])
		for _, entry in ipairs(analysis.missing) do
			missing[#missing + 1] = entry
		end
	end

	return missing
end

function BM.filter_unlockable_attachments(missing)
	local unlockable = {}
	for _, entry in ipairs(missing or {}) do
		if entry.can_unlock_cc and not entry.custom_blocked then
			unlockable[#unlockable + 1] = entry
		end
	end
	return unlockable
end

function BM.missing_attachments_total_cc(missing)
	local total = 0
	for _, entry in ipairs(missing or {}) do
		total = total + (tonumber(entry.cc_price) or 0)
	end
	return total
end

function BM.missing_attachments_total_cash(missing)
	local total = 0
	for _, entry in ipairs(missing or {}) do
		total = total + (tonumber(entry.cash_price or entry.price) or 0)
	end
	return total
end

-- Kept for older call sites / loc helpers.
function BM.missing_attachments_total_price(missing)
	return BM.missing_attachments_total_cash(missing)
end

function BM.part_id_set_from_entries(entries)
	local set = {}
	for _, entry in ipairs(entries or {}) do
		if entry.part_id then
			set[entry.part_id] = true
		end
	end
	return set
end

-- Greedy pick in list order while budget lasts.
function BM.pick_affordable_entries(entries, price_key, budget)
	local picked = {}
	local remaining = tonumber(budget) or 0
	price_key = price_key or "cash_price"

	for _, entry in ipairs(entries or {}) do
		local price = tonumber(entry[price_key] or entry.price) or 0
		if price <= remaining then
			picked[#picked + 1] = entry
			remaining = remaining - price
		end
	end

	return picked, remaining
end

function BM.find_part_inventory_global_value(part_id)
	local preferred = BM.part_global_value(part_id)
	local blm = managers.blackmarket
	if not blm then
		return preferred
	end

	if blm:get_item_amount(preferred, "weapon_mods", part_id, true) > 0 then
		return preferred
	end

	local inventory = blm._global and blm._global.inventory or {}
	for global_value, _ in pairs(inventory) do
		if blm:get_item_amount(global_value, "weapon_mods", part_id, true) > 0 then
			return global_value
		end
	end

	return preferred
end

function BM.unlock_part_with_coins(part_id)
	local blm = managers.blackmarket
	if not blm or not part_id then
		return false, "no_managers"
	end

	if BM.is_part_owned(part_id) then
		return true, "already_owned"
	end

	local can_unlock, reason = BM.can_unlock_part_with_coins(part_id)
	if not can_unlock then
		return false, reason or "not_purchasable"
	end

	local relax = LQS.relax_requirements()
	local cost = BM.part_coin_cost(part_id)
	if not relax and BM.coins_total() < cost then
		return false, "cant_afford_cc"
	end

	local global_value = BM.part_global_value(part_id)
	local ok, err = pcall(function()
		blm:add_to_inventory(global_value, "weapon_mods", part_id, true)

		if not relax and managers.custom_safehouse and managers.custom_safehouse.deduct_coins then
			local origin = "lqs_purchase_weapon_mod_" .. tostring(part_id)
			if TelemetryConst and TelemetryConst.economy_origin and TelemetryConst.economy_origin.purchase_weapon_mod then
				origin = TelemetryConst.economy_origin.purchase_weapon_mod .. tostring(part_id)
			end
			managers.custom_safehouse:deduct_coins(cost, origin)
		end
	end)

	if not ok then
		LQS:log("unlock_part_with_coins failed: " .. tostring(err))
		return false, "buy_failed"
	end

	return true, "unlocked"
end

local function allow_unlock_part(options, part_id)
	if options.unlock_part_ids then
		return options.unlock_part_ids[part_id] == true
	end
	return options.unlock_missing == true
end

local function allow_install_missing_part(options, part_id)
	if options.install_part_ids then
		return options.install_part_ids[part_id] == true
	end
	return options.install_missing == true
end

-- options: unlock_part_ids / install_part_ids (preferred) or unlock_missing / install_missing
function BM.install_weapon_part(category, slot, part_id, options)
	options = options or {}
	if options == true then
		-- legacy: buy_missing meant cash-only invent+install
		options = {
			unlock_missing = false,
			install_missing = true
		}
	end

	local blm = managers.blackmarket
	local crafted = blm and blm:get_crafted_category_slot(category, slot)
	if not crafted then
		return false, "no_weapon"
	end

	if table.contains(crafted.blueprint or {}, part_id) then
		return true, "already"
	end

	if BM.is_default_part(crafted.factory_id, part_id) then
		return true, "default"
	end

	local part_ok, part_reason = BM.part_availability(part_id)
	if not part_ok then
		return false, part_reason or "custom_missing"
	end

	local owned = BM.is_part_owned(part_id)
	if not owned and allow_unlock_part(options, part_id) then
		local ok, unlock_reason = BM.unlock_part_with_coins(part_id)
		if not ok then
			return false, unlock_reason or "not_owned"
		end
		owned = BM.is_part_owned(part_id)
	end

	if not owned then
		return false, "not_owned"
	end

	local global_value = BM.find_part_inventory_global_value(part_id)

	-- Already-owned parts (not from the CC unlock path this import): install free of cash charge.
	-- Missing parts the user confirmed to attach: charge cash like vanilla wm_buy.
	local was_missing = options.missing_part_ids and options.missing_part_ids[part_id] == true
	if was_missing and not allow_install_missing_part(options, part_id) then
		return true, "unlocked_only"
	end

	if was_missing and allow_install_missing_part(options, part_id) then
		local relax = LQS.relax_requirements()
		local price = BM.part_modify_price(crafted.weapon_id, part_id, global_value)
		if not relax and BM.cash_total() < price then
			return false, "cant_afford_cash"
		end

		local ok, err = pcall(function()
			blm:buy_and_modify_weapon(category, slot, global_value, part_id, relax, false)
		end)
		if not ok then
			LQS:log("install_weapon_part buy failed: " .. tostring(err))
			return false, "buy_failed"
		end

		return true, "bought"
	end

	local ok, err = pcall(function()
		blm:buy_and_modify_weapon(category, slot, global_value, part_id, true, false)
	end)
	if not ok then
		LQS:log("install_weapon_part install failed: " .. tostring(err))
		return false, "equip_failed"
	end

	return true, "installed"
end

function BM.apply_weapon_blueprint(category, slot, wanted, options, summary, weapon_key)
	summary = summary or summary_new()
	summary.unlocked_attachments = summary.unlocked_attachments or {}
	summary.bought_attachments = summary.bought_attachments or {}
	summary.installed_attachments = summary.installed_attachments or {}

	if type(wanted) ~= "table" or not wanted.blueprint then
		return summary
	end

	if options == true or options == false or options == nil then
		options = {
			unlock_missing = false,
			install_missing = options == true,
			missing_part_ids = {}
		}
	end

	for _, part_id in ipairs(wanted.blueprint) do
		if not BM.is_default_part(wanted.factory_id, part_id) then
			local ok, reason = BM.install_weapon_part(category, slot, part_id, options)
			if ok then
				if reason == "unlocked_only" then
					summary.unlocked_attachments[#summary.unlocked_attachments + 1] = {
						weapon_key = weapon_key,
						part_id = part_id,
						name = BM.part_display_name(part_id)
					}
				elseif reason == "bought" then
					summary.bought_attachments[#summary.bought_attachments + 1] = {
						weapon_key = weapon_key,
						part_id = part_id,
						name = BM.part_display_name(part_id)
					}
				elseif reason == "installed" then
					summary.installed_attachments[#summary.installed_attachments + 1] = {
						weapon_key = weapon_key,
						part_id = part_id,
						name = BM.part_display_name(part_id)
					}
				end
			elseif reason == "not_owned" or reason == "cant_afford_cc" or reason == "cant_afford_cash" or reason == "unlockable_only" or reason == "event_locked" or reason == "dlc_locked" or reason == "custom_missing" then
				local weapon_id = managers.weapon_factory:get_weapon_id_by_factory_id(wanted.factory_id)
				local entry = BM.make_missing_attachment_entry(weapon_key, wanted.factory_id, weapon_id, part_id)
				entry.reason = reason
				summary.missing_attachments[#summary.missing_attachments + 1] = entry
				mark_skipped(summary, weapon_key .. "_attachment", reason, entry.detail)
			else
				mark_skipped(summary, weapon_key .. "_attachment", reason or "failed")
			end
		end
	end

	return summary
end

function BM.find_weapon_slot(category, wanted)
	if type(wanted) ~= "table" or not wanted.factory_id then
		return nil, "missing_data"
	end

	local crafted_items = managers.blackmarket:get_crafted_category(category)
	if type(crafted_items) ~= "table" then
		return nil, "no_crafted"
	end

	local factory_match = nil

	for slot, crafted in pairs(crafted_items) do
		if type(crafted) == "table" and crafted.factory_id == wanted.factory_id then
			if blueprint_equal(crafted.blueprint, wanted.blueprint or {}) then
				return slot, "exact"
			end

			if not factory_match then
				factory_match = slot
			end
		end
	end

	if factory_match then
		return factory_match, "factory_only"
	end

	return nil, "not_owned"
end

function BM.max_weapon_slots()
	return (tweak_data and tweak_data.gui and tweak_data.gui.MAX_WEAPON_SLOTS) or 72
end

function BM.weapon_id_from_wanted(wanted)
	if type(wanted) ~= "table" or not wanted.factory_id or not managers.weapon_factory then
		return nil
	end

	return managers.weapon_factory:get_weapon_id_by_factory_id(wanted.factory_id)
end

function BM.weapon_display_name(weapon_id)
	if weapon_id and managers.weapon_factory and managers.weapon_factory.get_weapon_name_by_weapon_id then
		return managers.weapon_factory:get_weapon_name_by_weapon_id(weapon_id) or tostring(weapon_id)
	end

	return tostring(weapon_id or "?")
end

function BM.weapon_buy_price(weapon_id)
	if managers.money and managers.money.get_weapon_price_modified and weapon_id then
		return math.floor(managers.money:get_weapon_price_modified(weapon_id) or 0)
	end

	return 0
end

function BM.weapon_slot_unlock_price()
	if managers.money and managers.money.get_buy_weapon_slot_price then
		return math.floor(managers.money:get_buy_weapon_slot_price() or 0)
	end

	return 0
end

function BM.dlc_display_name(dlc_id)
	if not dlc_id then
		return nil
	end

	local gv = tweak_data and tweak_data.lootdrop and tweak_data.lootdrop.global_values and tweak_data.lootdrop.global_values[dlc_id]
	if gv and gv.name_id and managers.localization then
		return managers.localization:text(gv.name_id)
	end

	if managers.localization and managers.localization.exists and managers.localization:exists(tostring(dlc_id)) then
		return managers.localization:text(tostring(dlc_id))
	end

	return tostring(dlc_id)
end

function BM.is_dlc_content_unlocked(dlc_or_gv)
	if not dlc_or_gv or dlc_or_gv == "normal" or dlc_or_gv == "infamous" then
		return true
	end

	if not managers.dlc then
		return true
	end

	return managers.dlc:is_dlc_unlocked(dlc_or_gv) and true or false
end

-- Returns: buyable (bool), reason (string), detail (table|nil)
function BM.diagnose_weapon_lock(weapon_id, payload)
	if not weapon_id then
		return false, "missing_weapon", nil
	end

	local data = Global.blackmarket_manager and Global.blackmarket_manager.weapons and Global.blackmarket_manager.weapons[weapon_id]
	local blm = managers.blackmarket
	local unlocked = data and data.unlocked

	if unlocked == nil and blm and blm.weapon_unlocked then
		local ok, result = pcall(function()
			return blm:weapon_unlocked(weapon_id)
		end)
		if ok then
			unlocked = result and true or false
		end
	end

	local weapon_td = tweak_data and tweak_data.weapon and tweak_data.weapon[weapon_id]
	local def = tweak_data and tweak_data.upgrades and tweak_data.upgrades.definitions and tweak_data.upgrades.definitions[weapon_id]
	local dlc = (weapon_td and weapon_td.dlc) or (def and def.dlc)
	local global_value = weapon_td and weapon_td.global_value

	if dlc and not BM.is_dlc_content_unlocked(dlc) then
		return false, "dlc_locked", {
			dlc = dlc,
			dlc_name = BM.dlc_display_name(dlc)
		}
	end

	if global_value and not BM.is_dlc_content_unlocked(global_value) then
		return false, "dlc_locked", {
			dlc = global_value,
			dlc_name = BM.dlc_display_name(global_value)
		}
	end

	if data and data.func_based then
		local fn = blm and blm[data.func_based]
		local ok = true
		if type(fn) == "function" then
			local call_ok, result = pcall(fn, blm)
			ok = call_ok and result and true or false
		else
			ok = false
		end

		if not ok then
			return false, "achievement_locked", {
				unlock_func = data.func_based
			}
		end
	end

	if data and data.skill_based then
		local factory_id = managers.weapon_factory and managers.weapon_factory.get_factory_id_by_weapon_id and managers.weapon_factory:get_factory_id_by_weapon_id(weapon_id)
		return diagnose_skill_lock(weapon_id, payload, factory_id)
	end

	if unlocked then
		return true, nil, nil
	end

	local required_level = data and tonumber(data.level) or 0
	local player_level = managers.experience and managers.experience:current_level() or 0
	if required_level > 0 and player_level < required_level then
		if LQS.relax_requirements() then
			return true, "level_relaxed", {
				required_level = required_level,
				player_level = player_level
			}
		end

		return false, "level_locked", {
			required_level = required_level,
			player_level = player_level
		}
	end

	if LQS.relax_requirements() then
		return true, "level_relaxed", nil
	end

	return false, "locked", {
		required_level = required_level > 0 and required_level or nil,
		player_level = player_level
	}
end

function BM.is_weapon_unlocked_for_buy(weapon_id, payload)
	local buyable, reason, detail = BM.diagnose_weapon_lock(weapon_id, payload)
	return buyable, reason, detail
end

function BM.grant_weapon_unlock(weapon_id)
	local data = Global.blackmarket_manager and Global.blackmarket_manager.weapons and Global.blackmarket_manager.weapons[weapon_id]
	if data then
		data.unlocked = true
		return true
	end
	return false
end

function BM.find_empty_weapon_slot(category)
	local blm = managers.blackmarket
	if not blm then
		return nil
	end

	if blm._get_free_weapon_slot then
		return blm:_get_free_weapon_slot(category)
	end

	local crafted = blm:get_crafted_category(category) or {}
	for i = 1, BM.max_weapon_slots() do
		if blm:is_weapon_slot_unlocked(category, i) and not crafted[i] then
			return i
		end
	end

	return nil
end

function BM.find_locked_weapon_slot(category)
	local blm = managers.blackmarket
	if not blm then
		return nil
	end

	for i = 1, BM.max_weapon_slots() do
		if not blm:is_weapon_slot_unlocked(category, i) then
			return i
		end
	end

	return nil
end

function BM.list_replaceable_weapon_slots(category)
	local blm = managers.blackmarket
	local list = {}
	if not blm then
		return list
	end

	local crafted = blm:get_crafted_category(category) or {}
	for i = 1, BM.max_weapon_slots() do
		if blm:is_weapon_slot_unlocked(category, i) and crafted[i] then
			list[#list + 1] = {
				slot = i,
				weapon_id = crafted[i].weapon_id,
				factory_id = crafted[i].factory_id,
				name = BM.weapon_display_name(crafted[i].weapon_id)
			}
		end
	end

	return list
end

function BM.collect_missing_weapons(payload)
	local missing = {}
	if type(payload) ~= "table" then
		return missing
	end

	for _, key in ipairs({
		"primary",
		"secondary"
	}) do
		local wanted = payload[key]
		local category = key == "secondary" and "secondaries" or "primaries"
		if type(wanted) == "table" and wanted.factory_id then
			local slot = BM.find_weapon_slot(category, wanted)
			if not slot then
				local fac_ok, fac_reason = BM.factory_availability(wanted.factory_id)
				local weapon_id = BM.weapon_id_from_wanted(wanted)
				local buyable, reason, detail = false, fac_reason or "custom_missing", nil
				if fac_ok then
					buyable, reason, detail = BM.is_weapon_unlocked_for_buy(weapon_id, payload)
				end
				missing[#missing + 1] = {
					weapon_key = key,
					category = category,
					wanted = wanted,
					weapon_id = weapon_id,
					factory_id = wanted.factory_id,
					name = BM.weapon_display_name(weapon_id) or tostring(wanted.factory_id),
					price = fac_ok and BM.weapon_buy_price(weapon_id) or 0,
					buyable = buyable == true,
					reason = reason,
					detail = detail
				}
			end
		end
	end

	return missing
end

function BM.execute_weapon_buy_plan(category, wanted, plan, payload)
	local blm = managers.blackmarket
	if not blm or type(plan) ~= "table" or not plan.slot then
		return nil, "bad_plan"
	end

	local weapon_id = BM.weapon_id_from_wanted(wanted)
	if not weapon_id then
		return nil, "missing_weapon"
	end

	local buyable, reason = BM.is_weapon_unlocked_for_buy(weapon_id, payload)
	local data = Global.blackmarket_manager and Global.blackmarket_manager.weapons and Global.blackmarket_manager.weapons[weapon_id]
	if data and data.skill_based and data.unlocked then
		buyable = true
	end
	if not buyable then
		return nil, reason or "locked"
	end

	if data and data.skill_based and not data.unlocked then
		return nil, "skill_locked"
	end

	local relax = LQS.relax_requirements()
	if relax then
		BM.grant_weapon_unlock(weapon_id)
	end

	local need_unlock = plan.unlock_slot == true or not blm:is_weapon_slot_unlocked(category, plan.slot)
	local slot_price = need_unlock and BM.weapon_slot_unlock_price() or 0
	local weapon_price = BM.weapon_buy_price(weapon_id)
	local total = slot_price + weapon_price

	if not relax and BM.cash_total() < total then
		return nil, "cant_afford_cash"
	end

	local ok, err = pcall(function()
		if plan.replace_slot then
			blm:on_sell_weapon(category, plan.replace_slot)
		end

		if need_unlock then
			if relax and blm._unlock_weapon_slot then
				blm:_unlock_weapon_slot(category, plan.slot)
			else
				blm:buy_unlock_weapon_slot(category, plan.slot)
			end
		end

		blm:on_buy_weapon_platform(category, weapon_id, plan.slot, relax)
	end)

	if not ok then
		LQS:log("execute_weapon_buy_plan failed: " .. tostring(err))
		return nil, "buy_failed"
	end

	return plan.slot, relax and "granted" or "bought"
end

function BM.find_mask_slot(wanted)
	if type(wanted) ~= "table" or not wanted.mask_id then
		return nil, "missing_data"
	end

	local crafted_items = managers.blackmarket:get_crafted_category("masks")
	if type(crafted_items) ~= "table" then
		return nil, "no_crafted"
	end

	for slot, crafted in pairs(crafted_items) do
		if type(crafted) == "table" and crafted.mask_id == wanted.mask_id then
			return slot, "mask_id"
		end
	end

	return nil, "not_owned"
end

function BM.apply_equipment_payload(payload, options)
	local summary = summary_new()
	local blm = managers.blackmarket
	options = options or {}

	if type(payload) ~= "table" or not blm then
		return nil, "bad_payload"
	end

	BM.apply_skills_payload(payload, summary, options)

	summary.bought_weapons = summary.bought_weapons or {}

	local function try_weapon(key, category)
		local wanted = payload[key]
		if not wanted then
			return
		end

		local fac_ok, fac_reason = BM.factory_availability(wanted.factory_id)
		if not fac_ok then
			mark_skipped(summary, key, fac_reason or "custom_missing", {
				id = wanted.factory_id
			})
			return
		end

		local slot, match = BM.find_weapon_slot(category, wanted)
		if not slot then
			local plan = options.weapon_plans and options.weapon_plans[key]
			if plan and plan.action == "buy" then
				local bought_slot, buy_reason = BM.execute_weapon_buy_plan(category, wanted, plan, payload)
				if not bought_slot then
					mark_skipped(summary, key, buy_reason or "buy_failed")
					return
				end

				slot = bought_slot
				match = "bought"
				summary.bought_weapons[#summary.bought_weapons + 1] = {
					weapon_key = key,
					slot = slot,
					weapon_id = BM.weapon_id_from_wanted(wanted),
					name = BM.weapon_display_name(BM.weapon_id_from_wanted(wanted)),
					unlocked_slot = plan.unlock_slot == true,
					replaced_slot = plan.replace_slot
				}
			else
				mark_skipped(
					summary,
					key,
					(plan and plan.reason) or match or "not_owned",
					plan and plan.detail or nil
				)
				return
			end
		end

		local ok = blm:equip_weapon(category, slot, true)
		if ok == false then
			mark_skipped(summary, key, "equip_failed")
			return
		end

		mark_applied(summary, key)
		if match == "bought" then
			summary.notes[#summary.notes + 1] = key .. "_bought"
		end

		BM.apply_weapon_blueprint(category, slot, wanted, {
			unlock_missing = options.unlock_missing == true,
			install_missing = options.install_missing == true or options.buy_missing == true,
			unlock_part_ids = options.unlock_part_ids,
			install_part_ids = options.install_part_ids,
			missing_part_ids = options.missing_part_ids or {}
		}, summary, key)
	end

	summary.missing_attachments = summary.missing_attachments or {}
	summary.unlocked_attachments = summary.unlocked_attachments or {}
	summary.bought_attachments = summary.bought_attachments or {}
	summary.installed_attachments = summary.installed_attachments or {}
	try_weapon("primary", "primaries")
	try_weapon("secondary", "secondaries")

	if payload.mask then
		local mask_ok, mask_reason = BM.tweak_item_availability("masks", payload.mask.mask_id)
		if not mask_ok then
			mark_skipped(summary, "mask", mask_reason or "custom_missing", {
				id = payload.mask.mask_id
			})
		else
			local slot, match = BM.find_mask_slot(payload.mask)
			if slot then
				blm:equip_mask(slot)
				mark_applied(summary, "mask")
				if match ~= "exact" then
					summary.notes[#summary.notes + 1] = "mask_cosmetics_ignored"
				end
			else
				mark_skipped(summary, "mask", match or "not_owned")
			end
		end
	end

	if payload.melee then
		local avail_ok, avail_reason = BM.tweak_item_availability("melee_weapons", payload.melee)
		if not avail_ok then
			mark_skipped(summary, "melee", avail_reason or "custom_missing", {
				id = payload.melee
			})
		else
			local ok, reason, detail = diagnose_bm_item_lock("melee_weapons", payload.melee, "melee_weapons", payload)
			local melee_data = Global.blackmarket_manager and Global.blackmarket_manager.melee_weapons and Global.blackmarket_manager.melee_weapons[payload.melee]
			if ok and melee_data and melee_data.skill_based and not melee_data.unlocked then
				ok, reason = false, "skill_locked"
			end
			if ok and LQS.relax_requirements() and not is_unlocked_table("melee_weapons", payload.melee) then
				BM.grant_bm_unlock("melee_weapons", payload.melee)
			end
			if ok then
				blm:equip_melee_weapon(payload.melee)
				mark_applied(summary, "melee")
			else
				mark_skipped(summary, "melee", reason or "locked", detail)
			end
		end
	end

	if payload.grenade then
		local avail_ok, avail_reason = BM.tweak_item_availability("projectiles", payload.grenade)
		if not avail_ok then
			mark_skipped(summary, "grenade", avail_reason or "custom_missing", {
				id = payload.grenade
			})
		else
			local ok, reason, detail = diagnose_bm_item_lock("grenades", payload.grenade, "projectiles", payload)
			local nade_data = Global.blackmarket_manager and Global.blackmarket_manager.grenades and Global.blackmarket_manager.grenades[payload.grenade]
			if ok and nade_data and nade_data.skill_based and not nade_data.unlocked then
				ok, reason = false, "skill_locked"
			end
			if ok and LQS.relax_requirements() and not is_unlocked_table("grenades", payload.grenade) then
				BM.grant_bm_unlock("grenades", payload.grenade)
			end
			if ok then
				blm:equip_grenade(payload.grenade)
				mark_applied(summary, "grenade")
			else
				mark_skipped(summary, "grenade", reason or "locked", detail)
			end
		end
	end

	if payload.armor then
		local ok, reason, detail = diagnose_bm_item_lock("armors", payload.armor, "armors", payload)
		if ok and LQS.relax_requirements() and not is_unlocked_table("armors", payload.armor) then
			BM.grant_bm_unlock("armors", payload.armor)
		end
		if ok then
			blm:equip_armor(payload.armor)
			mark_applied(summary, "armor")
		else
			mark_skipped(summary, "armor", reason or "locked", detail)
		end
	end

	if payload.armor_skin and blm.set_equipped_armor_skin then
		local ok, err = pcall(function()
			blm:set_equipped_armor_skin(payload.armor_skin)
		end)
		if ok then
			mark_applied(summary, "armor_skin")
		else
			mark_skipped(summary, "armor_skin", tostring(err))
		end
	end

	if payload.deployable then
		local ok, err = pcall(function()
			blm:equip_deployable({
				target_slot = 1,
				name = payload.deployable
			}, true)
		end)
		if ok then
			mark_applied(summary, "deployable")
		else
			mark_skipped(summary, "deployable", tostring(err))
		end
	end

	if payload.secondary_deployable then
		local ok, err = pcall(function()
			blm:equip_deployable({
				target_slot = 2,
				name = payload.secondary_deployable
			}, true)
		end)
		if ok then
			mark_applied(summary, "secondary_deployable")
		else
			mark_skipped(summary, "secondary_deployable", tostring(err))
		end
	end

	if payload.player_style and blm.set_equipped_player_style then
		local avail_ok, avail_reason = BM.tweak_item_availability("player_styles", payload.player_style)
		if not avail_ok then
			mark_skipped(summary, "player_style", avail_reason or "custom_missing", {
				id = payload.player_style
			})
		else
			local ok, err = pcall(function()
				blm:set_equipped_player_style(payload.player_style)
				if payload.suit_variation and blm.set_suit_variations then
					local variations = blm.get_suit_variations and blm:get_suit_variations() or {}
					variations[payload.player_style] = payload.suit_variation
					blm:set_suit_variations(variations)
				end
			end)
			if ok then
				mark_applied(summary, "player_style")
			else
				mark_skipped(summary, "player_style", tostring(err))
			end
		end
	end

	if payload.glove_id and blm.set_equipped_glove_id then
		local avail_ok, avail_reason = BM.tweak_item_availability("gloves", payload.glove_id)
		if not avail_ok then
			mark_skipped(summary, "glove_id", avail_reason or "custom_missing", {
				id = payload.glove_id
			})
		else
			local ok, err = pcall(function()
				blm:set_equipped_glove_id(payload.glove_id)
			end)
			if ok then
				mark_applied(summary, "glove_id")
			else
				mark_skipped(summary, "glove_id", tostring(err))
			end
		end
	end

	if MenuCallbackHandler and MenuCallbackHandler._update_outfit_information then
		MenuCallbackHandler:_update_outfit_information()
	end

	return summary
end

function BM.apply_payload_to_profile(index, payload, options)
	if not managers.multi_profile or not managers.blackmarket then
		return nil, "no_managers"
	end

	if type(payload) ~= "table" then
		return nil, "bad_payload"
	end

	options = options or {}
	local mpm = managers.multi_profile
	local previous = mpm:current_profile_index()
	local switched = false

	local function restore_profile()
		if switched and previous then
			local ok_restore = pcall(function()
				mpm:set_current_profile(previous)
			end)
			if not ok_restore then
				LQS:log("Failed to restore previous profile " .. tostring(previous))
			end
		end
	end

	local ok_save, save_err = pcall(function()
		mpm:save_current()
	end)
	if not ok_save then
		LQS:log("save_current before import failed: " .. tostring(save_err))
		return nil, "unexpected"
	end

	switched = previous ~= index
	if switched then
		local ok_switch, switch_err = pcall(function()
			mpm:set_current_profile(index)
		end)
		if not ok_switch then
			LQS:log("set_current_profile failed: " .. tostring(switch_err))
			return nil, "unexpected"
		end
	end

	local ok, summary_or_err = pcall(function()
		return BM.apply_equipment_payload(payload, options)
	end)

	if not ok then
		LQS:log("apply_equipment_payload failed: " .. tostring(summary_or_err))
		restore_profile()
		return nil, "unexpected"
	end

	if type(summary_or_err) ~= "table" then
		restore_profile()
		return nil, tostring(summary_or_err or "bad_payload")
	end

	-- save_current() writes selected_skill_switch into profile.skillset.
	-- Force the chosen skill page active, then link it to this equipment set.
	local ok_finish, finish_err = pcall(function()
		local skillset_index = tonumber(options.skillset_index)
		if skillset_index and skillset_index > 0 and managers.skilltree then
			local skt = managers.skilltree
			if skt:get_selected_skill_switch() ~= skillset_index then
				skt:switch_skills(skillset_index)
			end
			mpm:save_current()
			local profile = mpm:current_profile()
			if profile then
				profile.skillset = skillset_index
			end
		else
			mpm:save_current()
		end
	end)

	if not ok_finish then
		LQS:log("post-apply save/skillset link failed: " .. tostring(finish_err))
		restore_profile()
		return nil, "unexpected"
	end

	restore_profile()
	return summary_or_err
end
