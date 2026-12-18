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
	local unlock_part_ids = flags.unlock_part_ids or {}
	local install_part_ids = flags.install_part_ids or {}
	local weapon_plans = flags.weapon_plans or {}

	local summary, err = LQS.Blackmarket.apply_payload_to_profile(index, payload, {
		skillset_index = skillset_index,
		unlock_part_ids = unlock_part_ids,
		install_part_ids = install_part_ids,
		missing_part_ids = flags.missing_part_ids or {},
		weapon_plans = weapon_plans
	})
	if not summary then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_import_title"),
			managers.localization:text("lqs_import_failed", {
				error = tostring(err)
			})
		)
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
		managers.localization:text("lqs_import_title"),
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

function Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_part_ids, weapon_plans)
	unlock_part_ids = unlock_part_ids or {}
	weapon_plans = weapon_plans or {}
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
			weapon_plans = weapon_plans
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
			end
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

function Import.ask_unlock_then_install(index, payload, skillset_index, missing, weapon_plans)
	local unlockable = LQS.Blackmarket.filter_unlockable_attachments(missing)

	local function continue_with(unlock_part_ids)
		Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_part_ids or {}, weapon_plans)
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
			end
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
		end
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

	local buttons = {}
	for _, slot_info in ipairs(replaceable) do
		local info = slot_info
		buttons[#buttons + 1] = {
			text = managers.localization:text("lqs_import_replace_slot_button", {
				slot = tostring(info.slot),
				name = tostring(info.name)
			}),
			callback = function()
				offer_buy_weapon(entry, info.slot, false, info.slot, on_done)
			end
		}
	end

	buttons[#buttons + 1] = {
		text = managers.localization:text("lqs_import_weapon_skip"),
		cancel = true,
		callback = function()
			on_done({
				action = "skip",
				reason = "declined_replace"
			})
		end
	}

	LQS.Dialogs.show_buttons(
		managers.localization:text("lqs_import_replace_slot_title"),
		managers.localization:text("lqs_import_replace_slot_prompt", {
			weapon = tostring(entry.weapon_key),
			name = tostring(entry.name or entry.weapon_id)
		}),
		buttons
	)
end

local function resolve_one_missing_weapon(entry, on_done)
	if not entry.buyable then
		on_done({
			action = "skip",
			reason = entry.reason or "locked"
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

function Import.confirm_and_apply(index, payload, skillset_index)
	local missing_weapons = LQS.Blackmarket.collect_missing_weapons(payload)
	local missing = LQS.Blackmarket.collect_missing_attachments(payload)
	local confirm_text = managers.localization:text("lqs_import_overwrite_confirm", {
		name = LQS.Dialogs.profile_label(index),
		skillset = LQS.Dialogs.skillset_label(skillset_index)
	})

	confirm_text = confirm_text
		.. "\n\n"
		.. LQS.Dialogs.format_missing_weapons_preview(missing_weapons)
		.. "\n\n"
		.. LQS.Dialogs.format_missing_attachments_preview(missing)

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_title"),
		confirm_text,
		function()
			Import.resolve_weapon_buys(missing_weapons, function(weapon_plans, aborted)
				if aborted then
					LQS.Dialogs.show_message(
						managers.localization:text("lqs_import_title"),
						managers.localization:text("lqs_import_aborted")
					)
					return
				end

				if #missing > 0 then
					Import.ask_unlock_then_install(index, payload, skillset_index, missing, weapon_plans)
				else
					Import.apply_to_profile(index, payload, skillset_index, {
						unlock_part_ids = {},
						install_part_ids = {},
						missing_part_ids = {},
						weapon_plans = weapon_plans
					})
				end
			end)
		end
	)
end

function Import.start()
	if not managers.multi_profile then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_import_title"),
			managers.localization:text("lqs_error_no_multi_profile")
		)
		return
	end

	if not managers.blackmarket then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_import_title"),
			managers.localization:text("lqs_error_not_ready")
		)
		return
	end

	local payload, err_or_code = Import.decode_clipboard()
	if not payload then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_import_title"),
			managers.localization:text("lqs_import_bad_clipboard", {
				error = tostring(err_or_code)
			})
		)
		return
	end

	LQS.Dialogs.show_profile_picker(
		managers.localization:text("lqs_import_title"),
		managers.localization:text("lqs_import_pick_profile"),
		function(index)
			LQS.Dialogs.show_skillset_picker(
				managers.localization:text("lqs_import_title"),
				managers.localization:text("lqs_import_pick_skillset"),
				function(skillset_index)
					Import.confirm_and_apply(index, payload, skillset_index)
				end
			)
		end
	)
end
