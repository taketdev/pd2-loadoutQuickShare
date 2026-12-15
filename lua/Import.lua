-- Loadout import (equipment + skills + optional attachment purchase)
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

function Import.apply_to_profile(index, payload, skillset_index, buy_missing)
	local summary, err = LQS.Blackmarket.apply_payload_to_profile(index, payload, {
		skillset_index = skillset_index,
		buy_missing = buy_missing == true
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

	LQS:log("Imported loadout into profile " .. tostring(index) .. " skillset " .. tostring(skillset_index) .. " buy_missing=" .. tostring(buy_missing))
	LQS.Dialogs.show_message(
		managers.localization:text("lqs_import_title"),
		managers.localization:text("lqs_import_success_header", {
			name = LQS.Dialogs.profile_label(index)
		}) .. "\n\n" .. LQS.Dialogs.format_import_summary(summary)
	)

	return true
end

function Import.ask_buy_then_apply(index, payload, skillset_index, missing)
	local total = LQS.Blackmarket.missing_attachments_total_price(missing)
	local cash = LQS.Blackmarket.cash_total()

	if cash < total then
		-- Not enough cash: import without purchases; summary lists what stayed missing.
		Import.apply_to_profile(index, payload, skillset_index, false)
		return
	end

	LQS.Dialogs.confirm(
		managers.localization:text("lqs_import_buy_title"),
		LQS.Dialogs.format_buy_attachments_prompt(missing),
		function()
			Import.apply_to_profile(index, payload, skillset_index, true)
		end,
		function()
			Import.apply_to_profile(index, payload, skillset_index, false)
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
				Import.ask_buy_then_apply(index, payload, skillset_index, missing)
			else
				Import.apply_to_profile(index, payload, skillset_index, false)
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
