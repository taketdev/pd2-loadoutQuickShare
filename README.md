# Loadout Quick Share

Share a complete PAYDAY 2 loadout with a compact offline clipboard code.

The sender exports an equipment set. The code starts with `LQS1:` and can be pasted into chat, a YouTube description, or any other text field. The receiver imports that code onto a chosen equipment set. Both players need this mod.

No server is required. Older `LQS1:` codes from format `2` and `3` still import. Current exports use format `4`.

## Requirements

- PAYDAY 2
- [SuperBLT](https://superblt.znix.xyz/)

BeardLib is optional. Custom BeardLib items are applied only if the receiver also has that content installed.

## Installation

1. Install SuperBLT.
2. Download this mod.
3. Place the `loadoutQuickShare` folder into `PAYDAY 2/mods/`.
4. Start the game and open **Options → Mod Options → Loadout Quick Share**.

## Usage

### Export

1. Open the mod menu, or use the export hotkey.
2. Choose the equipment set to share.
3. The share code is copied to the clipboard.

The code contains the full loadout of that set:

- character
- skills and skill page
- perk deck
- primary and secondary weapons, including attachments and cosmetics
- melee, throwable, deployables
- armor and armor skin
- mask, pattern, material and colors
- suit, suit variation and gloves

### Import

1. Copy a share code.
2. Open the mod menu, or use the import hotkey.
3. Choose the target equipment set and the skill page to overwrite.
4. Confirm the overwrite.
5. Answer the purchase and unlock dialogs if something is missing.
6. Check the summary for applied, bought and skipped items.

Existing crafted weapons are never deleted automatically.

## Currencies and requirements

Normal import asks before spending anything.

| Cost | Used for |
|------|----------|
| Cash | Buying weapons, unlocking weapon slots, installing attachments |
| Continental Coins | Unlocking attachments that are not already owned |

Attachments use the vanilla two-step flow:

1. Unlock with Continental Coins, if needed.
2. Install with cash.

If cash or coins are not enough, the mod asks whether to buy what is possible or buy nothing.

The following are never bypassed in normal mode:

- missing DLC
- missing achievements
- skill-unlock items, unless the unlocking skill is in the imported loadout

Skills are applied with the receiver's available skill points. If that is not enough, the summary reports a partial skill import.

By default the perk deck is switched, but local perk progress stays.

## Relax requirements

The optional toggle **Relax requirements** is off by default.

When enabled, import can skip cash, Continental Coins and level checks. Nothing is deducted. DLC and achievements are still required. Skill-unlock items still need the matching skill in the imported loadout.

With this option on, you can also choose:

- skills: spend available points, or force the imported skill set
- perk deck: keep local progress, or fill up to the imported rank

If all weapon slots are full, the mod still asks **Replace / Skip / Abort**.

## BeardLib customs

If the receiver has the same custom weapon, mask, melee, throwable, suit or gloves, those items apply normally.

If the custom content is missing, the item is skipped and listed in the preview and summary. The rest of the loadout still imports.

## Known limitations

These cases exist in the mod, but are hard to reproduce in a normal save. They were not fully play-tested before 1.0:

- **Unlock a weapon slot:** if no empty unlocked slot is free, but a locked slot still exists, import offers to buy the slot and the weapon with cash.
- **All slots full:** if every slot is occupied and no further slot can be bought, import asks **Replace / Skip / Abort**. Replace sells the chosen slot, then places the new weapon there.

Other current limitations:

- Some perk decks grant a throwable and select it automatically. After a perk switch, the imported throwable can be overwritten. This is planned for after 1.0.
- Mask cosmetics are not copied onto a mask the receiver does not own. If the same mask type is already owned, that owned mask is used.
- Category-by-category import, inventory buttons, shorter online codes and deeper BeardLib transfer are out of scope for 1.0.

## Share codes

Example prefix:

```text
LQS1:...
```

A complete vanilla loadout is typically a few hundred characters. Custom BeardLib IDs make the code longer, because those IDs cannot use the built-in vanilla catalog.

The **Check codec** button is only a diagnostic. It encodes and decodes a sample loadout and shows the code length.

## License

MIT
