-- Central user-facing error / status messages
LQS = LQS or {}
LQS.Errors = LQS.Errors or {}

local Errors = LQS.Errors

local CODE_LOC = {
	empty_clipboard = "lqs_error_empty_clipboard",
	bad_prefix = "lqs_error_bad_prefix",
	bad_code = "lqs_error_bad_code",
	bad_base64 = "lqs_error_bad_code",
	truncated = "lqs_error_truncated",
	unsupported_version = "lqs_error_unsupported_version",
	bad_payload = "lqs_error_bad_payload",
	no_managers = "lqs_error_not_ready",
	no_multi_profile = "lqs_error_no_multi_profile",
	not_ready = "lqs_error_not_ready",
	missing_profile = "lqs_error_missing_profile",
	clipboard_failed = "lqs_error_clipboard_failed",
	unexpected = "lqs_error_unexpected",
	encode_failed = "lqs_error_encode_failed",
	decode_failed = "lqs_error_decode_failed",
	bad_plan = "lqs_error_bad_plan"
}

function Errors.message(code, detail)
	code = tostring(code or "unexpected")
	detail = detail or {}

	local prefix, rest = string.match(code, "^([^:]+):(.+)$")
	if prefix and CODE_LOC[prefix] then
		return managers.localization:text(CODE_LOC[prefix], {
			error = tostring(rest)
		})
	end

	local loc_key = CODE_LOC[code]
	if loc_key then
		return managers.localization:text(loc_key, {
			error = tostring(detail.error or code),
			detail = tostring(detail.detail or detail.error or "")
		})
	end

	if LQS.Dialogs and LQS.Dialogs.format_reason then
		local reason_key = "lqs_reason_" .. code
		if managers.localization and managers.localization.exists and managers.localization:exists(reason_key) then
			return LQS.Dialogs.format_reason(code, detail)
		end
	end

	return managers.localization:text("lqs_error_generic", {
		error = code
	})
end

function Errors.show(title, code, detail)
	LQS:log("Error: " .. tostring(code) .. (detail and detail.error and (" / " .. tostring(detail.error)) or ""))
	if LQS.Dialogs and LQS.Dialogs.show_message then
		LQS.Dialogs.show_message(title, Errors.message(code, detail))
	end
end

-- Run fn(); on Lua error show a dialog and return nil, "unexpected"
function Errors.guard(title, fn)
	local ok, a, b = pcall(fn)
	if not ok then
		LQS:log("Unexpected: " .. tostring(a))
		Errors.show(title, "unexpected", {
			error = tostring(a)
		})
		return nil, "unexpected"
	end

	return a, b
end
