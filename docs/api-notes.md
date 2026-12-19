# API notes (runtime discoveries)

See also `docs/codec.md` for the LQS1 binary layout. Format v4 uses the frozen catalog in `lua/Catalog.lua`.

Vanilla `lib/` scripts are packaged with the game. Confirm method names in-game or via hooks before relying on them.

## Known from local mods / docs

### Multi-profile
- `managers.multi_profile:profile_count()`
- `managers.multi_profile:current_profile_index()`
- `managers.multi_profile:profile(i)` / optional `profile_name(i)`
- `managers.multi_profile:set_current_profile(i)`
- `save_current()` / `load_current()`
- Profile fields used by export: `primary`, `secondary`, `melee`, `throwable`, `deployable`, `deployable_secondary`, `armor`, `armor_skin`, `player_style`, `suit_variations`, `glove_id`, `skillset`, `perk_deck`, `mask` (slot indices / ids)

### Skilltree
- `managers.skilltree:get_tree_progress_new(tree, switch_data)`
- `managers.skilltree._global.skill_switches[skillset].skills[skill_id].unlocked`
- Apply path: `on_respec_tree` → `unlock` + `spend_points` + `_set_points_spent`
- Perk deck: `set_current_specialization(deck)` (local tier progress kept)

### Blackmarket / outfit
- `managers.blackmarket:outfit_string()`
- `managers.blackmarket:unpack_outfit_from_string(str)`
- `managers.blackmarket:outfit_string_from_list(outfit)`
- `managers.blackmarket:equipped_primary()` / `equipped_secondary()`
- `managers.blackmarket:equipped_grenade()` / `equipped_melee_weapon()` / `equipped_mask()`

### Weapon factory
- `managers.weapon_factory:blueprint_to_string(factory_id, blueprint)`
- `managers.weapon_factory:unpack_blueprint_from_string(factory_id, blueprint_string)`

### Clipboard
- `Application:set_clipboard(text)`
- `Application:get_clipboard()`

### Weapon mod ownership / purchase (two-step)
- Ownership: `has_inventory_item(global_value, "weapon_mods", part_id)` / `get_item_amount(...)`
- **CC unlock** (into inventory, vanilla `BlackMarketGui:_confirm_purchase_weapon_mod_callback`):
  - Cost: `tweak_data.safehouse.prices.weapon_mod` (or `event_weapon_mod`)
  - `managers.blackmarket:add_to_inventory(global_value, "weapon_mods", part_id, true)`
  - `managers.custom_safehouse:deduct_coins(cost, reason)`
  - Not buyable with CC if `is_a_unlockable == true`, event-locked, or DLC locked
- **Cash install** (onto crafted weapon):
  - Price: `managers.money:get_weapon_modify_price(weapon_id, part_id, global_value)`
  - `buy_and_modify_weapon(category, slot, global_value, part_id, free_of_charge, no_consume)`
  - `free_of_charge = false` charges cash (vanilla `wm_buy`)
- Coins balance: `managers.custom_safehouse:coins()`

### Crafted inventory / weapon buy
- `managers.blackmarket:get_crafted_category_slot(category, slot)` for `primaries` / `secondaries` / `masks`
- `managers.blackmarket:get_crafted_category(category)`
- Free unlocked empty slot: `_get_free_weapon_slot(category)` / `is_weapon_slot_unlocked`
- Unlock slot: `buy_unlock_weapon_slot(category, slot)` + `managers.money:get_buy_weapon_slot_price()` / `on_buy_weapon_slot`
- Buy weapon: `on_buy_weapon_platform(category, weapon_id, slot, free)` + `get_weapon_price_modified` / `on_buy_weapon_platform`
- Sell/replace: `on_sell_weapon(category, slot)`
- Buyable check: `weapon_unlocked(weapon_id)` plus `Global.blackmarket_manager.weapons[id]` (`level`, `skill_based`, `func_based`) and DLC via `tweak_data.weapon` / `upgrades.definitions`
- DLC name: `tweak_data.lootdrop.global_values[id].name_id`
- Note: vanilla `system_menu:show_buttons` has no mouse-wheel scroll — LQS paginates long pickers

### BeardLib customs
- Custom factory/parts/masks/etc. set `custom = true` in tweak_data (BeardLib Weapon/WeaponMod modules)
- Missing IDs (mod not installed on receiver) → skip as `custom_missing`
- Present customs on both sides → apply normally; deep sync of unknown customs is post-1.0

### Equip (used by import v0.4)
- `equip_weapon(category, slot, skip_outfit)`
- `equip_mask(slot)`
- `equip_melee_weapon(id)` / `equip_grenade(id)` / `equip_armor(id)`
- `equip_deployable({ target_slot = n, name = id }, loading)`
- `set_equipped_armor_skin` / `set_equipped_player_style` / `set_suit_variations` / `set_equipped_glove_id`

### Import safety
- Temporarily switches to the target multi-profile, applies equipment, `save_current()`, then restores the previous profile
- Does not delete crafted weapons; missing platforms are skipped

### Convenience / relax requirements (v0.9.3)
- Setting `LQS.settings.relax_requirements` (default false)
- Cash/CC/level skipped; DLC + achievements + skill-unlocks still checked
- Skill-unlock items: unlocking skill must be in `payload.skill_unlocks` (`tweak_data.skilltree.skills[*].upgrades`)
- Free grants: `on_buy_weapon_platform(..., true)`, `_unlock_weapon_slot`, `add_to_inventory` without `deduct_coins`, `buy_and_modify_weapon(..., true, false)`
- Skills force: grant missing points via `_set_points`, then vanilla `unlock` + `spend_points`
- Perk fill: `spend_specialization_points`; missing perk points written to `_global.specializations.points`

