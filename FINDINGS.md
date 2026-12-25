# Apothic Enchanting 1.6.4 — inventory and behaviour read

## The artefact first

| | |
|---|---|
| Jar | `ports/_shared/licence-cache/ApothicEnchanting-1.21.1-1.6.4.jar` |
| Size | **5,422,885 B** |
| SHA-256 | `aff9837f45c1c981d47a9e60b780c37a151ef881937faf5f72092895104c8bbb` |
| Entries | **847** files (6,287,166 B unpacked) |
| Version | `1.6.4` (`META-INF/neoforge.mods.toml`), Minecraft `1.21.1`, NeoForge `[21.1.187,)` |
| Licence (code) | `license = "MIT License"` in `neoforge.mods.toml`; upstream `LICENSE` is MIT, © 2024-2025 Stormraven Studios, LLC |
| Licence (assets) | upstream `LICENSE_ASSETS` at the same commit: **“Copyright (c) 2024-2025 Stormraven Studios, LLC — All Rights Reserved.”** |
| Required deps | `placebo` ≥ 9.9.0, `apothic_attributes` ≥ 2.4.0 (both libraries; neither is in the registry) |

**Licence consequence (recorded, not chosen):** the code is MIT (rank 0) but the
assets this content slice carries are ARR, so per `ARCHITECTURE.md` §8 (ruling
2026-11-10, `refurbished_furniture`) the port is **rank 4, local-only
forever** and is never published. `audit_licences.py --mod apothic_enchanting`
reads only the jar (which ships no licence file) and says MIT; the upstream
repository at the ported commit is the evidence for the assets.

Upstream source read for behaviour: branch **`1.21`**, commit
**`3df39de4a564941b5b8856745467682ae8974e16`** (= tag/branch tip `1.6.4`, the
version the pack ships), shallow clone at
`ports/_shared/upstream/apothic_enchanting/` (deleted after this file). No
decompilation: the jar's class files were not read.

## What the jar contains (families, not the name)

`assets/apothic_enchanting`: 35 blockstates, 80 block models, 55 item models,
92 block textures, 105 particle textures, 30 item textures, 12 GUI textures,
3 entity textures, 3 advancement icons, 10 language files.
`data/apothic_enchanting`: **61 recipes**, **35 block loot tables**, 27
`enchanting_stats` files, 24 advancements, **21 enchantments**, 7 block/item
tags, 4 jukebox songs, 2 damage types, 2 loot modifiers.
`data/minecraft` and `data/c` add tags (mineable/pickaxe and axe,
`bookshelf_books`, `c:bookshelves`); `data/neoforge` adds two global loot
modifiers.

The families the jar actually has (from the blockstates, models and lang):

| Family | Members |
|---|---|
| **enchanting tables** | `apothic_enchanting_table` (the cosmetic variant of the vanilla table), `raven_enchanting_table` (manual Eterna/Quanta/Arcana) |
| **shelves** (24) | `basic_bookshelf`, `hellshelf` + infused/blazing/glowing, `seashelf` + infused/crystal/heart, `deepshelf` + dormant/echoing/soul-touched, `echoing_sculkshelf`, `soul_touched_sculkshelf`, `endshelf` + infused/pearl/draconic, `beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`, `filtering_shelf`, `treasure_shelf`, `geode_shelf` |
| library | `library`, `ender_library` (a bookshelf-indexed storage block and its screen) |
| other blocks | `reforging_table`, `salvaging_table`, `prismatic_altar` |
| items | 12 tomes (`weapon/bow/pickaxe/…/scrap/improved_scrap/extraction`), `ender_lead` family, `inert_trident`, `prismatic_web`, `warden_tendril`, `infused_breath`, 4 music discs |
| data | 21 enchantments (its own), 27 stat files, infusion recipes, `LegacyRarity`/`Arcana` tables in code |

The **enchanting table is the vanilla table replaced at runtime**: `BlocksMixin`
redirects `Blocks.ENCHANTING_TABLE`'s constructor to `ApothEnchantingTableBlock`,
and the two registered tables are extra blocks with the same class, menus and a
book texture of their own (`BookTexturedTable`).

## Behaviour read (from `table/*.java`, `EnchantmentInfo`, `PowerFunction`, `asm/EnchHooks`)

**Stats (`EnchantmentTableStats.gatherStats`, `EnchantingStatRegistry`).** For
each of vanilla's 32 `BOOKSHELF_OFFSETS` (16 positions at |x| = 2 or |z| = 2,
at y and y+1), the block at `pos + (offset.x/2, offset.y, offset.z/2)` must be in
`minecraft:enchantment_power_transmitter` (air and similar); then the block at
`pos + offset` contributes:

- Eterna: its `enchanting_stats` file's `eterna`, or `getEnchantPowerBonus × 2`
  for a block with no file (a vanilla bookshelf: **2**);
- its cap `maxEterna` (default **30** when the file omits it);
- Quanta (default 0, may be negative), Arcana (0), clues (0);
- `allowsTreasure` / `providesStability` flags.

`Builder.build` starts at **Quanta 15, clues 1**, groups contributions by cap,
sorts ascending, and applies `eterna = min(cap, eterna + sum)` per group (a
contribution with cap ≤ 0 is added outright). The record then clamps Eterna,
Quanta and Arcana to **0..100** and clues to ≥ 0.

**Offers (`ApothEnchantmentHelper.getEnchantmentCost`, menu `slotsChanged`).**
`level = round(eterna)`; slot 2 = level; slot 1 = `round(level × U(0.6, 0.8))`;
slot 0 = `round(level × U(0.2, 0.4))`; each raised to at least its slot number
(so an empty table offers **1/2/3**). The menu floors Eterna at **1.5** ("as
vanilla does"). The player's own Eterna is `min(eterna, max_eterna attribute)`
— that attribute belongs to Apothic Attributes, which is not ported.

**The roll (`selectEnchantment`).**
`power = clamp(round(level × quanta_factor), 1, 200)`, where
`quanta_factor = 1 + quanta × (gaussian/3 clamped to ±1) / 100`, or
`1 + quanta × U(0,1)/100` for a stabilised table. Picks: one guaranteed at
Arcana ≥ 0, a second at **≥ 25** and a third at **≥ 75**; then
`while nextInt(max(50, (int)(level × 1.15))) <= level` picks another and halves
the level. Each pick is weighted by `Arcana.adjustWeight(weight)`, which maps a
vanilla weight to a legacy rarity (`>10` common, `>5` uncommon, `>2` rare, else
very rare) and looks the rarity up in the Arcana tier's row (0/10/20/30/40/50/
60/70/80/90/99). Incompatible enchantments are dropped after each pick
(`Enchantment.areCompatible`). Finally each chosen level has a
`min(0.80, enchantability/100)` (+ up to 0.20 more above 80: `3.5·ln(ench−80)/100`)
chance to rise by one.

`getAvailableEnchantmentResults` keeps one level per enchantment: the highest
level whose **minimum power** is ≤ `power` — the maximum is a flat **200**
(`PowerFunction.DefaultMaxPowerFunction`) — and the item must be a primary item
for it (`ItemStack.isPrimaryItemFor`). Books are not primary for anything.

**Cost and charge (`clickMenuButton`, `MiscUtil.getExpCostForSlot`).** A press
needs `lapis >= slot + 1` and `player.level >= max(slot + 1, offer)`
(creative skips both), spends `slot + 1` lapis, and charges
`Σ_{i=0..slot} xpForLevel(level − i) − 1` **experience points**, where
`xpForLevel` is vanilla's total points for a level. The item is replaced by its
enchantments applied; a book becomes an enchanted book; the sound is
`enchantment_table_use`.

**Stat files for blocks that exist at this pin** (the rest name the mod's own
shelves, which slice 1 does not carry):

| File | Blocks | maxEterna | eterna | quanta |
|---|---|---:|---:|---:|
| `basic_skulls` | skeleton/creeper/zombie/piglin head + walls | 0 | 0 | 5 |
| `wither_skull` | wither skeleton skull + wall | 0 | 0 | 10 |
| `amethyst_cluster` | `minecraft:amethyst_cluster` | 40 | 1 | −1 |

## Files read upstream

`table/EnchantmentTableStats.java`, `table/EnchantingStatRegistry.java`,
`table/ApothEnchantmentHelper.java`, `table/ApothEnchantmentMenu.java`,
`table/ApothEnchantingTableBlock.java`, `table/ApothicEnchantingTableBlock.java`,
`table/RavenEnchantingTableBlock.java`, `table/RavenTableStats.java`,
`table/Arcana.java`, `table/LegacyRarity.java`, `PowerFunction.java`,
`EnchantmentInfo.java`, `ApothEnchConfig.java`, `api/EnchantmentStatBlock.java`,
`mixin/BlockMixin.java`, `mixin/BlocksMixin.java`, `asm/EnchHooks.java`,
`util/MiscUtil.java`, plus the jar's `data/apothic_enchanting/enchanting_stats/`
and `assets/…/lang/en_us.json`.

## Where the rewrite differs

- **A new block, not a vanilla replacement.** Horizon content cannot replace
  `minecraft:enchanting_table`, so the port registers
  `apothic_enchanting:apothic_enchanting_table` with its own block entity, menu
  and screen; the vanilla table keeps vanilla behaviour (a control in the e2e).
- **The player's `max_eterna` attribute is absent** (Apothic Attributes is a
  library with no attribute API at this pin), so the table's own Eterna is used.
- **No attribute/tooltip client**: the screen draws the offers and the stats as
  text; the jar's book model and GUI texture are carried but not drawn.
- Shelves, the library, filters, reforging/salvaging, infusion, the mod's own 21
  enchantments, the tomes and the discs are **gaps** (slice 1 is the table).

## The Hellshelf family (read 2026-12-17 from the jar and the upstream API)

- `data/apothic_enchanting/enchanting_stats/hellshelf.json`:
  `{"block": "apothic_enchanting:hellshelf", "stats": {"maxEterna": 45,
  "eterna": 3, "quanta": 3, "arcana": 0}}` (no clues, no flags; a stat file's
  values replace the block's `EnchantmentStatBlock` defaults entirely).
- `assets/apothic_enchanting/blockstates/hellshelf.json`: one variant, three
  weighted block models (`hellshelf`, `_2`, `_3`) over a `cube_column` with a
  shared base texture. `models/item/hellshelf.json` parents the block model.
- `data/apothic_enchanting/loot_table/blocks/hellshelf.json`: plain self-drop
  with `survives_explosion`. `data/minecraft/tags/block/mineable/axe.json`
  lists every shelf.
- `data/apothic_enchanting/recipe/hellshelf.json`: 3x nether bricks (top and
  bottom rows), blaze rod, `#c:bookshelves` and a `minecraft:potion` carrying
  `minecraft:potion_contents` = regeneration. Not carried (see notes).
- `api/EnchantmentStatBlock` (read from upstream at the commit): it extends
  `IBlockExtension` and only *adds* stats beyond `getEnchantPowerBonus`;
  `EnchantingStatRegistry.getEterna` is `stats.eterna` when a stat file names
  the block, else `state.getEnchantPowerBonus(level, pos) * 2`. So a shelf's
  stat file wins over its power answer, and one unit of power is two Eterna.
- No block entity, no menu, no tick: a shelf is a plain full block whose whole
  behaviour is the stat contribution.
