# Changelog

## [1.0] - Unreleased

### Added
- README with installation, export/import, requirements and known limitations

### Notes
- First stable release of the offline `LQS1:` loadout share flow
- Slot unlock and full-slot replace/skip/abort are implemented, but still hard to play-test
- Older `LQS1:` codes from format `2` and `3` still import

## [0.9.5] - Unreleased

### Changed
- Share codes now use LQS1 format `4` and are substantially shorter
- Vanilla IDs are stored as catalog indices instead of full text
- Default weapon parts, skill point summaries and default outfit values are omitted and restored on import
- Leftover custom IDs still travel as text; `wpn_fps_` is stripped and restored

### Notes
- Older LQS1 codes (`2` and `3`) still import
- The exported loadout content is unchanged

## [0.9.4] - Unreleased

### Changed
- Clearer options layout: export/import, relax toggle, hotkeys, then codec check
- Shorter dialog texts and action buttons (Overwrite, Buy, Unlock, Install)
- Import summary uses readable names instead of internal keys
- Empty custom-content preview is hidden; long lists show a short remainder line
- Relaxed imports label added weapons as granted, not bought

## [0.9.3] - Unreleased

### Added
- Optional settings toggle **Relax requirements** (default off)
- When on: import skips cash, Continental Coins and level checks (no deduction)
- When on: fewer purchase dialogs; allowed missing weapons/attachments are granted automatically
- When on: choose skills (available points or force) and perk (keep local or fill), with have vs need

### Notes
- DLC and achievements are still required
- Skill-unlock weapons/items apply only if the unlocking skill is in the imported loadout
- Full weapon slots still ask Replace / Skip / Abort

## [0.9.2] - Unreleased

### Added
- Detect BeardLib custom weapons/parts/masks/melee/throwables/suits/gloves
- Missing customs on the receiver are skipped with a clear reason (not crashed)
- Import preview lists custom content that cannot be applied

### Notes
- Customs that **are** installed on the receiver still apply normally
- Deep custom transfer remains out of scope until after 1.0

## [0.9.1] - Unreleased

### Added
- Central error messages for clipboard / codec / manager failures
- `pcall` guards around weapon buy, attachment unlock/install, and import/export entry points
- Safer profile restore if import apply or post-save fails

### Changed
- Import/export failures show localized text instead of raw error codes where possible

## [0.8.0] - Unreleased

### Added
- Clear skip reasons: DLC name, required level, achievement/skill lock
- Same reasons on missing-weapon / missing-attachment previews and import summary
- Paginated profile / skillset / replace-slot pickers (vanilla button dialogs have no mouse wheel)

### Changed
- Melee / throwable / armor skips report DLC / level / skill when possible
- Perk deck DLC skips show the DLC display name

## [0.7.3] - Unreleased

### Added
- Buy missing primary/secondary weapons with cash during import (confirmation required)
- Unlock a locked weapon slot with cash when no empty unlocked slot exists
- When all slots are full: **Replace** (sell a slot) / **Skip** / **Abort** import
- Overwrite preview lists missing weapons; summary lists bought weapons

### Notes
- Locked / not-yet-unlocked weapons are skipped (detailed level/achievement messages in 0.8)
- Weapon buys run before attachment unlock/install dialogs

## [0.7.2] - Unreleased

### Added
- When CC or cash is not enough for all attachments: ask **buy what I can** vs **buy nothing**
- Partial picks are greedy in list order and shown before confirming

### Fixed
- Continental Coin / cash amounts in dialogs show whole numbers (no decimal leftovers)

### Notes
- Full-afford path still uses the normal Yes/No unlock and install dialogs from 0.7.1

## [0.7.1] - Unreleased

### Changed
- Missing attachments use the real two-step vanilla flow:
  1. Unlock with Continental Coins (own confirm dialog)
  2. Install onto weapons with cash (own “attach now?” dialog)
- Preview / summary show CC + cash costs separately
- Achievement-only / event-locked / DLC-locked parts are not offered for CC unlock

### Notes
- If total CC or cash is too low, that step is skipped for now (partial buy comes in 0.7.2)
- Already-owned attachments still auto-install without the cash dialog

## [0.7.0] - Unreleased

### Added
- Optional buy-and-install dialog for missing attachments (cash, confirmation required)
- Installs owned attachments onto the matched weapon during import
- Summary shows bought / installed / still missing attachments

### Notes
- Initial cash-only path; corrected to CC → cash in 0.7.1

## [0.6.0] - Unreleased

### Added
- Attachment ownership checks for primary/secondary blueprints
- Missing-attachment preview in the import confirm dialog
- Missing attachments listed in the import summary (with cash modify price)
- Helpers prepared for the v0.7 buy/apply flow

### Notes
- Vanilla weapon mods are bought with cash, not Continental Coins

## [0.5.0] - Unreleased

### Added
- Export of concrete skill unlocks (`skill_unlocks`)
- Import applies skill page via respec + vanilla unlock/spend
- Perk deck selection switch on import
- Import asks which skill set page to overwrite, then switches to it

### Changed
- LQS1 format version `3` (still reads `2`; skills need a fresh export)

### Notes
- Perk card progress stays local (no free perk tiers)
- Not enough skill points / locked tiers are skipped and listed in the summary

## [0.4.0] - Unreleased

### Added
- Import from clipboard (`LQS1:` code)
- Target profile picker with overwrite confirmation
- Equipment apply with skip fallbacks (weapons/mask/melee/grenade/armor/deployables/style/gloves)
- Import summary dialog (applied / skipped / notes)

### Notes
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
