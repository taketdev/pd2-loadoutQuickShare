# LQS1 codec

Share codes look like:

```text
LQS1:<url-safe-base64>
```

## Binary layout

1. `u8` format version (`3`, still decodes `2`)
2. `u16` section flags
3. Local string table:
   - `u16` count
   - repeated: `u8` length + raw ASCII bytes
4. Body fields in flag order (string fields are `u16` indices into the string table, `0` = empty)

### Flags (bit index)

| Bit | Field |
|-----|--------|
| 0 | character |
| 1 | skills (15 x u8 points; from v3 also unlock list) |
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

### Skills block

- 15 x `u8` subtree point totals (lobby-style summary)
- From format v3: `u16` unlock count, then pairs of skill id (`u16` str index) + unlock level (`u8`, 1 or 2)

### Weapon block

- factory_id (`u16` str index)
- blueprint count (`u8`) + part indices
- cosmetics flag (`u8`): `0` none, `1` present then id/quality/bonus + wear (`u8`, wear*100)

### Mask block

- mask_id, pattern id, material id, color_a id, color_b id (each `u16` str index)

## Why a local string table?

IDs are stored once and referenced by index inside the same code. That stays compact without depending on global `tweak_data` order (important when players have different BeardLib content).
