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

function Dialogs.show_profile_picker(title, text, on_select)
	if not managers.multi_profile then
		Dialogs.show_message(
			managers.localization:text("lqs_export_title"),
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
