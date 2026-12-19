if not LQS then
	dofile(ModPath .. "lua/LQS.lua")
end

LQS.path = ModPath

dofile(LQS.path .. "lua/Catalog.lua")
dofile(LQS.path .. "lua/Codec.lua")
dofile(LQS.path .. "lua/Blackmarket.lua")
dofile(LQS.path .. "lua/Dialogs.lua")
dofile(LQS.path .. "lua/Errors.lua")
dofile(LQS.path .. "lua/Export.lua")
dofile(LQS.path .. "lua/Import.lua")

Hooks:Add("LocalizationManagerPostInit", "LQS_Localization", function(loc)
	local loc_path = LQS.path .. "loc/"
	loc:load_localization_file(loc_path .. "english.txt")

	local language_key = SystemInfo:language():key()
	for _, filename in ipairs(file.GetFiles(loc_path) or {}) do
		local name = filename:match("^(.*)%.txt$")
		if name and name ~= "english" and Idstring(name):key() == language_key then
			loc:load_localization_file(loc_path .. filename)
			break
		end
	end
end)

Hooks:Add("MenuManagerInitialize", "LQS_MenuInit", function(menu_manager)
	MenuCallbackHandler.LQS_Save = function(this, item)
		LQS:Save()
	end

	MenuCallbackHandler.LQS_ToggleRelax = function(this, item)
		LQS.settings.relax_requirements = item:value() == "on"
		LQS:Save()
	end

	MenuCallbackHandler.LQS_KeybindExport = function()
		LQS.Export.start()
	end

	MenuCallbackHandler.LQS_KeybindImport = function()
		LQS.Import.start()
	end

	MenuCallbackHandler.LQS_ButtonExport = function(this, item)
		LQS.Export.start()
	end

	MenuCallbackHandler.LQS_ButtonImport = function(this, item)
		LQS.Import.start()
	end

	MenuCallbackHandler.LQS_ButtonCodecTest = function(this, item)
		LQS.Codec.run_roundtrip_dialog()
	end

	LQS:Load()
	if LQS.settings.relax_requirements == nil then
		LQS.settings.relax_requirements = false
	end
	MenuHelper:LoadFromJsonFile(LQS.path .. "menu/options.json", LQS, LQS.settings)
	LQS:log("v" .. LQS.version .. " loaded")
end)
