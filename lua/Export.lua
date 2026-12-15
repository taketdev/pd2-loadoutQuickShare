-- Loadout export
LQS = LQS or {}
LQS.Export = LQS.Export or {}

local Export = LQS.Export

function Export.export_profile(index)
	local payload, read_err = LQS.Blackmarket.payload_from_profile(index)
	if not payload then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_export_title"),
			managers.localization:text("lqs_export_failed", {
				error = tostring(read_err)
			})
		)
		return false
	end

	local code, encode_err = LQS.Codec.encode(payload)
	if not code then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_export_title"),
			managers.localization:text("lqs_export_failed", {
				error = tostring(encode_err)
			})
		)
		return false
	end

	Application:set_clipboard(code)
	LQS:log("Exported profile " .. tostring(index) .. ", code length=" .. tostring(#code))

	LQS.Dialogs.show_message(
		managers.localization:text("lqs_export_title"),
		managers.localization:text("lqs_export_success", {
			name = LQS.Dialogs.profile_label(index),
			length = tostring(#code)
		})
	)

	return true
end

function Export.start()
	if not managers.multi_profile then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_export_title"),
			managers.localization:text("lqs_error_no_multi_profile")
		)
		return
	end

	if not managers.blackmarket then
		LQS.Dialogs.show_message(
			managers.localization:text("lqs_export_title"),
			managers.localization:text("lqs_error_not_ready")
		)
		return
	end

	LQS.Dialogs.show_profile_picker(
		managers.localization:text("lqs_export_title"),
		managers.localization:text("lqs_export_pick_profile"),
		function(index)
			Export.export_profile(index)
		end
	)
end
