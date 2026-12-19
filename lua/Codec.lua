-- LQS1 share-code codec
-- Format: "LQS1:" + url-safe base64 of a binary payload
-- v2/v3: local string table
-- v4: frozen vanilla catalog + compact leftover strings

LQS = LQS or {}
LQS.Codec = LQS.Codec or {}

local Codec = LQS.Codec

Codec.PREFIX = "LQS1:"
Codec.MIN_FORMAT_VERSION = 2
Codec.FORMAT_VERSION = 4

local FLAG = {
	character = 0,
	skills = 1,
	specialization = 2,
	primary = 3,
	secondary = 4,
	melee = 5,
	grenade = 6,
	armor = 7,
	armor_skin = 8,
	mask = 9,
	deployable = 10,
	secondary_deployable = 11,
	deployable_amounts = 12,
	player_style = 13,
	suit_variation = 14,
	glove_id = 15
}

local ID_EMPTY = 0
local ID_CATALOG = 1
local ID_STRING = 2
local STR_PREFIX_WPN = 1
local WPN_PREFIX = "wpn_fps_"

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

local function bit_set(flags, bit_index)
	return math.floor(flags / (2 ^ bit_index)) % 2 == 1
end

local function bit_or(flags, bit_index)
	if bit_set(flags, bit_index) then
		return flags
	end

	return flags + (2 ^ bit_index)
end

local function to_u8(n)
	n = math.floor(tonumber(n) or 0)
	if n < 0 then
		n = 0
	elseif n > 255 then
		n = 255
	end

	return n
end

local function writer_new()
	return {
		parts = {}
	}
end

local function writer_u8(w, n)
	w.parts[#w.parts + 1] = string.char(to_u8(n))
end

local function writer_u16(w, n)
	n = math.floor(tonumber(n) or 0)
	if n < 0 then
		n = 0
	elseif n > 65535 then
		n = 65535
	end

	writer_u8(w, n % 256)
	writer_u8(w, math.floor(n / 256) % 256)
end

local function writer_bytes(w, s)
	w.parts[#w.parts + 1] = s
end

local function writer_tostring(w)
	return table.concat(w.parts)
end

local function reader_new(data)
	return {
		data = data or "",
		pos = 1
	}
end

local function reader_remaining(r)
	return #r.data - r.pos + 1
end

local function reader_u8(r)
	if r.pos > #r.data then
		return nil, "truncated"
	end

	local b = string.byte(r.data, r.pos)
	r.pos = r.pos + 1

	return b
end

local function reader_u16(r)
	local lo, err = reader_u8(r)
	if not lo then
		return nil, err
	end

	local hi, err2 = reader_u8(r)
	if not hi then
		return nil, err2
	end

	return lo + hi * 256
end

local function reader_bytes(r, len)
	len = math.floor(tonumber(len) or 0)
	if len < 0 or reader_remaining(r) < len then
		return nil, "truncated"
	end

	local s = string.sub(r.data, r.pos, r.pos + len - 1)
	r.pos = r.pos + len

	return s
end

local function b64encode(data)
	local out = {}
	local len = #data
	local i = 1

	while i <= len do
		local a = string.byte(data, i) or 0
		local b = string.byte(data, i + 1)
		local c = string.byte(data, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)

		local c1 = math.floor(n / 262144) % 64
		local c2 = math.floor(n / 4096) % 64
		local c3 = math.floor(n / 64) % 64
		local c4 = n % 64

		out[#out + 1] = string.sub(B64, c1 + 1, c1 + 1)
		out[#out + 1] = string.sub(B64, c2 + 1, c2 + 1)

		if not b then
			break
		end

		out[#out + 1] = string.sub(B64, c3 + 1, c3 + 1)

		if not c then
			break
		end

		out[#out + 1] = string.sub(B64, c4 + 1, c4 + 1)
		i = i + 3
	end

	return table.concat(out)
end

local function b64decode(text)
	local map = {}
	for i = 1, #B64 do
		map[string.sub(B64, i, i)] = i - 1
	end

	text = string.gsub(text or "", "[^%w%-%_]", "")
	local out = {}
	local buf = 0
	local bits = 0

	for i = 1, #text do
		local ch = string.sub(text, i, i)
		local val = map[ch]
		if not val then
			return nil, "bad_base64"
		end

		buf = buf * 64 + val
		bits = bits + 6

		if bits >= 8 then
			bits = bits - 8
			local byte = math.floor(buf / (2 ^ bits)) % 256
			out[#out + 1] = string.char(byte)
			buf = buf % (2 ^ bits)
		end
	end

	return table.concat(out)
end

local function string_table_new()
	return {
		list = {},
		index = {}
	}
end

local function string_table_add(st, value)
	if value == nil or value == "" then
		return 0
	end

	value = tostring(value)
	local existing = st.index[value]
	if existing then
		return existing
	end

	local idx = #st.list + 1
	st.list[idx] = value
	st.index[value] = idx

	return idx
end

local function write_string_table(w, st)
	writer_u16(w, #st.list)

	for i = 1, #st.list do
		local s = st.list[i]
		writer_u8(w, #s)
		writer_bytes(w, s)
	end
end

local function read_string_table(r)
	local count, err = reader_u16(r)
	if not count then
		return nil, err
	end

	local list = {}
	for i = 1, count do
		local len, err_len = reader_u8(r)
		if not len then
			return nil, err_len
		end

		local s, err_s = reader_bytes(r, len)
		if not s then
			return nil, err_s
		end

		list[i] = s
	end

	return list
end

local function write_str_index(w, st, value)
	writer_u16(w, string_table_add(st, value))
end

local function read_str_index(r, list)
	local idx, err = reader_u16(r)
	if not idx then
		return nil, err
	end

	if idx == 0 then
		return nil
	end

	return list[idx]
end

local function catalog_id(value)
	if not value or not LQS.Catalog or not LQS.Catalog.id_of then
		return nil
	end

	return LQS.Catalog.id_of(value)
end

local function catalog_name(id)
	if not LQS.Catalog or not LQS.Catalog.name_of then
		return nil
	end

	return LQS.Catalog.name_of(id)
end

local function write_v4_string_table(w, st)
	writer_u8(w, #st.list)

	for i = 1, #st.list do
		local s = st.list[i]
		local flags = 0
		local stored = s

		if string.sub(s, 1, #WPN_PREFIX) == WPN_PREFIX and #s > #WPN_PREFIX then
			flags = STR_PREFIX_WPN
			stored = string.sub(s, #WPN_PREFIX + 1)
		end

		writer_u8(w, flags)
		writer_u8(w, #stored)
		writer_bytes(w, stored)
	end
end

local function read_v4_string_table(r)
	local count, err = reader_u8(r)
	if not count then
		return nil, err
	end

	local list = {}
	for i = 1, count do
		local flags, err_f = reader_u8(r)
		if not flags then
			return nil, err_f
		end

		local len, err_len = reader_u8(r)
		if not len then
			return nil, err_len
		end

		local s, err_s = reader_bytes(r, len)
		if not s then
			return nil, err_s
		end

		if bit_set(flags, 0) then
			s = WPN_PREFIX .. s
		end

		list[i] = s
	end

	return list
end

local function write_v4_id(w, st, value)
	if value == nil or value == "" then
		writer_u8(w, ID_EMPTY)
		return true
	end

	value = tostring(value)
	local cat = catalog_id(value)
	if cat then
		writer_u8(w, ID_CATALOG)
		writer_u16(w, cat)
		return true
	end

	local idx = string_table_add(st, value)
	if idx > 255 then
		return false, "too_many_custom_ids"
	end

	writer_u8(w, ID_STRING)
	writer_u8(w, idx)
	return true
end

local function read_v4_id(r, list)
	local kind, err = reader_u8(r)
	if not kind then
		return nil, err
	end

	if kind == ID_EMPTY then
		return nil
	end

	if kind == ID_CATALOG then
		local cat, err_c = reader_u16(r)
		if not cat then
			return nil, err_c
		end

		local name = catalog_name(cat)
		if not name then
			return nil, "bad_catalog_id"
		end

		return name
	end

	if kind == ID_STRING then
		local idx, err_i = reader_u8(r)
		if not idx then
			return nil, err_i
		end

		if idx == 0 then
			return nil
		end

		local value = list[idx]
		if not value then
			return nil, "bad_string_index"
		end

		return value
	end

	return nil, "bad_id_kind"
end

local function default_blueprint(factory_id)
	if not factory_id or not managers or not managers.weapon_factory then
		return nil
	end

	if not managers.weapon_factory.get_default_blueprint_by_factory_id then
		return nil
	end

	local defaults = managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id)
	if type(defaults) ~= "table" then
		return nil
	end

	return defaults
end

local function compact_blueprint(factory_id, blueprint)
	local defaults = default_blueprint(factory_id)
	if not defaults then
		return blueprint or {}
	end

	local compact = {}
	for _, part_id in ipairs(blueprint or {}) do
		if part_id and not table.contains(defaults, part_id) then
			compact[#compact + 1] = part_id
		end
	end

	return compact
end

local function part_type(part_id)
	local parts = tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory.parts
	local data = parts and part_id and parts[part_id]
	return data and data.type
end

local function restore_blueprint(factory_id, blueprint)
	local defaults = default_blueprint(factory_id)
	if not defaults then
		return blueprint or {}
	end

	local result = {}
	for i, part_id in ipairs(defaults) do
		result[i] = part_id
	end

	for _, part_id in ipairs(blueprint or {}) do
		if part_id then
			local replaced = false
			local wanted_type = part_type(part_id)

			if wanted_type then
				for i, existing in ipairs(result) do
					if part_type(existing) == wanted_type then
						result[i] = part_id
						replaced = true
						break
					end
				end
			end

			if not replaced and not table.contains(result, part_id) then
				result[#result + 1] = part_id
			end
		end
	end

	return result
end

local function write_weapon(w, st, weapon)
	write_str_index(w, st, weapon.factory_id)

	local blueprint = weapon.blueprint or {}
	writer_u8(w, #blueprint)

	for i = 1, #blueprint do
		write_str_index(w, st, blueprint[i])
	end

	local cosmetics = weapon.cosmetics
	if type(cosmetics) == "table" and cosmetics.id then
		writer_u8(w, 1)
		write_str_index(w, st, cosmetics.id)
		write_str_index(w, st, cosmetics.quality)
		write_str_index(w, st, cosmetics.bonus)
		writer_u8(w, math.floor(((tonumber(cosmetics.wear) or 0) * 100) + 0.5))
	else
		writer_u8(w, 0)
	end
end

local function read_weapon(r, list)
	local factory_id, err = read_str_index(r, list)
	if err then
		return nil, err
	end

	local count, err_c = reader_u8(r)
	if not count then
		return nil, err_c
	end

	local blueprint = {}
	for i = 1, count do
		local part, err_p = read_str_index(r, list)
		if err_p then
			return nil, err_p
		end

		blueprint[i] = part
	end

	local has_cosmetics, err_f = reader_u8(r)
	if not has_cosmetics then
		return nil, err_f
	end

	local weapon = {
		factory_id = factory_id,
		blueprint = blueprint
	}

	if has_cosmetics == 1 then
		local id, e1 = read_str_index(r, list)
		if e1 then
			return nil, e1
		end

		local quality, e2 = read_str_index(r, list)
		if e2 then
			return nil, e2
		end

		local bonus, e3 = read_str_index(r, list)
		if e3 then
			return nil, e3
		end

		local wear_u8, e4 = reader_u8(r)
		if not wear_u8 then
			return nil, e4
		end

		weapon.cosmetics = {
			id = id,
			quality = quality,
			bonus = bonus,
			wear = wear_u8 / 100
		}
	end

	return weapon
end

local function write_v4_weapon(w, st, weapon)
	local ok, err = write_v4_id(w, st, weapon.factory_id)
	if not ok then
		return false, err
	end

	local blueprint = compact_blueprint(weapon.factory_id, weapon.blueprint or {})
	writer_u8(w, #blueprint)

	for i = 1, #blueprint do
		ok, err = write_v4_id(w, st, blueprint[i])
		if not ok then
			return false, err
		end
	end

	local cosmetics = weapon.cosmetics
	if type(cosmetics) == "table" and cosmetics.id then
		writer_u8(w, 1)
		ok, err = write_v4_id(w, st, cosmetics.id)
		if not ok then
			return false, err
		end
		ok, err = write_v4_id(w, st, cosmetics.quality)
		if not ok then
			return false, err
		end
		ok, err = write_v4_id(w, st, cosmetics.bonus)
		if not ok then
			return false, err
		end
		writer_u8(w, math.floor(((tonumber(cosmetics.wear) or 0) * 100) + 0.5))
	else
		writer_u8(w, 0)
	end

	return true
end

local function read_v4_weapon(r, list)
	local factory_id, err = read_v4_id(r, list)
	if err then
		return nil, err
	end

	local count, err_c = reader_u8(r)
	if not count then
		return nil, err_c
	end

	local blueprint = {}
	for i = 1, count do
		local part, err_p = read_v4_id(r, list)
		if err_p then
			return nil, err_p
		end

		blueprint[i] = part
	end

	local has_cosmetics, err_f = reader_u8(r)
	if not has_cosmetics then
		return nil, err_f
	end

	local weapon = {
		factory_id = factory_id,
		blueprint = restore_blueprint(factory_id, blueprint)
	}

	if has_cosmetics == 1 then
		local id, e1 = read_v4_id(r, list)
		if e1 then
			return nil, e1
		end

		local quality, e2 = read_v4_id(r, list)
		if e2 then
			return nil, e2
		end

		local bonus, e3 = read_v4_id(r, list)
		if e3 then
			return nil, e3
		end

		local wear_u8, e4 = reader_u8(r)
		if not wear_u8 then
			return nil, e4
		end

		weapon.cosmetics = {
			id = id,
			quality = quality,
			bonus = bonus,
			wear = wear_u8 / 100
		}
	end

	return weapon
end

local function mask_part_id(value)
	if type(value) == "table" then
		return value.id
	end

	return value
end

local function write_mask(w, st, mask)
	write_str_index(w, st, mask.mask_id)

	local blueprint = mask.blueprint or {}
	write_str_index(w, st, mask_part_id(blueprint.pattern))
	write_str_index(w, st, mask_part_id(blueprint.material))
	write_str_index(w, st, mask_part_id(blueprint.color_a or blueprint.color))
	write_str_index(w, st, mask_part_id(blueprint.color_b))
end

local function read_mask(r, list)
	local mask_id, e1 = read_str_index(r, list)
	if e1 then
		return nil, e1
	end

	local pattern, e2 = read_str_index(r, list)
	if e2 then
		return nil, e2
	end

	local material, e3 = read_str_index(r, list)
	if e3 then
		return nil, e3
	end

	local color_a, e4 = read_str_index(r, list)
	if e4 then
		return nil, e4
	end

	local color_b, e5 = read_str_index(r, list)
	if e5 then
		return nil, e5
	end

	local blueprint = {}
	if pattern then
		blueprint.pattern = { id = pattern }
	end
	if material then
		blueprint.material = { id = material }
	end
	if color_a then
		blueprint.color_a = { id = color_a }
	end
	if color_b then
		blueprint.color_b = { id = color_b }
	end

	return {
		mask_id = mask_id,
		blueprint = blueprint
	}
end

local function write_v4_mask(w, st, mask)
	local blueprint = mask.blueprint or {}
	local ok, err = write_v4_id(w, st, mask.mask_id)
	if not ok then
		return false, err
	end

	ok, err = write_v4_id(w, st, mask_part_id(blueprint.pattern))
	if not ok then
		return false, err
	end
	ok, err = write_v4_id(w, st, mask_part_id(blueprint.material))
	if not ok then
		return false, err
	end
	ok, err = write_v4_id(w, st, mask_part_id(blueprint.color_a or blueprint.color))
	if not ok then
		return false, err
	end
	ok, err = write_v4_id(w, st, mask_part_id(blueprint.color_b))
	if not ok then
		return false, err
	end

	return true
end

local function read_v4_mask(r, list)
	local mask_id, e1 = read_v4_id(r, list)
	if e1 then
		return nil, e1
	end

	local pattern, e2 = read_v4_id(r, list)
	if e2 then
		return nil, e2
	end

	local material, e3 = read_v4_id(r, list)
	if e3 then
		return nil, e3
	end

	local color_a, e4 = read_v4_id(r, list)
	if e4 then
		return nil, e4
	end

	local color_b, e5 = read_v4_id(r, list)
	if e5 then
		return nil, e5
	end

	local blueprint = {}
	if pattern then
		blueprint.pattern = { id = pattern }
	end
	if material then
		blueprint.material = { id = material }
	end
	if color_a then
		blueprint.color_a = { id = color_a }
	end
	if color_b then
		blueprint.color_b = { id = color_b }
	end

	return {
		mask_id = mask_id,
		blueprint = blueprint
	}
end

local function deep_equal(a, b)
	local ta = type(a)
	local tb = type(b)
	if ta ~= tb then
		return false
	end

	if ta ~= "table" then
		if ta == "number" and tb == "number" then
			return math.abs(a - b) < 0.0001
		end

		return a == b
	end

	for k, v in pairs(a) do
		if not deep_equal(v, b[k]) then
			return false
		end
	end

	for k, v in pairs(b) do
		if a[k] == nil and v ~= nil then
			return false
		end
	end

	return true
end

local function copy_blueprint_ids(blueprint)
	local out = {}
	for _, part_id in ipairs(blueprint or {}) do
		if part_id then
			out[#out + 1] = part_id
		end
	end
	table.sort(out)
	return out
end

local function normalize_payload(payload)
	payload = payload or {}
	local out = {}

	for key, value in pairs(payload) do
		if key ~= "skills" then
			out[key] = value
		end
	end

	if type(payload.primary) == "table" then
		out.primary = {
			factory_id = payload.primary.factory_id,
			blueprint = copy_blueprint_ids(payload.primary.blueprint),
			cosmetics = payload.primary.cosmetics
		}
	end

	if type(payload.secondary) == "table" then
		out.secondary = {
			factory_id = payload.secondary.factory_id,
			blueprint = copy_blueprint_ids(payload.secondary.blueprint),
			cosmetics = payload.secondary.cosmetics
		}
	end

	if payload.player_style and (payload.suit_variation == nil or payload.suit_variation == "") then
		out.suit_variation = "default"
	end

	if payload.glove_id == nil or payload.glove_id == "" then
		out.glove_id = payload.glove_id
	end

	return out
end

function Codec.fixture_payload()
	return {
		character = "russian",
		skills = {
			1, 0, 3,
			0, 4, 0,
			1, 1, 0,
			0, 0, 0,
			0, 0, 0
		},
		specialization = {
			deck = 12,
			tier = 9,
			skillset = 1
		},
		skill_unlocks = {
			{ id = "medic_2x", level = 1 },
			{ id = "joker", level = 2 }
		},
		primary = {
			factory_id = "wpn_fps_ass_m4",
			blueprint = {
				"wpn_fps_upg_ns_ass_smg_tank",
				"wpn_fps_m4_uupg_m_std_vanilla",
				"wpn_fps_upg_fl_ass_smg_sho_peqbox"
			},
			cosmetics = {
				id = "color_skin_example",
				quality = "mint",
				bonus = "spread",
				wear = 0.12
			}
		},
		secondary = {
			factory_id = "wpn_fps_pis_g17",
			blueprint = {
				"wpn_fps_pis_g17_b_standard",
				"wpn_fps_upg_ns_pis_large"
			}
		},
		melee = "weapon_kabar",
		grenade = "frag",
		armor = "level_5",
		armor_skin = "none",
		mask = {
			mask_id = "skull",
			blueprint = {
				pattern = { id = "pattern_splat1" },
				material = { id = "matte" },
				color_a = { id = "black" },
				color_b = { id = "red" }
			}
		},
		deployable = "doctor_bag",
		secondary_deployable = "ammo_bag",
		deployable_amount = 1,
		secondary_deployable_amount = 1,
		player_style = "sneak_suit",
		suit_variation = "default",
		glove_id = "default"
	}
end

local function encode_v3(payload)
	local st = string_table_new()
	local body = writer_new()
	local flags = 0

	local function mark(flag_name)
		flags = bit_or(flags, FLAG[flag_name])
	end

	if payload.character then
		mark("character")
		write_str_index(body, st, payload.character)
	end

	if type(payload.skills) == "table" or type(payload.skill_unlocks) == "table" then
		mark("skills")
		for i = 1, 15 do
			writer_u8(body, (payload.skills and payload.skills[i]) or 0)
		end

		local unlocks = payload.skill_unlocks or {}
		writer_u16(body, #unlocks)
		for i = 1, #unlocks do
			local entry = unlocks[i] or {}
			write_str_index(body, st, entry.id)
			writer_u8(body, entry.level or 0)
		end
	end

	if type(payload.specialization) == "table" then
		mark("specialization")
		writer_u8(body, payload.specialization.deck or 0)
		writer_u8(body, payload.specialization.tier or 0)
		writer_u8(body, payload.specialization.skillset or 0)
	end

	if type(payload.primary) == "table" then
		mark("primary")
		write_weapon(body, st, payload.primary)
	end

	if type(payload.secondary) == "table" then
		mark("secondary")
		write_weapon(body, st, payload.secondary)
	end

	if payload.melee then
		mark("melee")
		write_str_index(body, st, payload.melee)
	end

	if payload.grenade then
		mark("grenade")
		write_str_index(body, st, payload.grenade)
	end

	if payload.armor then
		mark("armor")
		write_str_index(body, st, payload.armor)
	end

	if payload.armor_skin then
		mark("armor_skin")
		write_str_index(body, st, payload.armor_skin)
	end

	if type(payload.mask) == "table" then
		mark("mask")
		write_mask(body, st, payload.mask)
	end

	if payload.deployable then
		mark("deployable")
		write_str_index(body, st, payload.deployable)
	end

	if payload.secondary_deployable then
		mark("secondary_deployable")
		write_str_index(body, st, payload.secondary_deployable)
	end

	if payload.deployable_amount ~= nil or payload.secondary_deployable_amount ~= nil then
		mark("deployable_amounts")
		writer_u8(body, payload.deployable_amount or 0)
		writer_u8(body, payload.secondary_deployable_amount or 0)
	end

	if payload.player_style then
		mark("player_style")
		write_str_index(body, st, payload.player_style)
	end

	if payload.suit_variation then
		mark("suit_variation")
		write_str_index(body, st, payload.suit_variation)
	end

	if payload.glove_id then
		mark("glove_id")
		write_str_index(body, st, payload.glove_id)
	end

	local out = writer_new()
	writer_u8(out, 3)
	writer_u16(out, flags)
	write_string_table(out, st)
	writer_bytes(out, writer_tostring(body))

	return Codec.PREFIX .. b64encode(writer_tostring(out))
end

local function encode_v4(payload)
	local st = string_table_new()
	local body = writer_new()
	local flags = 0

	local function mark(flag_name)
		flags = bit_or(flags, FLAG[flag_name])
	end

	local function put_id(value)
		return write_v4_id(body, st, value)
	end

	if payload.character then
		mark("character")
		local ok, err = put_id(payload.character)
		if not ok then
			return nil, err
		end
	end

	if type(payload.skills) == "table" or type(payload.skill_unlocks) == "table" then
		mark("skills")
		local unlocks = payload.skill_unlocks or {}
		writer_u8(body, #unlocks)
		for i = 1, #unlocks do
			local entry = unlocks[i] or {}
			local ok, err = put_id(entry.id)
			if not ok then
				return nil, err
			end
			writer_u8(body, entry.level or 0)
		end
	end

	if type(payload.specialization) == "table" then
		mark("specialization")
		writer_u8(body, payload.specialization.deck or 0)
		writer_u8(body, payload.specialization.tier or 0)
		writer_u8(body, payload.specialization.skillset or 0)
	end

	if type(payload.primary) == "table" then
		mark("primary")
		local ok, err = write_v4_weapon(body, st, payload.primary)
		if not ok then
			return nil, err
		end
	end

	if type(payload.secondary) == "table" then
		mark("secondary")
		local ok, err = write_v4_weapon(body, st, payload.secondary)
		if not ok then
			return nil, err
		end
	end

	if payload.melee then
		mark("melee")
		local ok, err = put_id(payload.melee)
		if not ok then
			return nil, err
		end
	end

	if payload.grenade then
		mark("grenade")
		local ok, err = put_id(payload.grenade)
		if not ok then
			return nil, err
		end
	end

	if payload.armor then
		mark("armor")
		local ok, err = put_id(payload.armor)
		if not ok then
			return nil, err
		end
	end

	if payload.armor_skin and payload.armor_skin ~= "none" then
		mark("armor_skin")
		local ok, err = put_id(payload.armor_skin)
		if not ok then
			return nil, err
		end
	end

	if type(payload.mask) == "table" then
		mark("mask")
		local ok, err = write_v4_mask(body, st, payload.mask)
		if not ok then
			return nil, err
		end
	end

	if payload.deployable then
		mark("deployable")
		local ok, err = put_id(payload.deployable)
		if not ok then
			return nil, err
		end
	end

	if payload.secondary_deployable then
		mark("secondary_deployable")
		local ok, err = put_id(payload.secondary_deployable)
		if not ok then
			return nil, err
		end
	end

	if payload.deployable_amount ~= nil or payload.secondary_deployable_amount ~= nil then
		mark("deployable_amounts")
		writer_u8(body, payload.deployable_amount or 0)
		writer_u8(body, payload.secondary_deployable_amount or 0)
	end

	if payload.player_style then
		mark("player_style")
		local ok, err = put_id(payload.player_style)
		if not ok then
			return nil, err
		end
	end

	if payload.suit_variation and payload.suit_variation ~= "default" then
		mark("suit_variation")
		local ok, err = put_id(payload.suit_variation)
		if not ok then
			return nil, err
		end
	end

	if payload.glove_id and payload.glove_id ~= "default" then
		mark("glove_id")
		local ok, err = put_id(payload.glove_id)
		if not ok then
			return nil, err
		end
	end

	if #st.list > 255 then
		return nil, "too_many_custom_ids"
	end

	local out = writer_new()
	writer_u8(out, Codec.FORMAT_VERSION)
	writer_u16(out, flags)
	write_v4_string_table(out, st)
	writer_bytes(out, writer_tostring(body))

	return Codec.PREFIX .. b64encode(writer_tostring(out))
end

function Codec.encode(payload)
	if type(payload) ~= "table" then
		return nil, "bad_payload"
	end

	return encode_v4(payload)
end

local function decode_legacy(r, version, flags)
	local list, err_st = read_string_table(r)
	if not list then
		return nil, err_st
	end

	local payload = {}

	local function need(flag_name)
		return bit_set(flags, FLAG[flag_name])
	end

	if need("character") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.character = value
	end

	if need("skills") then
		local skills = {}
		for i = 1, 15 do
			local points, err = reader_u8(r)
			if err then
				return nil, err
			end
			skills[i] = points
		end
		payload.skills = skills

		if version >= 3 then
			local count, err_c = reader_u16(r)
			if err_c then
				return nil, err_c
			end

			local unlocks = {}
			for i = 1, count do
				local skill_id, err_id = read_str_index(r, list)
				if err_id then
					return nil, err_id
				end

				local level, err_lvl = reader_u8(r)
				if err_lvl then
					return nil, err_lvl
				end

				if skill_id and level > 0 then
					unlocks[#unlocks + 1] = {
						id = skill_id,
						level = level
					}
				end
			end

			payload.skill_unlocks = unlocks
		end
	end

	if need("specialization") then
		local deck, e1 = reader_u8(r)
		if e1 then
			return nil, e1
		end
		local tier, e2 = reader_u8(r)
		if e2 then
			return nil, e2
		end
		local skillset, e3 = reader_u8(r)
		if e3 then
			return nil, e3
		end
		payload.specialization = {
			deck = deck,
			tier = tier,
			skillset = skillset
		}
	end

	if need("primary") then
		local weapon, err = read_weapon(r, list)
		if not weapon then
			return nil, err
		end
		payload.primary = weapon
	end

	if need("secondary") then
		local weapon, err = read_weapon(r, list)
		if not weapon then
			return nil, err
		end
		payload.secondary = weapon
	end

	if need("melee") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.melee = value
	end

	if need("grenade") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.grenade = value
	end

	if need("armor") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.armor = value
	end

	if need("armor_skin") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.armor_skin = value
	end

	if need("mask") then
		local mask, err = read_mask(r, list)
		if not mask then
			return nil, err
		end
		payload.mask = mask
	end

	if need("deployable") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.deployable = value
	end

	if need("secondary_deployable") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.secondary_deployable = value
	end

	if need("deployable_amounts") then
		local a, e1 = reader_u8(r)
		if not a then
			return nil, e1
		end
		local b, e2 = reader_u8(r)
		if not b then
			return nil, e2
		end
		payload.deployable_amount = a
		payload.secondary_deployable_amount = b
	end

	if need("player_style") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.player_style = value
	end

	if need("suit_variation") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.suit_variation = value
	end

	if need("glove_id") then
		local value, err = read_str_index(r, list)
		if err then
			return nil, err
		end
		payload.glove_id = value
	end

	return payload
end

local function decode_v4(r, flags)
	local list, err_st = read_v4_string_table(r)
	if not list then
		return nil, err_st
	end

	local payload = {}

	local function need(flag_name)
		return bit_set(flags, FLAG[flag_name])
	end

	if need("character") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.character = value
	end

	if need("skills") then
		local count, err_c = reader_u8(r)
		if err_c then
			return nil, err_c
		end

		local unlocks = {}
		for i = 1, count do
			local skill_id, err_id = read_v4_id(r, list)
			if err_id then
				return nil, err_id
			end

			local level, err_lvl = reader_u8(r)
			if err_lvl then
				return nil, err_lvl
			end

			if skill_id and level > 0 then
				unlocks[#unlocks + 1] = {
					id = skill_id,
					level = level
				}
			end
		end

		payload.skill_unlocks = unlocks
	end

	if need("specialization") then
		local deck, e1 = reader_u8(r)
		if e1 then
			return nil, e1
		end
		local tier, e2 = reader_u8(r)
		if e2 then
			return nil, e2
		end
		local skillset, e3 = reader_u8(r)
		if e3 then
			return nil, e3
		end
		payload.specialization = {
			deck = deck,
			tier = tier,
			skillset = skillset
		}
	end

	if need("primary") then
		local weapon, err = read_v4_weapon(r, list)
		if not weapon then
			return nil, err
		end
		payload.primary = weapon
	end

	if need("secondary") then
		local weapon, err = read_v4_weapon(r, list)
		if not weapon then
			return nil, err
		end
		payload.secondary = weapon
	end

	if need("melee") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.melee = value
	end

	if need("grenade") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.grenade = value
	end

	if need("armor") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.armor = value
	end

	if need("armor_skin") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.armor_skin = value
	elseif need("armor") then
		payload.armor_skin = "none"
	end

	if need("mask") then
		local mask, err = read_v4_mask(r, list)
		if not mask then
			return nil, err
		end
		payload.mask = mask
	end

	if need("deployable") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.deployable = value
	end

	if need("secondary_deployable") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.secondary_deployable = value
	end

	if need("deployable_amounts") then
		local a, e1 = reader_u8(r)
		if not a then
			return nil, e1
		end
		local b, e2 = reader_u8(r)
		if not b then
			return nil, e2
		end
		payload.deployable_amount = a
		payload.secondary_deployable_amount = b
	end

	if need("player_style") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.player_style = value
	end

	if need("suit_variation") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.suit_variation = value
	elseif need("player_style") then
		payload.suit_variation = "default"
	end

	if need("glove_id") then
		local value, err = read_v4_id(r, list)
		if err then
			return nil, err
		end
		payload.glove_id = value
	else
		payload.glove_id = "default"
	end

	return payload
end

function Codec.decode(code)
	if type(code) ~= "string" then
		return nil, "bad_code"
	end

	code = string.gsub(code, "^%s+", "")
	code = string.gsub(code, "%s+$", "")

	if string.sub(code, 1, #Codec.PREFIX) ~= Codec.PREFIX then
		return nil, "bad_prefix"
	end

	local encoded = string.sub(code, #Codec.PREFIX + 1)
	local binary, b64_err = b64decode(encoded)
	if not binary then
		return nil, b64_err
	end

	local r = reader_new(binary)
	local version, err_v = reader_u8(r)
	if not version then
		return nil, err_v
	end

	if version < Codec.MIN_FORMAT_VERSION or version > Codec.FORMAT_VERSION then
		return nil, "unsupported_version"
	end

	local flags, err_f = reader_u16(r)
	if not flags then
		return nil, err_f
	end

	if version >= 4 then
		return decode_v4(r, flags)
	end

	return decode_legacy(r, version, flags)
end

function Codec.roundtrip_test(payload)
	payload = payload or Codec.fixture_payload()

	local code, encode_err = Codec.encode(payload)
	if not code then
		return false, "encode_failed:" .. tostring(encode_err)
	end

	local decoded, decode_err = Codec.decode(code)
	if not decoded then
		return false, "decode_failed:" .. tostring(decode_err)
	end

	if not deep_equal(normalize_payload(payload), normalize_payload(decoded)) then
		return false, "mismatch", code, decoded
	end

	local legacy = encode_v3(payload)
	local legacy_decoded, legacy_err = Codec.decode(legacy)
	if not legacy_decoded then
		return false, "legacy_decode_failed:" .. tostring(legacy_err)
	end

	if not deep_equal(payload, legacy_decoded) then
		return false, "legacy_mismatch", legacy, legacy_decoded
	end

	return true, code
end

function Codec.run_roundtrip_dialog()
	local ok, info = Codec.roundtrip_test()

	if ok then
		local code = info
		LQS:log("Codec roundtrip OK, length=" .. tostring(#code))
		if QuickMenu then
			QuickMenu:new(
				managers.localization:text("lqs_codec_test_title"),
				managers.localization:text("lqs_codec_test_ok", {
					length = tostring(#code),
					sample = string.sub(code, 1, 48) .. (#code > 48 and "..." or "")
				}),
				{
					{
						text = managers.localization:text("lqs_ok"),
						is_cancel_button = true
					}
				},
				true
			)
		end
		return true
	end

	LQS:log("Codec roundtrip FAILED: " .. tostring(info))
	if QuickMenu then
		QuickMenu:new(
			managers.localization:text("lqs_codec_test_title"),
			managers.localization:text("lqs_codec_test_fail", {
				error = tostring(info)
			}),
			{
				{
					text = managers.localization:text("lqs_ok"),
					is_cancel_button = true
				}
			},
			true
		)
	end

	return false
end
