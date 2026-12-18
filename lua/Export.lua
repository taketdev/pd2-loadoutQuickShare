-- Loadout export
LQS = LQS or {}
LQS.Export = LQS.Export or {}

local Export = LQS.Export

function Export.export_profile(index)
	local title = managers.localization:text("lqs_export_title")
	local payload, read_err = LQS.Blackmarket.payload_from_profile(index)
	if not payload then
		LQS.Errors.show(title, read_err or "missing_profile")
		return false
	end

	local code, encode_err = LQS.Codec.encode(payload)
	if not code then
		LQS.Errors.show(title, "encode_failed:" .. tostring(encode_err or "unknown"))
		return false
	end

	local ok_clip, clip_err = pcall(function()
		Application:set_clipboard(code)
	end)
	if not ok_clip then
		LQS.Errors.show(title, "clipboard_failed", {
			error = tostring(clip_err)
		})
		return false
	end

	LQS:log("Exported profile " .. tostring(index) .. ", code length=" .. tostring(#code))

	LQS.Dialogs.show_message(
		title,
		managers.localization:text("lqs_export_success", {
			name = LQS.Dialogs.profile_label(index),
			length = tostring(#code)
		})
	)

	return true
end

function Export.start()
	local title = managers.localization:text("lqs_export_title")

	LQS.Errors.guard(title, function()
		if not managers.multi_profile then
			LQS.Errors.show(title, "no_multi_profile")
			return
		end

		if not managers.blackmarket then
			LQS.Errors.show(title, "not_ready")
			return
		end

		LQS.Dialogs.show_profile_picker(
			title,
			managers.localization:text("lqs_export_pick_profile"),
			function(index)
				LQS.Errors.guard(title, function()
					Export.export_profile(index)
				end)
			end
		)
	end)
end
