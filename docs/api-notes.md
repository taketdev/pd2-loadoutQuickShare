# API notes (runtime discoveries)

See also `docs/codec.md` for the LQS1 binary layout.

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

### Weapon mod ownership / purchase
- `has_inventory_item(global_value, "weapon_mods", part_id)`
- `get_item_amount(global_value, "weapon_mods", part_id, true)`
- Price: `managers.money:get_weapon_modify_price(weapon_id, part_id, global_value)` (cash)
- Apply path for v0.7: `buy_and_modify_weapon(category, slot, global_value, part_id, ...)`
- Note: Continental Coins are safehouse currency; weapon mods use spending cash

### Crafted inventory
- `managers.blackmarket:get_crafted_category_slot(category, slot)` for `primaries` / `secondaries` / `masks`
- `managers.blackmarket:get_crafted_category(category)`

### Equip (used by import v0.4)
- `equip_weapon(category, slot, skip_outfit)`
- `equip_mask(slot)`
- `equip_melee_weapon(id)` / `equip_grenade(id)` / `equip_armor(id)`
- `equip_deployable({ target_slot = n, name = id }, loading)`
- `set_equipped_armor_skin` / `set_equipped_player_style` / `set_suit_variations` / `set_equipped_glove_id`

### Import safety
- Temporarily switches to the target multi-profile, applies equipment, `save_current()`, then restores the previous profile
- Does not delete crafted weapons; missing platforms are skipped

