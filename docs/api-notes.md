# API notes (runtime discoveries)

See also `docs/codec.md` for the LQS1 binary layout.

Vanilla `lib/` scripts are packaged with the game. Confirm method names in-game or via hooks before relying on them.

## Known from local mods / docs

### Multi-profile
- `managers.multi_profile:profile_count()`
- `managers.multi_profile:current_profile_index()`
- `managers.multi_profile:profile_name(i)`
- `managers.multi_profile:set_current_profile(i)`
- `save_current` / `load_current` (confirm signatures at runtime)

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

### Continental Coins / weapon mod purchase
- TBD in v0.6–v0.7 (must use vanilla buy path, never raw balance edits)

### Skilltree
- Outfit field: `skills.skills`, `skills.specializations`
- Apply path TBD in v0.5
