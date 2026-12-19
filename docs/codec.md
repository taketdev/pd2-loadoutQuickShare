# LQS1 codec

Share codes look like:

```text
LQS1:<url-safe-base64>
```

Current export writes format `4`. Decode still accepts `2` and `3`.

## Format v4

1. `u8` format version (`4`)
2. `u16` section flags
3. Leftover string table for IDs that are not in the frozen vanilla catalog:
   - `u8` count
   - repeated: `u8` flags, `u8` length, raw ASCII bytes
   - flag bit 0: restore prefix `wpn_fps_`
4. Body fields in flag order

### ID encoding

Each ID is one of:

| Kind | Bytes | Meaning |
|------|--------|---------|
| `0` | `u8` | empty |
| `1` | `u8` + `u16` | index into `lua/Catalog.lua` |
| `2` | `u8` + `u8` | index into the leftover string table |

The catalog is a frozen list. New IDs may be appended later. Existing indices must not be reordered.

Unknown IDs, including BeardLib customs, stay in the leftover string table. If such an ID starts with `wpn_fps_`, only the suffix is stored.

### Skills block

- `u8` unlock count
- repeated: skill id + unlock level (`u8`, 1 or 2)

The old 15 subtree point bytes are omitted. Import uses the unlock list.

### Weapon block

- factory_id
- blueprint count (`u8`) + part ids
- cosmetics flag (`u8`): `0` none, `1` present then id/quality/bonus + wear (`u8`, wear*100)

Default parts of the weapon are omitted and restored on decode from the local weapon factory data.

### Mask block

- mask_id, pattern id, material id, color_a id, color_b id

### Defaults omitted in v4

- armor skin `none`
- suit variation `default`
- gloves `default`

Decode restores those defaults when the related section is present.

## Format v2 / v3

These versions keep the previous layout:

1. `u8` format version
2. `u16` section flags
3. Local string table:
   - `u16` count
   - repeated: `u8` length + raw ASCII bytes
4. Body fields; string fields are `u16` indices, `0` = empty

### Skills block

- 15 x `u8` subtree point totals
- From format v3: `u16` unlock count, then skill id + level

## Flags (bit index)

| Bit | Field |
|-----|--------|
| 0 | character |
| 1 | skills |
| 2 | specialization (deck u8, tier u8, skillset u8) |
| 3 | primary weapon |
| 4 | secondary weapon |
| 5 | melee |
| 6 | grenade |
| 7 | armor |
| 8 | armor_skin |
| 9 | mask |
| 10 | deployable |
| 11 | secondary_deployable |
| 12 | deployable amounts (2 x u8) |
| 13 | player_style |
| 14 | suit_variation |
| 15 | glove_id |
