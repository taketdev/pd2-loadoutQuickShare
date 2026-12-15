-- Shared dialog helpers
LQS = LQS or {}
LQS.Dialogs = LQS.Dialogs or {}

local Dialogs = LQS.Dialogs

function Dialogs.profile_label(index)
	local current = managers.multi_profile and managers.multi_profile:current_profile_index()
	local name = nil

	if managers.multi_profile.profile_name then
		name = managers.multi_profile:profile_name(index)
	else
		local profile = managers.multi_profile:profile(index)
		name = profile and profile.name
	end

	name = name or managers.localization:text("lqs_profile_fallback", {
		index = tostring(index)
	})

	if index == current then
		return managers.localization:text("lqs_profile_current_mark", {
			name = name
		})
	end

	return name
end

function Dialogs.show_message(title, text)
	if QuickMenu then
		QuickMenu:new(title, text, {
			{
				text = managers.localization:text("lqs_ok"),
				is_cancel_button = true
			}
		}, true)
		return
	end

	if managers.system_menu then
		managers.system_menu:show({
			title = title,
			text = text,
			button_list = {
				{
					text = managers.localization:text("lqs_ok"),
					cancel_button = true
				}
			}
		})
	end
end

function Dialogs.confirm(title, text, on_yes)
	if QuickMenu then
		QuickMenu:new(title, text, {
			{
				text = managers.localization:text("lqs_confirm_yes"),
				callback = function()
					if on_yes then
						on_yes()
					end
				end
			},
			{
				text = managers.localization:text("lqs_confirm_no"),
				is_cancel_button = true
			}
		}, true)
		return
	end

	if managers.system_menu then
		managers.system_menu:show({
			title = title,
			text = text,
			button_list = {
				{
					text = managers.localization:text("lqs_confirm_yes"),
					callback_func = function()
						if on_yes then
							on_yes()
						end
					end
				},
				{
					text = managers.localization:text("lqs_confirm_no"),
					cancel_button = true
				}
			}
		})
	end
end

function Dialogs.show_profile_picker(title, text, on_select)
	if not managers.multi_profile then
		Dialogs.show_message(
			title,
			managers.localization:text("lqs_error_no_multi_profile")
		)
		return
	end

	if not managers.system_menu then
		return
	end

	local dialog_id = "lqs_profile_picker"
	if managers.system_menu:is_active_by_id(dialog_id) then
		managers.system_menu:close(dialog_id)
	end

	local dialog_data = {
		title = title,
		text = text,
		button_list = {},
		id = dialog_id
	}

	for i = 1, managers.multi_profile:profile_count() do
		local index = i
		table.insert(dialog_data.button_list, {
			text = Dialogs.profile_label(index),
			callback_func = function()
				if on_select then
					on_select(index)
				end
			end
		})
	end

	table.insert(dialog_data.button_list, {
		text = managers.localization:text("lqs_cancel"),
		cancel_button = true
	})

	managers.system_menu:show_buttons(dialog_data)
end

function Dialogs.format_import_summary(summary)
	summary = summary or {}
	local lines = {}

	lines[#lines + 1] = managers.localization:text("lqs_import_summary_applied", {
		count = tostring(#(summary.applied or {}))
	})

	if summary.applied and #summary.applied > 0 then
		lines[#lines + 1] = table.concat(summary.applied, ", ")
	end

	lines[#lines + 1] = ""
	lines[#lines + 1] = managers.localization:text("lqs_import_summary_skipped", {
		count = tostring(#(summary.skipped or {}))
	})

	if summary.skipped and #summary.skipped > 0 then
		for _, entry in ipairs(summary.skipped) do
			lines[#lines + 1] = tostring(entry.key) .. " (" .. tostring(entry.reason) .. ")"
		end
	end

	if summary.notes and #summary.notes > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_notes")
		for _, note in ipairs(summary.notes) do
			lines[#lines + 1] = "- " .. tostring(note)
		end
	end

	return table.concat(lines, "\n")
end
