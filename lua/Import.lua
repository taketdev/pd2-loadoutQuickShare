-- Loadout import (equipment + skills + weapon buy + CC unlock / cash attach)
LQS = LQS or {}
LQS.Import = LQS.Import or {}

local Import = LQS.Import

function Import.read_clipboard_code()
	local code = Application:get_clipboard()
	if type(code) ~= "string" then
		return nil, "empty_clipboard"
	end

	code = string.gsub(code, "^%s+", "")
	code = string.gsub(code, "%s+$", "")

	if code == "" then
		return nil, "empty_clipboard"
	end

	if string.sub(code, 1, #LQS.Codec.PREFIX) ~= LQS.Codec.PREFIX then
		return nil, "bad_prefix"
	end

	return code
end

function Import.decode_clipboard()
	local code, clip_err = Import.read_clipboard_code()
	if not code then
		return nil, clip_err
	end

	local payload, decode_err = LQS.Codec.decode(code)
	if not payload then
		return nil, decode_err
	end

	return payload, code
end

local function missing_part_id_set(missing)
	return LQS.Blackmarket.part_id_set_from_entries(missing)
end

local function count_keys(set)
	local n = 0
	for _ in pairs(set or {}) do
		n = n + 1
	end
	return n
end

function Import.apply_to_profile(index, payload, skillset_index, flags)
	flags = flags or {}
	local title = managers.localization:text("lqs_import_title")
	local unlock_part_ids = flags.unlock_part_ids or {}
	local install_part_ids = flags.install_part_ids or {}
	local weapon_plans = flags.weapon_plans or {}

	local summary, err = LQS.Blackmarket.apply_payload_to_profile(index, payload, {
		skillset_index = skillset_index,
		unlock_part_ids = unlock_part_ids,
		install_part_ids = install_part_ids,
		missing_part_ids = flags.missing_part_ids or {},
		weapon_plans = weapon_plans,
		skill_mode = flags.skill_mode,
		perk_mode = flags.perk_mode
	})
	if not summary then
		LQS.Errors.show(title, err or "unexpected")
		return false
	end

	LQS:log(
		"Imported loadout into profile "
			.. tostring(index)
			.. " skillset "
			.. tostring(skillset_index)
			.. " unlock_parts="
			.. tostring(count_keys(unlock_part_ids))
			.. " install_parts="
			.. tostring(count_keys(install_part_ids))
	)
	LQS.Dialogs.show_message(
		title,
		managers.localization:text("lqs_import_success_header", {
			name = LQS.Dialogs.profile_label(index)
		}) .. "\n\n" .. LQS.Dialogs.format_import_summary(summary)
	)

	return true
end

local function ask_partial_or_nothing(title, prompt, on_partial, on_nothing)
	LQS.Dialogs.confirm(
		title,
		prompt,
		on_partial,
		on_nothing,
		managers.localization:text("lqs_import_partial_yes"),
		managers.localization:text("lqs_import_partial_no")
	)
end

function Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_part_ids, weapon_plans, modes)
	unlock_part_ids = unlock_part_ids or {}
	weapon_plans = weapon_plans or {}
	modes = modes or {}
	local part_ids = missing_part_id_set(missing)
	local installable = {}

	for _, entry in ipairs(missing or {}) do
		local will_own = unlock_part_ids[entry.part_id] == true
		local already = LQS.Blackmarket.is_part_owned(entry.part_id)
		if will_own or already then
			installable[#installable + 1] = entry
		end
	end

	local function apply_with_install_set(install_part_ids)
		Import.apply_to_profile(index, payload, skillset_index, {
			unlock_part_ids = unlock_part_ids,
			install_part_ids = install_part_ids or {},
			missing_part_ids = part_ids,
			weapon_plans = weapon_plans,
			skill_mode = modes.skill_mode,
			perk_mode = modes.perk_mode
		})
	end

	if #installable == 0 then
		apply_with_install_set({})
		return
	end

	local total_cash = LQS.Blackmarket.missing_attachments_total_cash(installable)
	local cash = LQS.Blackmarket.cash_total()

	if cash <= 0 then
		apply_with_install_set({})
		return
	end

	if cash >= total_cash then
		LQS.Dialogs.confirm(
			managers.localization:text("lqs_import_install_title"),
			LQS.Dialogs.format_install_attachments_prompt(installable),
			function()
				apply_with_install_set(LQS.Blackmarket.part_id_set_from_entries(installable))
			end,
			function()
				apply_with_install_set({})
			end,
			managers.localization:text("lqs_import_install_yes"),
			managers.localization:text("lqs_import_install_no")
		)
		return
	end

	local affordable = LQS.Blackmarket.pick_affordable_entries(installable, "cash_price", cash)
	if #affordable == 0 then
		apply_with_install_set({})
		return
	end

	local partial_total = LQS.Blackmarket.missing_attachments_total_cash(affordable)
	ask_partial_or_nothing(
		managers.localization:text("lqs_import_install_title"),
		LQS.Dialogs.format_partial_install_prompt(installable, affordable, cash, partial_total),
		function()
			apply_with_install_set(LQS.Blackmarket.part_id_set_from_entries(affordable))
		end,
		function()
			apply_with_install_set({})
		end
	)
end

function Import.ask_unlock_then_install(index, payload, skillset_index, missing, weapon_plans, modes)
	modes = modes or {}
	local unlockable = LQS.Blackmarket.filter_unlockable_attachments(missing)

	local function continue_with(unlock_part_ids)
		Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_part_ids or {}, weapon_plans, modes)
	end

	if #unlockable == 0 then
		continue_with({})
		return
	end

	local total_cc = LQS.Blackmarket.missing_attachments_total_cc(unlockable)
	local coins = LQS.Blackmarket.coins_total()

	if coins <= 0 then
		continue_with({})
		return
	end

	if coins >= total_cc then
		LQS.Dialogs.confirm(
			managers.localization:text("lqs_import_unlock_title"),
			LQS.Dialogs.format_unlock_attachments_prompt(unlockable),
			function()
				continue_with(LQS.Blackmarket.part_id_set_from_entries(unlockable))
			end,
			function()
				continue_with({})
			end,
			managers.localization:text("lqs_import_unlock_yes"),
			managers.localization:text("lqs_import_unlock_no")
		)
		return
	end

	local affordable = LQS.Blackmarket.pick_affordable_entries(unlockable, "cc_price", coins)
	if #affordable == 0 then
		continue_with({})
		return
	end

	local partial_total = LQS.Blackmarket.missing_attachments_total_cc(affordable)
	ask_partial_or_nothing(
		managers.localization:text("lqs_import_unlock_title"),
		LQS.Dialogs.format_partial_unlock_prompt(unlockable, affordable, coins, partial_total),
		function()
			continue_with(LQS.Blackmarket.part_id_set_from_entries(affordable))
		end,
		function()
			continue_with({})
		end
	)
end

local function offer_buy_weapon(entry, plan_slot, unlock_slot, replace_slot, on_done)
	if LQS.relax_requirements() then
		on_done({
			action = "buy",
			slot = plan_slot,
			unlock_slot = unlock_slot == true,
			replace_slot = replace_slot
		})
		return
	end

	local slot_price = unlock_slot and LQS.Blackmarket.weapon_slot_unlock_price() or 0
	local total = (tonumber(entry.price) or 0) + slot_price
	local cash = LQS.Blackmarket.cash_total()

	if cash < total then
		on_done({
			action = "skip",
			reason = "cant_afford_cash"
		})
		return
	end

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_buy_weapon_title"),
		LQS.Dialogs.format_buy_weapon_prompt(entry, slot_price),
		function()
			on_done({
				action = "buy",
				slot = plan_slot,
				unlock_slot = unlock_slot == true,
				replace_slot = replace_slot
			})
		end,
		function()
			on_done({
				action = "skip",
				reason = "declined"
			})
		end,
		managers.localization:text("lqs_import_buy_weapon_yes"),
		managers.localization:text("lqs_import_weapon_skip")
	)
end

local function ask_replace_slot(entry, on_done)
	local replaceable = LQS.Blackmarket.list_replaceable_weapon_slots(entry.category)
	if #replaceable == 0 then
		on_done({
			action = "skip",
			reason = "no_replaceable_slot"
		})
		return
	end

	local entries = {}
	for _, slot_info in ipairs(replaceable) do
		entries[#entries + 1] = {
			text = managers.localization:text("lqs_import_replace_slot_button", {
				slot = tostring(slot_info.slot),
				name = tostring(slot_info.name)
			}),
			value = slot_info.slot
		}
	end

	LQS.Dialogs.show_paged_picker(
		managers.localization:text("lqs_import_replace_slot_title"),
		managers.localization:text("lqs_import_replace_slot_prompt", {
			weapon = LQS.Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.weapon_id)
		}),
		entries,
		"lqs_replace_slot_picker",
		1,
		function(slot)
			if not slot then
				on_done({
					action = "skip",
					reason = "declined_replace"
				})
				return
			end
			offer_buy_weapon(entry, slot, false, slot, on_done)
		end
	)
end

local function resolve_one_missing_weapon(entry, on_done)
	if not entry.buyable then
		on_done({
			action = "skip",
			reason = entry.reason or "locked",
			detail = entry.detail
		})
		return
	end

	local empty = LQS.Blackmarket.find_empty_weapon_slot(entry.category)
	if empty then
		offer_buy_weapon(entry, empty, false, nil, on_done)
		return
	end

	local locked = LQS.Blackmarket.find_locked_weapon_slot(entry.category)
	if locked then
		offer_buy_weapon(entry, locked, true, nil, on_done)
		return
	end

	-- All unlocked slots occupied.
	LQS.Dialogs.show_buttons(
		managers.localization:text("lqs_import_buy_weapon_title"),
		LQS.Dialogs.format_weapon_slot_full_prompt(entry),
		{
			{
				text = managers.localization:text("lqs_import_weapon_replace"),
				callback = function()
					ask_replace_slot(entry, on_done)
				end
			},
			{
				text = managers.localization:text("lqs_import_weapon_skip"),
				callback = function()
					on_done({
						action = "skip",
						reason = "slot_full_skipped"
					})
				end
			},
			{
				text = managers.localization:text("lqs_import_weapon_abort"),
				cancel = true,
				callback = function()
					on_done({
						action = "abort"
					})
				end
			}
		}
	)
end

function Import.resolve_weapon_buys(missing_weapons, on_done)
	local plans = {}
	local queue = {}
	for _, entry in ipairs(missing_weapons or {}) do
		queue[#queue + 1] = entry
	end

	local function step(i)
		if i > #queue then
			on_done(plans, false)
			return
		end

		local entry = queue[i]
		resolve_one_missing_weapon(entry, function(plan)
			if plan and plan.action == "abort" then
				on_done(plans, true)
				return
			end

			plans[entry.weapon_key] = plan or {
				action = "skip",
				reason = "unknown"
			}
			step(i + 1)
		end)
	end

	step(1)
end

local function continue_after_weapons(index, payload, skillset_index, missing, weapon_plans, modes)
	modes = modes or {}
	if LQS.relax_requirements() then
		local unlockable = LQS.Blackmarket.filter_unlockable_attachments(missing)
		local unlock_ids = LQS.Blackmarket.part_id_set_from_entries(unlockable)
		local installable = {}
		for _, entry in ipairs(missing or {}) do
			if unlock_ids[entry.part_id] or LQS.Blackmarket.is_part_owned(entry.part_id) then
				installable[#installable + 1] = entry
			end
		end
		Import.apply_to_profile(index, payload, skillset_index, {
			unlock_part_ids = unlock_ids,
			install_part_ids = LQS.Blackmarket.part_id_set_from_entries(installable),
			missing_part_ids = missing_part_id_set(missing),
			weapon_plans = weapon_plans,
			skill_mode = modes.skill_mode,
			perk_mode = modes.perk_mode
		})
		return
	end

	if #missing > 0 then
		Import.ask_unlock_then_install(index, payload, skillset_index, missing, weapon_plans, modes)
	else
		Import.apply_to_profile(index, payload, skillset_index, {
			unlock_part_ids = {},
			install_part_ids = {},
			missing_part_ids = {},
			weapon_plans = weapon_plans,
			skill_mode = modes.skill_mode,
			perk_mode = modes.perk_mode
		})
	end
end

local function ask_perk_then_continue(index, payload, skillset_index, missing_weapons, missing, modes)
	modes = modes or {}

	local function after_modes()
		Import.resolve_weapon_buys(missing_weapons, function(weapon_plans, aborted)
			if aborted then
				LQS.Dialogs.show_message(
					managers.localization:text("lqs_import_title"),
					managers.localization:text("lqs_import_aborted")
				)
				return
			end

			continue_after_weapons(index, payload, skillset_index, missing, weapon_plans, modes)
		end)
	end

	if not LQS.relax_requirements() then
		modes.skill_mode = modes.skill_mode or "points"
		modes.perk_mode = modes.perk_mode or "keep"
		after_modes()
		return
	end

	local deck = payload.specialization and tonumber(payload.specialization.deck) or 0
	local wanted_tier = payload.specialization and tonumber(payload.specialization.tier) or 0
	if deck < 1 then
		modes.perk_mode = "keep"
		after_modes()
		return
	end

	local local_tier = LQS.Blackmarket.read_perk_tier(deck)
	local need = LQS.Blackmarket.perk_points_needed(deck, wanted_tier)
	local have = managers.skilltree and math.floor(managers.skilltree:specialization_points() or 0) or 0

	LQS.Dialogs.show_buttons(
		managers.localization:text("lqs_import_perk_title"),
		managers.localization:text("lqs_import_perk_prompt", {
			wanted = tostring(wanted_tier),
			local_tier = tostring(local_tier),
			need = tostring(need),
			have = tostring(have)
		}),
		{
			{
				text = managers.localization:text("lqs_import_perk_keep"),
				callback = function()
					modes.perk_mode = "keep"
					after_modes()
				end
			},
			{
				text = managers.localization:text("lqs_import_perk_fill"),
				callback = function()
					modes.perk_mode = "fill"
					after_modes()
				end
			},
			{
				text = managers.localization:text("lqs_cancel"),
				cancel = true,
				callback = function()
					LQS.Dialogs.show_message(
						managers.localization:text("lqs_import_title"),
						managers.localization:text("lqs_import_aborted")
					)
				end
			}
		}
	)
end

local function ask_skills_then_continue(index, payload, skillset_index, missing_weapons, missing)
	local modes = {}

	if not LQS.relax_requirements() then
		ask_perk_then_continue(index, payload, skillset_index, missing_weapons, missing, modes)
		return
	end

	local need = LQS.Blackmarket.skill_points_needed(payload)
	local have = LQS.Blackmarket.skill_points_for_switch(skillset_index)
	if need <= 0 then
		modes.skill_mode = "points"
		ask_perk_then_continue(index, payload, skillset_index, missing_weapons, missing, modes)
		return
	end

	LQS.Dialogs.show_buttons(
		managers.localization:text("lqs_import_skills_title"),
		managers.localization:text("lqs_import_skills_prompt", {
			need = tostring(need),
			have = tostring(have)
		}),
		{
			{
				text = managers.localization:text("lqs_import_skills_points"),
				callback = function()
					modes.skill_mode = "points"
					ask_perk_then_continue(index, payload, skillset_index, missing_weapons, missing, modes)
				end
			},
			{
				text = managers.localization:text("lqs_import_skills_force"),
				callback = function()
					modes.skill_mode = "force"
					ask_perk_then_continue(index, payload, skillset_index, missing_weapons, missing, modes)
				end
			},
			{
				text = managers.localization:text("lqs_cancel"),
				cancel = true,
				callback = function()
					LQS.Dialogs.show_message(
						managers.localization:text("lqs_import_title"),
						managers.localization:text("lqs_import_aborted")
					)
				end
			}
		}
	)
end

function Import.confirm_and_apply(index, payload, skillset_index)
	local missing_weapons = LQS.Blackmarket.collect_missing_weapons(payload)
	local missing = LQS.Blackmarket.collect_missing_attachments(payload)
	local customs = LQS.Blackmarket.scan_payload_customs(payload)
	local confirm_key = LQS.relax_requirements() and "lqs_import_overwrite_confirm_relax" or "lqs_import_overwrite_confirm"
	local confirm_text = managers.localization:text(confirm_key, {
		name = LQS.Dialogs.profile_label(index),
		skillset = LQS.Dialogs.skillset_label(skillset_index)
	})

	local customs_preview = LQS.Dialogs.format_customs_preview(customs)
	if customs_preview then
		confirm_text = confirm_text .. "\n\n" .. customs_preview
	end

	confirm_text = confirm_text
		.. "\n\n"
		.. LQS.Dialogs.format_missing_weapons_preview(missing_weapons)
		.. "\n\n"
		.. LQS.Dialogs.format_missing_attachments_preview(missing)

	if LQS.relax_requirements() then
		confirm_text = confirm_text .. "\n\n" .. managers.localization:text("lqs_import_relax_preview_note")
	end

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_title"),
		confirm_text,
		function()
			ask_skills_then_continue(index, payload, skillset_index, missing_weapons, missing)
		end,
		nil,
		managers.localization:text("lqs_import_overwrite_yes"),
		managers.localization:text("lqs_cancel")
	)
end

function Import.start()
	local title = managers.localization:text("lqs_import_title")

	LQS.Errors.guard(title, function()
		if not managers.multi_profile then
			LQS.Errors.show(title, "no_multi_profile")
			return
		end

		if not managers.blackmarket then
			LQS.Errors.show(title, "not_ready")
			return
		end

		local payload, err_or_code = Import.decode_clipboard()
		if not payload then
			LQS.Errors.show(title, err_or_code or "bad_code", {
				error = tostring(err_or_code)
			})
			return
		end

		LQS.Dialogs.show_profile_picker(
			title,
			managers.localization:text("lqs_import_pick_profile"),
			function(index)
				LQS.Dialogs.show_skillset_picker(
					title,
					managers.localization:text("lqs_import_pick_skillset"),
					function(skillset_index)
						LQS.Errors.guard(title, function()
							Import.confirm_and_apply(index, payload, skillset_index)
						end)
					end
				)
			end
		)
	end)
end
