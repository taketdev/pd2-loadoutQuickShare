# Changelog

## [0.4.0] - Unreleased

### Added
- Import from clipboard (`LQS1:` code)
- Target profile picker with overwrite confirmation
- Equipment apply with skip fallbacks (weapons/mask/melee/grenade/armor/deployables/style/gloves)
- Import summary dialog (applied / skipped / notes)

### Notes
- Skills and perk deck are intentionally not applied yet (v0.5)
- Missing weapon platforms are skipped; attachment buy flow comes in v0.6/v0.7
- Crafted inventory items are never deleted

## [0.3.0] - Unreleased

### Added
- Export flow: pick equipment set, build payload, encode LQS1, copy to clipboard
- Profile picker dialog helpers
- Blackmarket helpers to read crafted weapons/masks and skill points without switching profiles

### Changed
- LQS1 format version `2`: mask uses `color_a`/`color_b`, specialization also stores skillset

## [0.2.0] - Unreleased

### Added
- LQS1 share-code codec (local string-table + binary payload + url-safe base64)
- Fixed payload schema for later export/import (skills fields included)
- Fixture roundtrip helper and menu button to run the test in-game
- `docs/codec.md` format notes

## [0.1.0] - Unreleased

### Added
- SuperBLT mod skeleton (`mod.txt`, menu, localization DE/EN)
- `LQS` namespace and module stubs (`Codec`, `Export`, `Import`, `Blackmarket`, `Dialogs`)
- BLT options menu with Export / Import buttons
- Keybinds for Export and Import (stubs show a placeholder dialog)
- `docs/api-notes.md` for upcoming Vanilla API research
