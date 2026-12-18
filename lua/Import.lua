-- Loadout import (equipment + skills + optional CC unlock / cash attach)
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
	local set = {}
	for _, entry in ipairs(missing or {}) do
		if entry.part_id then
			set[entry.part_id] = true
		end
	end
	return set
end

function Import.apply_to_profile(index, payload, skillset_index, flags)
	flags = flags or {}
	local summary, err = LQS.Blackmarket.apply_payload_to_profile(index, payload, {
		skillset_index = skillset_index,
		unlock_missing = flags.unlock_missing == true,
		install_missing = flags.install_missing == true,
		missing_part_ids = flags.missing_part_ids or {}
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
			.. " unlock="
			.. tostring(flags.unlock_missing == true)
			.. " install="
			.. tostring(flags.install_missing == true)
	)
	LQS.Dialogs.show_message(
		managers.localization:text("lqs_import_title"),
		managers.localization:text("lqs_import_success_header", {
			name = LQS.Dialogs.profile_label(index)
		}) .. "\n\n" .. LQS.Dialogs.format_import_summary(summary)
	)

	return true
end

function Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_missing)
	local part_ids = missing_part_id_set(missing)
	local installable = {}

	-- After optional CC unlock, only parts that are / will be owned can be attached for cash.
	for _, entry in ipairs(missing or {}) do
		local will_own = unlock_missing and entry.can_unlock_cc
		local already = LQS.Blackmarket.is_part_owned(entry.part_id)
		if will_own or already then
			installable[#installable + 1] = entry
		end
	end

	local function apply_flags(install_missing)
		Import.apply_to_profile(index, payload, skillset_index, {
			unlock_missing = unlock_missing == true,
			install_missing = install_missing == true,
			missing_part_ids = part_ids
		})
	end

	if #installable == 0 then
		apply_flags(false)
		return
	end

	local total_cash = LQS.Blackmarket.missing_attachments_total_cash(installable)
	local cash = LQS.Blackmarket.cash_total()

	-- v0.7.2 will ask partial vs nothing; for now skip cash attach if total unaffordable.
	if cash < total_cash then
		apply_flags(false)
		return
	end

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_install_title"),
		LQS.Dialogs.format_install_attachments_prompt(installable),
		function()
			apply_flags(true)
		end,
		function()
			apply_flags(false)
		end
	)
end

function Import.ask_unlock_then_install(index, payload, skillset_index, missing)
	local unlockable = LQS.Blackmarket.filter_unlockable_attachments(missing)

	local function continue_with(unlock_missing)
		Import.ask_install_then_apply(index, payload, skillset_index, missing, unlock_missing)
	end

	if #unlockable == 0 then
		-- Nothing purchasable with CC (DLC / unlockable-only / etc.) → still offer cash attach if somehow owned.
		continue_with(false)
		return
	end

	local total_cc = LQS.Blackmarket.missing_attachments_total_cc(unlockable)
	local coins = LQS.Blackmarket.coins_total()

	-- v0.7.2 will ask partial vs nothing; for now skip CC unlock if total unaffordable.
	if coins < total_cc then
		continue_with(false)
		return
	end

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_unlock_title"),
		LQS.Dialogs.format_unlock_attachments_prompt(unlockable),
		function()
			continue_with(true)
		end,
		function()
			continue_with(false)
		end
	)
end

function Import.confirm_and_apply(index, payload, skillset_index)
	local missing = LQS.Blackmarket.collect_missing_attachments(payload)
	local confirm_text = managers.localization:text("lqs_import_overwrite_confirm", {
		name = LQS.Dialogs.profile_label(index),
		skillset = LQS.Dialogs.skillset_label(skillset_index)
	})

	confirm_text = confirm_text .. "\n\n" .. LQS.Dialogs.format_missing_attachments_preview(missing)

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_title"),
		confirm_text,
		function()
			if #missing > 0 then
				Import.ask_unlock_then_install(index, payload, skillset_index, missing)
			else
				Import.apply_to_profile(index, payload, skillset_index, {
					unlock_missing = false,
					install_missing = false,
					missing_part_ids = {}
				})
			end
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
