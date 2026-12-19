_G.LQS = _G.LQS or {}

LQS.path = LQS.path or ModPath
LQS.save_path = SavePath .. "loadout_quick_share.json"
LQS.version = "0.9.3"
LQS.settings = LQS.settings or {}

function LQS.relax_requirements()
	return LQS.settings and LQS.settings.relax_requirements == true
end

function LQS:log(message)
	log("[LoadoutQuickShare] " .. tostring(message))
end

function LQS:notify(title_id, text_id)
	if not QuickMenu then
		self:log(managers.localization:text(text_id))
		return
	end

	QuickMenu:new(
		managers.localization:text(title_id),
		managers.localization:text(text_id),
		{
			{
				text = managers.localization:text("lqs_ok"),
				is_cancel_button = true
			}
		},
		true
	)
end

function LQS:Save()
	local file = io.open(self.save_path, "w+")
	if not file then
		return
	end

	file:write(json.encode(self.settings))
	file:close()
end

function LQS:Load()
	local file = io.open(self.save_path, "r")
	if not file then
		return
	end

	local raw = file:read("*all")
	file:close()

	local data = json.decode(raw)
	if type(data) == "table" then
		for key, value in pairs(data) do
			self.settings[key] = value
		end
	end

	if self.settings.relax_requirements == nil then
		self.settings.relax_requirements = false
	end
end
