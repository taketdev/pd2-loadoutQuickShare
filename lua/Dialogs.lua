-- Shared dialog helpers
LQS = LQS or {}
LQS.Dialogs = LQS.Dialogs or {}

local Dialogs = LQS.Dialogs
local PICKER_PAGE_SIZE = 10
local PREVIEW_LIST_LIMIT = 8

local function loc_or(key, fallback)
	if managers.localization and managers.localization.exists and managers.localization:exists(key) then
		return managers.localization:text(key)
	end
	return fallback
end

function Dialogs.item_label(key)
	key = tostring(key or "?")
	return loc_or("lqs_item_" .. key, key)
end

function Dialogs.slot_label(weapon_key)
	if weapon_key == "secondary" then
		return managers.localization:text("lqs_item_secondary")
	end
	if weapon_key == "primary" then
		return managers.localization:text("lqs_item_primary")
	end
	return Dialogs.item_label(weapon_key)
end

local function append_capped_lines(lines, items, formatter)
	items = items or {}
	local limit = math.min(#items, PREVIEW_LIST_LIMIT)
	for i = 1, limit do
		lines[#lines + 1] = formatter(items[i])
	end
	if #items > PREVIEW_LIST_LIMIT then
		lines[#lines + 1] = managers.localization:text("lqs_list_more", {
			count = tostring(#items - PREVIEW_LIST_LIMIT)
		})
	end
end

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

function Dialogs.show_buttons(title, text, buttons)
	buttons = buttons or {}

	if QuickMenu then
		local items = {}
		for _, btn in ipairs(buttons) do
			items[#items + 1] = {
				text = btn.text,
				is_cancel_button = btn.cancel == true,
				callback = btn.callback
			}
		end
		QuickMenu:new(title, text, items, true)
		return
	end

	if managers.system_menu then
		local button_list = {}
		for _, btn in ipairs(buttons) do
			button_list[#button_list + 1] = {
				text = btn.text,
				cancel_button = btn.cancel == true,
				callback_func = btn.callback
			}
		end
		managers.system_menu:show({
			title = title,
			text = text,
			button_list = button_list
		})
	end
end

function Dialogs.confirm(title, text, on_yes, on_no, yes_text, no_text)
	local function run_no()
		if on_no then
			on_no()
		end
	end

	yes_text = yes_text or managers.localization:text("lqs_confirm_yes")
	no_text = no_text or managers.localization:text("lqs_confirm_no")

	if QuickMenu then
		QuickMenu:new(title, text, {
			{
				text = yes_text,
				callback = function()
					if on_yes then
						on_yes()
					end
				end
			},
			{
				text = no_text,
				is_cancel_button = true,
				callback = run_no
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
					text = yes_text,
					callback_func = function()
						if on_yes then
							on_yes()
						end
					end
				},
				{
					text = no_text,
					cancel_button = true,
					callback_func = run_no
				}
			}
		})
	end
end

function Dialogs.skillset_label(index)
	local skt = managers.skilltree
	local name = skt and skt.get_skill_switch_name and skt:get_skill_switch_name(index) or tostring(index)
	local current = skt and skt.get_selected_skill_switch and skt:get_selected_skill_switch()
	local switch_data = skt and skt._global and skt._global.skill_switches and skt._global.skill_switches[index]
	local locked = switch_data and not switch_data.unlocked

	if locked then
		return managers.localization:text("lqs_skillset_locked_mark", {
			name = name
		})
	end

	if index == current then
		return managers.localization:text("lqs_skillset_current_mark", {
			name = name
		})
	end

	return name
end

-- Vanilla button dialogs do not support mouse-wheel scroll; paginate long lists instead.
function Dialogs.show_paged_picker(title, text, entries, dialog_id, page, on_select)
	if not managers.system_menu then
		return
	end

	entries = entries or {}
	page = math.max(1, tonumber(page) or 1)
	local page_size = PICKER_PAGE_SIZE
	local total_pages = math.max(1, math.ceil(#entries / page_size))
	if page > total_pages then
		page = total_pages
	end

	if managers.system_menu:is_active_by_id(dialog_id) then
		managers.system_menu:close(dialog_id)
	end

	local from = (page - 1) * page_size + 1
	local to = math.min(#entries, page * page_size)
	local page_text = text
	if total_pages > 1 then
		page_text = text
			.. "\n\n"
			.. managers.localization:text("lqs_picker_page", {
				page = tostring(page),
				pages = tostring(total_pages)
			})
	end

	local dialog_data = {
		title = title,
		text = page_text,
		button_list = {},
		id = dialog_id
	}

	for i = from, to do
		local entry = entries[i]
		table.insert(dialog_data.button_list, {
			text = entry.text,
			callback_func = function()
				if on_select then
					on_select(entry.value)
				end
			end
		})
	end

	if page > 1 then
		table.insert(dialog_data.button_list, {
			text = managers.localization:text("lqs_picker_prev"),
			callback_func = function()
				Dialogs.show_paged_picker(title, text, entries, dialog_id, page - 1, on_select)
			end
		})
	end

	if page < total_pages then
		table.insert(dialog_data.button_list, {
			text = managers.localization:text("lqs_picker_next"),
			callback_func = function()
				Dialogs.show_paged_picker(title, text, entries, dialog_id, page + 1, on_select)
			end
		})
	end

	table.insert(dialog_data.button_list, {
		text = managers.localization:text("lqs_cancel"),
		cancel_button = true
	})

	managers.system_menu:show_buttons(dialog_data)
end

function Dialogs.show_skillset_picker(title, text, on_select)
	if not managers.skilltree or not managers.skilltree._global or not managers.skilltree._global.skill_switches then
		Dialogs.show_message(title, managers.localization:text("lqs_error_no_skillsets"))
		return
	end

	local entries = {}
	for i = 1, #managers.skilltree._global.skill_switches do
		local switch_data = managers.skilltree._global.skill_switches[i]
		if switch_data and switch_data.unlocked then
			entries[#entries + 1] = {
				text = Dialogs.skillset_label(i),
				value = i
			}
		end
	end

	if #entries == 0 then
		Dialogs.show_message(title, managers.localization:text("lqs_error_no_skillsets"))
		return
	end

	Dialogs.show_paged_picker(title, text, entries, "lqs_skillset_picker", 1, on_select)
end

function Dialogs.show_profile_picker(title, text, on_select)
	if not managers.multi_profile then
		Dialogs.show_message(
			title,
			managers.localization:text("lqs_error_no_multi_profile")
		)
		return
	end

	local entries = {}
	for i = 1, managers.multi_profile:profile_count() do
		entries[#entries + 1] = {
			text = Dialogs.profile_label(i),
			value = i
		}
	end

	Dialogs.show_paged_picker(title, text, entries, "lqs_profile_picker", 1, on_select)
end

function Dialogs.format_reason(reason, detail)
	detail = detail or {}
	reason = tostring(reason or "unknown")

	if reason == "dlc_locked" then
		return managers.localization:text("lqs_reason_dlc_locked", {
			dlc = tostring(detail.dlc_name or detail.dlc or "?")
		})
	elseif reason == "level_locked" then
		return managers.localization:text("lqs_reason_level_locked", {
			level = tostring(detail.required_level or "?"),
			player = tostring(detail.player_level or "?")
		})
	elseif reason == "achievement_locked" then
		return managers.localization:text("lqs_reason_achievement_locked")
	elseif reason == "skill_locked" then
		return managers.localization:text("lqs_reason_skill_locked")
	elseif reason == "not_owned" then
		return managers.localization:text("lqs_reason_not_owned")
	elseif reason == "cant_afford_cash" or reason == "cant_afford_cc" then
		return managers.localization:text("lqs_reason_cant_afford")
	elseif reason == "unlockable_only" then
		return managers.localization:text("lqs_reason_unlockable_only")
	elseif reason == "event_locked" then
		return managers.localization:text("lqs_reason_event_locked")
	elseif reason == "locked" then
		return managers.localization:text("lqs_reason_locked")
	elseif reason == "custom_missing" then
		return managers.localization:text("lqs_reason_custom_missing", {
			id = tostring(detail.id or detail.name or "?")
		})
	elseif reason == "custom_present" then
		return managers.localization:text("lqs_reason_custom_present")
	elseif reason == "declined" or reason == "declined_replace" or reason == "slot_full_skipped" then
		return managers.localization:text("lqs_reason_declined")
	end

	local key = "lqs_reason_" .. reason
	if managers.localization and managers.localization.exists and managers.localization:exists(key) then
		return managers.localization:text(key)
	end

	return reason
end

function Dialogs.format_import_summary(summary)
	summary = summary or {}
	local lines = {}

	lines[#lines + 1] = managers.localization:text("lqs_import_summary_applied", {
		count = tostring(#(summary.applied or {}))
	})

	if summary.applied and #summary.applied > 0 then
		local labels = {}
		for _, key in ipairs(summary.applied) do
			labels[#labels + 1] = Dialogs.item_label(key)
		end
		lines[#lines + 1] = table.concat(labels, ", ")
	end

	if summary.skipped and #summary.skipped > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_skipped", {
			count = tostring(#summary.skipped)
		})
		for _, entry in ipairs(summary.skipped) do
			lines[#lines + 1] = Dialogs.item_label(entry.key) .. " — " .. Dialogs.format_reason(entry.reason, entry.detail)
		end
	end

	if summary.bought_weapons and #summary.bought_weapons > 0 then
		lines[#lines + 1] = ""
		local bought_key = LQS.relax_requirements() and "lqs_import_summary_granted_weapons" or "lqs_import_summary_bought_weapons"
		lines[#lines + 1] = managers.localization:text(bought_key, {
			count = tostring(#summary.bought_weapons)
		})
		for _, entry in ipairs(summary.bought_weapons) do
			lines[#lines + 1] = "- [" .. Dialogs.slot_label(entry.weapon_key) .. "] " .. tostring(entry.name or entry.weapon_id)
		end
	end

	if summary.unlocked_attachments and #summary.unlocked_attachments > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_unlocked_attachments", {
			count = tostring(#summary.unlocked_attachments)
		})
		for _, entry in ipairs(summary.unlocked_attachments) do
			lines[#lines + 1] = "- [" .. Dialogs.slot_label(entry.weapon_key) .. "] " .. tostring(entry.name or entry.part_id)
		end
	end

	if summary.bought_attachments and #summary.bought_attachments > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_bought_attachments", {
			count = tostring(#summary.bought_attachments)
		})
		for _, entry in ipairs(summary.bought_attachments) do
			lines[#lines + 1] = "- [" .. Dialogs.slot_label(entry.weapon_key) .. "] " .. tostring(entry.name or entry.part_id)
		end
	end

	if summary.installed_attachments and #summary.installed_attachments > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_installed_attachments", {
			count = tostring(#summary.installed_attachments)
		})
	end

	if summary.missing_attachments and #summary.missing_attachments > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_missing_attachments", {
			count = tostring(#summary.missing_attachments)
		})
		for _, entry in ipairs(summary.missing_attachments) do
			lines[#lines + 1] = managers.localization:text("lqs_import_missing_attachment_costs_line", {
				weapon = Dialogs.slot_label(entry.weapon_key),
				name = tostring(entry.name or entry.part_id),
				cc = LQS.Blackmarket.format_amount(entry.cc_price),
				cash = LQS.Blackmarket.format_amount(entry.cash_price or entry.price)
			})
		end
	end

	if summary.notes and #summary.notes > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = managers.localization:text("lqs_import_summary_notes")
		for _, note in ipairs(summary.notes) do
			local note_key = "lqs_note_" .. tostring(note)
			if managers.localization.exists and managers.localization:exists(note_key) then
				lines[#lines + 1] = "- " .. managers.localization:text(note_key)
			else
				lines[#lines + 1] = "- " .. tostring(note)
			end
		end
	end

	return table.concat(lines, "\n")
end

function Dialogs.format_customs_preview(blocked)
	blocked = blocked or {}
	if #blocked == 0 then
		return nil
	end

	local lines = {
		managers.localization:text("lqs_import_custom_blocked_preview", {
			count = tostring(#blocked)
		})
	}

	append_capped_lines(lines, blocked, function(entry)
		return managers.localization:text("lqs_import_custom_blocked_line", {
			key = Dialogs.item_label(entry.key),
			id = tostring(entry.name or entry.id),
			reason = Dialogs.format_reason(entry.reason, entry)
		})
	end)

	return table.concat(lines, "\n")
end

function Dialogs.format_missing_weapons_preview(missing)
	missing = missing or {}
	if #missing == 0 then
		return managers.localization:text("lqs_import_no_missing_weapons")
	end

	local lines = {
		managers.localization:text("lqs_import_missing_weapons_preview", {
			count = tostring(#missing)
		})
	}

	append_capped_lines(lines, missing, function(entry)
		if entry.buyable then
			local line_key = LQS.relax_requirements() and "lqs_import_missing_weapon_relax_line" or "lqs_import_missing_weapon_line"
			return managers.localization:text(line_key, {
				weapon = Dialogs.slot_label(entry.weapon_key),
				name = tostring(entry.name or entry.weapon_id),
				price = LQS.Blackmarket.format_amount(entry.price)
			})
		end

		return managers.localization:text("lqs_import_missing_weapon_locked_line", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.weapon_id),
			reason = Dialogs.format_reason(entry.reason or "locked", entry.detail)
		})
	end)

	return table.concat(lines, "\n")
end

function Dialogs.format_buy_weapon_prompt(entry, slot_price)
	slot_price = tonumber(slot_price) or 0
	local weapon_price = tonumber(entry.price) or 0
	local total = weapon_price + slot_price
	local cash = LQS.Blackmarket.cash_total()

	if slot_price > 0 then
		return managers.localization:text("lqs_import_buy_weapon_with_slot_prompt", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.weapon_id),
			weapon_price = LQS.Blackmarket.format_amount(weapon_price),
			slot_price = LQS.Blackmarket.format_amount(slot_price),
			total = LQS.Blackmarket.format_amount(total),
			cash = LQS.Blackmarket.format_amount(cash)
		})
	end

	return managers.localization:text("lqs_import_buy_weapon_prompt", {
		weapon = Dialogs.slot_label(entry.weapon_key),
		name = tostring(entry.name or entry.weapon_id),
		price = LQS.Blackmarket.format_amount(weapon_price),
		cash = LQS.Blackmarket.format_amount(cash)
	})
end

function Dialogs.format_weapon_slot_full_prompt(entry)
	local key = LQS.relax_requirements() and "lqs_import_weapon_slot_full_relax_prompt" or "lqs_import_weapon_slot_full_prompt"
	return managers.localization:text(key, {
		weapon = Dialogs.slot_label(entry.weapon_key),
		name = tostring(entry.name or entry.weapon_id),
		price = LQS.Blackmarket.format_amount(entry.price)
	})
end

function Dialogs.format_missing_attachments_preview(missing)
	missing = missing or {}
	if #missing == 0 then
		return managers.localization:text("lqs_import_no_missing_attachments")
	end

	local lines = {
		managers.localization:text("lqs_import_missing_attachments_preview", {
			count = tostring(#missing)
		})
	}

	append_capped_lines(lines, missing, function(entry)
		local suffix = ""
		if entry.can_unlock_cc == false and entry.unlock_reason then
			suffix = " [" .. Dialogs.format_reason(entry.unlock_reason, entry.detail) .. "]"
		end
		local line_key = "lqs_import_missing_attachment_costs_line"
		if LQS.relax_requirements() and entry.can_unlock_cc then
			line_key = "lqs_import_missing_attachment_relax_line"
		end
		return managers.localization:text(line_key, {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.part_id),
			cc = LQS.Blackmarket.format_amount(entry.cc_price),
			cash = LQS.Blackmarket.format_amount(entry.cash_price or entry.price)
		}) .. suffix
	end)

	return table.concat(lines, "\n")
end

function Dialogs.format_unlock_attachments_prompt(missing)
	missing = missing or {}
	local total = LQS.Blackmarket.missing_attachments_total_cc(missing)
	local coins = LQS.Blackmarket.coins_total()
	local lines = {
		managers.localization:text("lqs_import_unlock_attachments_prompt", {
			count = tostring(#missing),
			total = LQS.Blackmarket.format_amount(total),
			coins = LQS.Blackmarket.format_amount(coins)
		})
	}

	for _, entry in ipairs(missing) do
		lines[#lines + 1] = managers.localization:text("lqs_import_missing_attachment_cc_line", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.part_id),
			cc = LQS.Blackmarket.format_amount(entry.cc_price)
		})
	end

	if coins < total then
		lines[#lines + 1] = managers.localization:text("lqs_import_unlock_cant_afford")
	end

	return table.concat(lines, "\n")
end

function Dialogs.format_install_attachments_prompt(missing)
	missing = missing or {}
	local total = LQS.Blackmarket.missing_attachments_total_cash(missing)
	local cash = LQS.Blackmarket.cash_total()
	local lines = {
		managers.localization:text("lqs_import_install_attachments_prompt", {
			count = tostring(#missing),
			total = LQS.Blackmarket.format_amount(total),
			cash = LQS.Blackmarket.format_amount(cash)
		})
	}

	for _, entry in ipairs(missing) do
		lines[#lines + 1] = managers.localization:text("lqs_import_missing_attachment_cash_line", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.part_id),
			cash = LQS.Blackmarket.format_amount(entry.cash_price or entry.price)
		})
	end

	if cash < total then
		lines[#lines + 1] = managers.localization:text("lqs_import_install_cant_afford")
	end

	return table.concat(lines, "\n")
end

function Dialogs.format_partial_unlock_prompt(all_entries, affordable, coins, partial_total)
	local lines = {
		managers.localization:text("lqs_import_partial_unlock_prompt", {
			need = tostring(#(all_entries or {})),
			can = tostring(#(affordable or {})),
			total = LQS.Blackmarket.format_amount(LQS.Blackmarket.missing_attachments_total_cc(all_entries)),
			partial = LQS.Blackmarket.format_amount(partial_total),
			coins = LQS.Blackmarket.format_amount(coins)
		})
	}

	lines[#lines + 1] = managers.localization:text("lqs_import_partial_list_header")
	for _, entry in ipairs(affordable or {}) do
		lines[#lines + 1] = managers.localization:text("lqs_import_missing_attachment_cc_line", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.part_id),
			cc = LQS.Blackmarket.format_amount(entry.cc_price)
		})
	end

	return table.concat(lines, "\n")
end

function Dialogs.format_partial_install_prompt(all_entries, affordable, cash, partial_total)
	local lines = {
		managers.localization:text("lqs_import_partial_install_prompt", {
			need = tostring(#(all_entries or {})),
			can = tostring(#(affordable or {})),
			total = LQS.Blackmarket.format_amount(LQS.Blackmarket.missing_attachments_total_cash(all_entries)),
			partial = LQS.Blackmarket.format_amount(partial_total),
			cash = LQS.Blackmarket.format_amount(cash)
		})
	}

	lines[#lines + 1] = managers.localization:text("lqs_import_partial_list_header")
	for _, entry in ipairs(affordable or {}) do
		lines[#lines + 1] = managers.localization:text("lqs_import_missing_attachment_cash_line", {
			weapon = Dialogs.slot_label(entry.weapon_key),
			name = tostring(entry.name or entry.part_id),
			cash = LQS.Blackmarket.format_amount(entry.cash_price or entry.price)
		})
	end

	return table.concat(lines, "\n")
end
