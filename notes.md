# Apothic Enchanting — port notes (slice 1: the enchanting table)

Port of **Apothic Enchanting 1.6.4** (`Shadows-of-Fire/Apothic-Enchanting`),
Minecraft Java 1.21.1 NeoForge, from the exact ATM10 jar
`ApothicEnchanting-1.21.1-1.6.4.jar` — **5,422,885 B**, SHA-256
`aff9837f45c1c981d47a9e60b780c37a151ef881937faf5f72092895104c8bbb`
(`ports/_shared/licence-cache/`, kept as evidence). Upstream was read at branch
`1.21`, commit `3df39de4a564941b5b8856745467682ae8974e16` (= 1.6.4, the version
the pack ships) for behaviour only; the Rust is a clean-room rewrite and the jar
was not decompiled. `FINDINGS.md` records the inventory, the numbers and the
files read.

## Licence — read from the mod's own files, and it is not rank 0

- The jar's `META-INF/neoforge.mods.toml` says `license = "MIT License"`, and
  the upstream `LICENSE` is MIT (© 2024-2025 Stormraven Studios, LLC).
- The **same commit's `LICENSE_ASSETS`** says *“All Rights Reserved”* for the
  assets, and a content carry **is** the assets
  (`ARCHITECTURE.md` §8, ruling 2026-11-10 — the `refurbished_furniture` case).
- **Effective licence for this port: rank 4 — local-only forever, never
  published.** `audit_licences.py --mod apothic_enchanting` reads only the jar
  (which ships no licence file) and prints MIT; that is a *jar-only* reading and
  is not the port's rank. The ledger row should read
  `All Rights Reserved (assets; code MIT)`.
- This is the headline correction to the dispatch brief, which named MIT rank 0.
  The port work is unaffected (nothing publishes), but the record and any
  `upstream_ready.py` result must not claim publishability.

## Approach (from the pin's `docs/modpacks.md`)

- **Class `content`, tier `machines`**, add-on of Apothic (ledger row
  `apothic_enchanting`; `atm10-sources.csv` row `apothic_enchanting`).
  A machines mod is a block entity plus a menu/screen: the slice is a native
  port with a content half (the jar's table block, models, textures, lang,
  recipe, loot and tags), not a data-only carry.
- **Carry vs agent port:** the blockstate, both models, the three textures, the
  lang subset, the loot table and the recipe are carried from the jar
  (mechanical); the stat sweep, the offer levels, Quanta/Arcana, the experience
  model, the enchantment roll, the block entity, container, menu, screen and
  command are the agent port.
- **Why now:** the licence-first queue puts rank 0 first and this row was P0
  because its licence read MIT at the jar. The assets reservation (above) does
  not change the work, only the publishing bar.

## Slice 1 — the enchanting table

Upstream **replaces** vanilla's enchanting table block at runtime
(`BlocksMixin` redirects `Blocks.ENCHANTING_TABLE`), which a Horizon content mod
cannot do. The slice therefore registers
`apothic_enchanting:apothic_enchanting_table` (template
`minecraft:enchanting_table`) with its own block entity, content menu
`apothic_enchanting:enchanting_table` (2 slots, 7 data slots) and screen, and
implements the table's arithmetic:

- **Stats:** vanilla's 32 bookcase offsets, each read only when the block
  between is in `minecraft:enchantment_power_transmitter`; a shelf's Eterna,
  Quanta, Arcana and clues come from the jar's stat files for the three blocks
  that exist here (`amethyst_cluster` +1/−1, wither skull +10 Quanta, the eight
  `basic_skulls` +5 Quanta) and from `getEnchantPowerBonus × 2` (a vanilla
  bookshelf: 2 Eterna) otherwise; the **step-ladder** caps contributions by each
  block's own `maxEterna` (default 30), lowest caps first, and the record is
  clamped to 0..100, with base Quanta 15 and one clue.
- **Offers:** `round(eterna)` for slot 2, 60–80 % and 20–40 % for slots 1 and 0,
  each raised to its slot number; with no shelves the menu's 1.5 floor makes
  them **1/2/3**.
- **The roll:** `power = clamp(round(level × quanta_factor), 1, 200)`; the
  Arcana thresholds (0/25/75) guarantee one, two or three picks; `while
  nextInt(max(50, 1.15 × level)) <= level` adds picks with the level halving;
  weights are re-binned by `LegacyRarity` and re-weighted by the `Arcana` table;
  incompatible enchantments drop out; each level then has the
  item-enchantability chance to rise by one. The pool and the per-level minimum
  power come from the game's own `Enchantments` registry (vanilla data as the
  oracle), never from a copied table.
- **The press:** needs `lapis >= slot + 1` and `level >= max(slot + 1, offer)`;
  spends the lapis, applies the enchantments, and charges
  `Σ xpForLevel(level − i) − 1` **points**, queued and run one tick later
  through the console (`native_run_command`), the only surface that takes
  experience here.

### Slice boundary and gaps

**In:** the table block and item, its carried content, the block entity, the
2-slot container and menu with slot rules, the screen with the three offers and
the stats line, the offer press and the enchantment roll, the XP charge, and
`/apothic_enchanting stats <x> <y> <z>`.

**Out (gaps, not silently dropped):**

- **The 24 shelves, the library, filtering/treasure/geode shelves** — their
  blocks are not carried, so their stats never apply. The engine's shelf table
  and step-ladder are implemented and unit-tested, and three vanilla blocks use
  it, but no Apothic shelf exists in game yet.
- **The Raven table** (`raven_enchanting_table`, manual Eterna/Quanta/Arcana) —
  a separate menu with extra data; a later slice.
- **The vanilla table is not replaced** (no block-substitution API). A vanilla
  enchanting table stays vanilla; the e2e keeps one as a control.
- **The player's `max_eterna` attribute** (Apothic Attributes) is absent: no
  attribute API at this pin, so the table's own Eterna is used.
- **The client book/renderer**: the jar's `enchanting_table_book` model and GUI
  texture are not drawn; the offers are text on Horizon's panel. No particles,
  sounds, or the `EnchantedTrigger` advancement (carried data would be inert).
- **The mod's 21 enchantments, infusion, reforging/salvaging, tomes, discs,
  ender leads** — untouched.
- **No hopper filtering** beyond the container's `inputs`; `container_accepts`
  is pending, so a hopper can put a non-lapis item in the fuel slot (the menu
  slot rules stop players only).
- **Config** (upstream has none for the table's numbers) — none needed.
- Book enchantments: upstream's `isPrimaryItemFor` check means a plain
  `minecraft:book` is not a primary item for any enchantment, so it rolls
  nothing; that is upstream behaviour reproduced, not a port gap.

### Deviations

1. **A new block, not a replacement** (above), with its own menu type; the
   vanilla table's menu is untouched.
2. **Experience is charged one tick later** through the console, because
   `native_run_command` refuses inside a player's hook and no helper takes
   points.
3. **The menu's offers live in data slots** (7 of them: Eterna, Quanta, Arcana,
   clues, three costs), recomputed on open and on every menu click, instead of
   NeoForge packets.
4. **The screen's offer rows are the buttons** (`native_screen_click` → menu
   button); the jar's three-button layout is reproduced as text rows.
5. **The command** `/apothic_enchanting stats` is added for the harness and
   players; upstream has none.

## Verification (see `VALIDATION.md` and `../_shared/evidence/apothic_enchanting/`)

- `cargo test`: **20 passed**; embedded in the game crate: **22 passed**
  (`game::apothic_enchanting::*` 20 + `game::apothic_enchanting_state::*` 2).
- `horizon.py check`: `cargo_exit 0`, **0 warnings**; `build`: `cargo_exit 0`.
- **14 stamped injections, 0 unstamped** (`horizon-mixin.toml`).
- `.hmod` **6,226 B**, `4f8f3957…8dfc`, 16 entries, `no code`;
  `.hnmod` **27,594 B**, `8aa27ab9…0557`, 19 entries, reproducible on a second
  `tools/package.sh` run.
- e2e: default leg `PASS + EXIT:0`, embedded leg (no `--dev-mod`) `PASS +
  EXIT:0` with the unusable-`.horizon-cache` control showing the ids unknown,
  and `SELFTEST=1` `FAIL + EXIT:1`. `check-e2e-logs.py --strict`: 3/3.
- `upstream_ready.py apothic_enchanting`: **blocked**, for two structural
  reasons this slice cannot fix — the rank-4 assets licence (never publishable)
  and the add-on gate (`required parent(s) __manual__`, i.e. Apotheosis, are not
  in the registry; see `refinedstorage_quartz_arsenal` #498 and
  `mysticalagradditions`). It is reported, not worked around.

## Top-up gate slice (2026-12-16, pin 7ec3f5b) — audit-close, no bump

Gate first (logs in `ports/_shared/evidence/apothic_enchanting/gate-*.log`):
this file has **no `## Next slice` section** (tail is Verification above), so
the scoped goal fell to the first workable row of the Slice boundary gaps
list quoted below. Licence: `licence-gate` → `assets-ARR only, code=MIT →
dispatchable; regenerate every asset (0 bytes from the jar)` exit 0;
`dispatch-gate` → `not on main: a first publication` exit 0 (title route
would be `Add` on a future publication; the assets-ARR regeneration duty
applies to any new art — the carried textures/models in `content/` are
jar-derived and must not be extended by copying more). Merge state:
`gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main`
→ 404 Not Found; `gh pr list -R horizon-rust/horizon-mods --search
apothic_enchanting` → `[]`. Author repo: none (`gh repo view
AdLf0208/apothic_enchanting` → Could not resolve; repo list contains only
`apothic_spawners`) → **Tier G skipped (no-repo)**, no repo created.
`gh-slice.sh route apothic_enchanting --kind full` →
`ROUTE_BACKEND=github`, `ROUTE_RATIONALE=full: GH primary (GH core 87%,
Circle remaining 29631/30000)`; `gh-slice.sh prepare` dies:
`horizon-mod.toml missing (not a slice port?)` exit 1.

**Recut verdict: refused, not mechanical.** Manifest re-measure: no root
`horizon-mod.toml`; `compatibility.json` names retired pin
`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9` + mixins
`5a64af938ec86b00d53d16a408aabc0038fb3e57`; delivered packages unchanged:
`.hnmod` 27,594 B `8aa27ab9…0557`, content `.hmod` 6,226 B `4f8f3957…8dfc`.
`repin-port.sh apothic_enchanting --bump patch --print-diff` →
`REFUSED: …/horizon-mod.toml does not exist`. This port is still the retired
legacy `.hnmod`+mixins format (`AGENT_MOD_STRUCTURE.md` §0), so every native
family below is gated behind the SDK-v2 migration first — that migration is
its own slice, not a pin flip.

Per-part verdicts against the pin `7ec3f5b` surface (`surface.json`:
854 hooks / 70 functions):

- Shelves/library/filtering/treasure/geode (gap line: “The 24 shelves, the
  library, filtering/treasure/geode shelves — their blocks are not carried,
  so their stats never apply”): `blocked(horizon-mod.toml root manifest
  absent — SDK-v2 migration prerequisite)`; post-migration the surface
  carries `hook:enchant_power_bonus` and `hook:enchantment_level_set`.
- Raven table (gap line: “a separate menu with extra data”):
  `blocked(horizon-mod.toml root manifest absent — SDK-v2 migration
  prerequisite)`.
- Player `max_eterna` attribute (gap line: “no attribute API at this pin”):
  declarations exist (`declare_attribute`/`modify_entity_attributes`) but no
  surface hook/function reads a live attribute value (0 `attribute_value`
  matches in hooks/functions) → `blocked(no live attribute-read helper)`.
- Hopper filtering (gap line: “`container_accepts` is pending”): still 0
  matches in `surface.json` → `blocked(container_accepts)`.
- Client book/renderer: no block-entity book renderer hook (book hooks are
  `player_edit_book*` only) → `blocked(block_entity_book_renderer)` plus the
  migration prerequisite.
- Vanilla table replacement: still no block substitution; the new
  `hook:enchantment_level_set` offer hook makes vanilla-table offers
  modifiable post-migration (recorded for the next slice, not landed here).

Baseline intact on unchanged bytes: `cargo test --locked --offline` →
`20 passed; 0 failed` (same count as Verification above);
`check-e2e-logs.py apothic_enchanting --strict` → `logs=3 ok=3` exit 0
(existing Nov legs: `PASS + EXIT:0`, `PASS + EXIT:0`, `FAIL + EXIT:1`);
`check-slice.py apothic_enchanting --strict` → exit 1, sole problem
`no horizon-mod.toml` (structural for this legacy port, same shape as the
content-only held ports). No version bump (nothing landed; next patch
unused — no registry entry exists). Artefact cleanup: deleted
`ports/apothic_enchanting/target/debug` (25M, this slice's cargo-test
output); no `~/.cache/horizon-e2e` export cache, no `native-<pin>-<hash>`
dirs, no `*.per-port` trees existed or were created; Nov ladder logs kept.

## SDK-v2 migration slice (2026-12-17, pin 7ec3f5b) — the retired bundle re-cut as one flat package

This is the slice the 2026-12-16 gate section's `## Next slice` proposed. It is
**migration-only**: no new family landed, because no in-game leg can run
(measured below), and an unproven family does not land.

**What was migrated.** The port was the retired `.hnmod` + `mixins/` +
plan/injection format. It is now one flat SDK-v2 `.hmod` at the pin's
`api = "0.2"`: root `horizon-mod.toml` (id, name, version `0.1.0`, side `both`,
`capabilities = ["registries"]`, `[native]` at `7ec3f5b` / mixins
`e59da909…`), `Cargo.toml` (only `horizon-mod-api` from `.horizon/sdk/api`),
`src/lib.rs` (one `impl Hooks`), `src/table.rs` (the Parts glue) and
`src/runtime.rs` **carried unchanged** (byte-identical: sha256
`88d6724326d3382c97f3ea12f6f94d09c576a806e109a66043d47236cfe47339`, `cmp`
against the retired `mixins/apothic_enchanting/runtime.rs`). `assets/` and
`data/` (15 files) moved from `content/` to the package root, byte-identical
to the retired content archive's entries. The retired fourteen injections are
now the SDK's typed surface: `block_entity`/`block_entity_container` →
`declare_block_entity_type` + `BlockEntityPart` + `block_container`;
`screen`/`screen_draw`/`screen_click`/`menu_button` → the `BlockEntityPart`
methods; `menu_clicked`/`menu_closed` → the Hooks methods; `menu_slot_rules` →
a `MenuPart`; `register_commands`/`perform_command` → the typed
`register_commands` + `run_mod_command`; `server_tick` → the Hooks
`server_tick`; `embedded_content` → nothing (one package carries both halves).
The SDK was materialised at `.horizon/sdk` from `ports/_shared/sdk/7ec3f5b`
(surface.json `1bb50067…b463`, sdk.json `01913d2f…66e6`, api crates identical,
`diff -rq` empty), `.horizon/` gitignored and never shipped.

**Measured no-repo fact and the resulting scope.** `gh-slice.sh route` →
`ROUTE_BACKEND=github`, `ROUTE_RATIONALE=github primary (pipeline order: 1
GitHub Actions, 2 Cloudflare Builds, 3 CircleCI; GH core 88%)`;
`gh-slice.sh prepare` → `ERROR: no author repo resolves for apothic_enchanting
(registry source + AdLf0208 lookup failed); record 'Tier G skipped (no-repo)'`,
then `clone of  (main) failed`, exit 1. No repo is ever created by a slice, and
`build-slot.sh`/`remote-slot.sh` are exit-77 stubs since 2026-12-15, so **no
in-game leg can run**: `tools/e2e.sh` is adapted to the one-package world
(`--dev-mod ports/apothic_enchanting`, root manifest and package, no embedded
`.hnmod`) but **was not run**, and no frame was captured or read.

### Gates and ladder (pin 7ec3f5b, rust 1.99.1)

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| registry main head | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **404 Not Found** — no entry, so `0.1.0` is unused |
| open PRs | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | `[]` (empty) |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0, `ROUTE_BACKEND=github`, GH primary, core 88 % |
| prepare | `gh-slice.sh prepare apothic_enchanting` | exit 1, no author repo → **Tier G skipped (no-repo)** |
| fmt | `cargo +1.99.1 fmt --check` | exit 0 |
| unit tests | `cargo +1.99.1 test --locked --offline` | exit 0, **23 passed, 0 failed** (20 runtime + 3 glue) |
| clippy | `cargo +1.99.1 clippy --all-targets --locked --offline -- -D warnings` | exit 0, 0 warnings |
| SDK check | `cargo +1.99.1 horizon-mod check` | exit 0: `Made for 7ec3f5b`, `portable`, 412 API items |
| fits | `cargo +1.99.1 horizon-mod fits --build 7ec3f5b` | exit 0: `7ec3f5b  made for` |
| package | `cargo +1.99.1 horizon-mod build` ×2 | exit 0 both; **byte-identical** `.hmod` 37,885 B sha256 `62d7238ab84719bc4ec82572a352a0af73e72ad50293c0b50442d7567cf03647`, 24 entries (no packed `Cargo.lock`) |
| e2e logs | `check-e2e-logs.py apothic_enchanting --strict` | exit 0, `logs=3 ok=3` — the three **November slice-1 legs**, kept as history, not re-run |
| slice gate | `check-slice.py apothic_enchanting --strict` | **exit 1**, `INCOMPLETE apothic_enchanting: no evidence dir repin-7ec3f5b/ (or repin-11cd443/)`: it requires e2e legs at the pin, which this slice cannot run (no repo, no fallback). Disclosed, not worked around. |
| skills | `check-skills.py --notes ports/apothic_enchanting --strict` | PASS |
| package verify | `verify-sdk-package.py apothic_enchanting` | 1/1 after the final rebuild (runtime byte-identical, tests/clippy/check/fits/skills all ok, no packed Cargo.lock) |

`fits` with no `--build` exits 2 (`nightly-2026-12-13-7ec3f5b has no SDK in
Horizon's releases list`): the nightly release carries only `sdk.json`, the
full SDK is the separate `sdk-7ec3f5b…` release, so the build must be named by
its 7-hex commit. With `--build 7ec3f5b` it resolves and passes.

### Deviations recorded by this slice

1. **The roll uses the pin's `enchant_randomly`, not the Apothic select.**
   Upstream's `selectEnchantment` (Arcana re-weighting, treasure flag, extra
   picks, enchantability level-up) needs enchantment **weights** and the
   **enchanting-table pool tag** read server-side; the pin exposes neither
   (`EnchantmentInfo` is `{id, max_level, curse}`; `enchantments`,
   `enchantment_min_cost` and `enchantment_supports` are `ClientSetup`).
   `ItemResource::enchant_randomly(host, level, power, pool)` is the supported
   server roll, so the glue feeds it the Apothic **power** (`quanta_factor` ×
   offer) and the `minecraft:in_enchanting_table` pool. The runtime keeps the
   whole Apothic algorithm unit-tested; only its weighting cannot be applied.
   Recorded as `blocked(no server-side enchantment weight/pool read)`.
2. **The readout keeps its slice-1 fields.** `/apothic_enchanting stats`
   prints the same keys as before (`eterna quanta arcana clues costs xp item
   ench lapis points level`); `ench=` was restored in the migration from the
   item's effective `minecraft:enchantments` component, because
   `tools/e2e.sh` asserts it.
3. **The command is typed.** `apothic_enchanting stats <pos:block_pos>` is
   registered through `Command::new`, so the dispatcher parses the position
   (the retired `perform_command` parsed three integers from text).
4. **The experience charge is unchanged**: queued at the press and run at
   `ServerTickEnd` through `host.commands().run_command("xp add <player>
   -<points> points")`, the only surface that takes points.

### Coverage (package families → level available this slice)

| Family | Status |
|---|---|
| table block, item, menu (2 slots / 7 data slots), screen, block entity | `tested` at unit/pack level (3 glue tests + `horizon-mod check`); in-game assertion `blocked(no-in-game-leg)` |
| stat sweep, step-ladder caps, base Quanta/clue, clamps | `tested` (runtime tests: `fifteen_bookshelves_reach_thirty_eterna`, `the_ladder_counts_the_lowest_cap_first`, `every_stat_is_clamped_to_its_range`, …) |
| the three offers and the 1.5 floor | `tested` (`slots_zero_and_one_roll_within_their_bounds`, `an_empty_table_still_offers_three_levels`) |
| Quanta factor, power clamp, Arcana picks, extra picks, level-up chance | `tested` in the runtime; not applied by the glue → `blocked(no server-side enchantment weight/pool read)` |
| press guards (lapis, level, offer), XP cost and total points | `tested` (`a_click_needs_lapis_levels_and_an_offer`, `a_click_charges_the_levels_of_every_slot_up_to_it`, `experience_for_a_level_matches_vanilla`, `a_players_total_points_come_from_level_and_progress`) |
| slot rules (item slot one, fuel lapis only) | `tested` (`the_item_slot_holds_one_and_the_fuel_slot_only_lapis`) |
| `/apothic_enchanting stats` readout | compiled and checked; in-game assertion `blocked(no-in-game-leg)` |
| the 24 shelves, library, filtering/treasure/geode shelves | `not ported` |
| Raven table | `not ported` |
| infusion, reforging/salvaging, tomes, discs, ender leads | `not ported` |
| the mod's 21 enchantments | `not ported` |
| vanilla table replacement | `not ported` (no block substitution; `hook:enchantment_level_set` is the post-migration route) |

### Artefacts and cleanup

| Artefact | State |
|---|---|
| `apothic_enchanting.hmod` (root) | **delivered**, 37,885 B, `62d7238a…3647`, 24 entries |
| `Cargo.lock` 10,070 B `05c2e7b0…27e9` | not packed (the registry needs none for an SDK-only package); moved to `target/legacy/Cargo.lock` |
| retired `.hnmod` 27,594 B `8aa27ab9…0557` (19 entries) | moved to `target/legacy/apothic_enchanting.hnmod` |
| retired content `.hmod` 6,226 B `4f8f3957…8dfc` (16 entries) | kept at `target/legacy/content/apothic_enchanting.hmod` |
| retired `mixins/` plan, `compatibility.json` (`1d63e0a`, mixins `5a64af93`), old tools, `rust-toolchain.toml` | moved under `target/legacy/`; `tools/` now holds only the adapted `e2e.sh` |
| build caches | `target/{debug,wasm32-unknown-unknown,horizon-mod}` and the fits scratch dirs are deleted after this slice; `target/legacy/` is kept as the historical bytes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: no author repo for a hosted pipeline and the local pipeline was removed 2026-12-15, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

## Next slice

**Family:** the shelves family on `hook:enchant_power_bonus` (a `BlockPart`
method at this pin: fields `pos`, `power`, `state`, `table_pos`), starting with
one shelf (e.g. `hellshelf`) plus its stat file, then the rest.
**Gap lines:** “The 24 shelves, the library, filtering/treasure/geode shelves
— their blocks are not carried, so their stats never apply” and, for the
vanilla table, “The vanilla table is not replaced (no block-substitution API)”
(attackable via `hook:enchantment_level_set`).
**Tier fit:** `machines` (content block + stat contribution through a Part;
the table's engine already consumes the shelf table).
**In-game assertion it would need:** in one offscreen `tools/e2e.sh` run,
place the table with a shelf beside it, `ctl chat "/apothic_enchanting stats
<x> <y> <z>"` parses a higher Eterna than the same table without the shelf, a
second shelf raises it again, and `SELFTEST=1` (expecting the lower number)
fails with `EXIT:1` naming the observed value.
**Blocker to resolve first:** the same no-repo/no-in-game-leg fact; without a
hosted pipeline the family would land unproven, which the parity rule forbids.

## Hellshelf slice (2026-12-17, pin 7ec3f5b) — the first shelf on `hook:enchant_power_bonus`

The slice the previous `## Next slice` proposed, scoped to what this host can
prove. **Subset, stated plainly:** one shelf (`hellshelf`) landed at unit/package
level; no in-game leg exists (no author repo, no local fallback), so nothing
in-game is claimed and the parity rows read `blocked(no-in-game-leg)`.

**Gates first** (logs in
`ports/_shared/evidence/apothic_enchanting/shelves-7ec3f5b/`):

- `licence-gate.py apothic_enchanting` → exit 0: `assets-ARR only, code=MIT ->
  dispatchable; regenerate every asset (0 bytes from the jar), never carry art`.
- `dispatch-gate.py apothic_enchanting` → exit 0: `licence -> assets-ARR only,
  code=MIT…`; `registry -> not on main: a first publication`.
- Registry main head: `gh api …/mods/apothic_enchanting.toml?ref=main` →
  **404 Not Found**; open PRs: `gh pr list -R horizon-rust/horizon-mods
  --search apothic_enchanting --state all` → empty. Version `0.1.0` is unused.
- Author repo: `gh repo view AdLf0208/apothic_enchanting` → `Could not resolve
  to a Repository`; the owner's list has only `apothic_spawners`. **No repo.**
- `gh-slice.sh route apothic_enchanting --kind full` → exit 0,
  `ROUTE_BACKEND=github`,
  `ROUTE_RATIONALE=GH queued: active 26 >= limit 20; Cloudflare ineligible
  (platform boundary: cannot run cargo ladder/Minecraft e2e); Sengi at capacity
  (active 8/8); Groundbox at capacity (active 4/4); BuildPulse fifth unavailable
  (API status probe failed (HTTP 401)); CircleCI token invalid/suspended`
  (`GH_CORE_PCT=85`).
- `gh-slice.sh prepare apothic_enchanting` → exit 1: `no author repo resolves
  for apothic_enchanting (registry source + AdLf0208 lookup failed); record
  'Tier G skipped (no-repo)'`, then `clone of  (main) failed`. **Tier G skipped
  (no-repo)**; nothing was created.

**What landed** (all re-derived from the jar and the upstream API, not the
name; `FINDINGS.md` has the read):

- **Content:** `apothic_enchanting:hellshelf` on the `minecraft:bookshelf`
  template (hardness 1.5, wood sounds), a 26.3 self-drop loot table, blockstate
  and models parenting vanilla's `minecraft:block/bookshelf` (0 bytes of jar art
  copied), the 26.3 item definition, the lang key and the `mineable/axe` tag;
  the creative tab lists it.
- **Code:** `HELLSHELF_STATS` (45, 3, 3, 0) and `enchant_power(stats) =
  eterna / 2` in `runtime.rs`; `src/shelf.rs`'s `ShelfPower` `BlockPart`
  answering `enchant_power_bonus` with `1.5`; the stat-file row in `table.rs`
  so the table's own sweep counts the shelf; the Part declared on the block.
- **e2e:** `tools/e2e.sh` gained the shelf phase (one Hellshelf → 3 Eterna /
  18 Quanta on a bare table, a vanilla bookshelf at the same spot → 2 as the
  differential, two Hellshelves → 6 / 21, removal → 0 / 15, and a `SELFTEST=1`
  inversion expecting the wrong 0 so it must exit 1). **Not run** (no leg).
- **Defect fixed:** the table's loot table was still in the 1.21.1 plural shape
  (`"conditions": [{"condition": "minecraft:survives_explosion"}]`), which 26.3
  silently evaluates false (every block drops nothing,
  `AGENT_MOD_STRUCTURE.md` §6). Both loot tables now carry the pool-level
  singular typed `"condition": {"type": "minecraft:survives_explosion"}`,
  matching a proven 26.3 port file (`actuallyadditions/…/breaker.json`). Its
  in-game drop assertion is `blocked(no-in-game-leg)` too.

### Ladder (local, under the no-repo exception; pin 7ec3f5b, rust 1.99.1)

No author repo exists, so the hosted workflow cannot run; the compile ladder is
the only reachable rung. `build-slot.sh`/`remote-slot.sh` are exit-77 stubs, so
these ran as plain cargo in the port with a per-port `target/` (no shared slot
cache is linked; nothing else writes this port).

| Step | Command | Result |
|---|---|---|
| red first | `cargo +1.99.1 test --locked --offline` with the new tests only | exit 101, `cannot find value HELLSHELF_STATS` (the expected red) |
| fmt | `cargo +1.99.1 fmt --check` | exit 0 |
| unit tests | `cargo +1.99.1 test --offline` | exit 0, **25 passed, 0 failed** (23 before; +2 shelf tests) |
| clippy | `cargo +1.99.1 clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** |
| SDK check | `cargo +1.99.1 horizon-mod check` | exit 0: `423 items of the API (5 Part kinds … 17 hooks …)`, `Made for 7ec3f5b`, `portable` |
| fits | `cargo +1.99.1 horizon-mod fits --build 7ec3f5b` | exit 0: `7ec3f5b  made for` |
| package ×2 | `cargo +1.99.1 horizon-mod build` twice, no `Cargo.lock` in the tree | exit 0 both, **byte-identical**: `apothic_enchanting.hmod` **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, **32 entries** |
| package verify | `python3 ports/tools/verify-sdk-package.py apothic_enchanting` | **1/1 verified**, exit 0 (tests 25, clippy 0, check/fits ok, no packed Cargo.lock) |

### Slice gates

| Gate | Result |
|---|---|
| `check-e2e-logs.py apothic_enchanting --strict` | exit 0, `logs=3 ok=3` — the three November slice-1 legs, kept as history, not re-run |
| `check-slice.py apothic_enchanting --strict` | **exit 1**: `no evidence dir repin-7ec3f5b/ … or hosted mirror`; it requires e2e legs at the pin (PASS/0 and FAIL/non-zero), which this host cannot run. Disclosed, not worked around. |
| `check-skills.py --notes ports/apothic_enchanting --strict` | PASS |
| `check-skills.py --vision` on the report and on this file | PASS |
| `check-skills.py --ci` on the report and on this file | PASS |

### Deviations recorded by this slice

1. **The hook answer is a unit bridge:** `eterna / 2` (1.5 for the Hellshelf),
   because the pin's `enchant_power_bonus` is `getEnchantPowerBonus` and
   `EnchantingStatRegistry` treats one power unit as two Eterna. A vanilla
   table truncates the sum, so one Hellshelf counts as one bookshelf there,
   while this port's table reads the stat file and gets the full 3. The hook
   answer's in-game effect on a vanilla table is `blocked(no-in-game-leg)` and
   its offers are random, so it has no deterministic in-game assertion yet.
2. **One shelf of 24.** The other 23 shelves (and the library/filters) stay
   `not ported`.
3. **Visuals are vanilla's bookshelf model** (assets-ARR: every asset must be
   regenerated, 0 bytes from the jar), so the Hellshelf looks like a vanilla
   bookshelf.
4. **No recipe carried:** upstream's needs `#c:bookshelves` and a
   regeneration-potion component the pin cannot match, and an uncrafted carried
   recipe is dead data. `not ported (recipe)`.
5. **The Hellshelf is a content block, not a machine:** it has no block entity
   or menu (upstream has none either).

### Coverage (package families → level available)

| Family | Status |
|---|---|
| Hellshelf block, item, stat row, hook answer | `tested` at unit/check level (`the_hellshelf_carries_the_jars_numbers`, `a_shelf_answers_the_power_hook_in_bookshelf_units`, `the_stat_files_carry_the_jars_numbers`); in-game assertion `blocked(no-in-game-leg)` |
| Hellshelf recipe | `not ported` (above) |
| the other 23 shelves, library, filtering/treasure/geode shelves | `not ported` |
| table, menu, screen, offers, press, command | unchanged from the sections above; in-game assertions `blocked(no-in-game-leg)` |
| vanilla table replacement | `not ported` (no block substitution) |

### Artefacts and cleanup

| Artefact | State |
|---|---|
| `apothic_enchanting.hmod` (root) | **delivered**, 41,645 B, `3c3c60df…1eb6`, 32 entries |
| previous root package 37,885 B `62d7238a…3647` | superseded by the rebuild (same tree + the shelf + the docs) |
| `Cargo.lock` | not packed; removed from the tree after the ladder (the registry needs none for an SDK-only package) |
| build caches | `target/debug`, `target/horizon-mod` and the fits scratch dirs deleted after this slice (sizes in the report); `target/legacy/` and the Nov ladder logs kept |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: no author repo for a hosted pipeline and the local pipeline was removed 2026-12-15, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the remaining shelves on the same path (the other 23 stat files:
`seashelf`, `deepshelf`, `endshelf`, `beeshelf`, `melonshelf`, `stoneshelf`,
`sightshelf`, `sightshelf_t2`, `filtering_shelf`, `treasure_shelf`,
`geode_shelf` and the infused variants), each a content block + stat row + the
same Part answer.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part).
**In-game assertion it would need:** the shelf phase already written into
`tools/e2e.sh` (readout Eterna/Quanta vs a vanilla-bookshelf differential,
`SELFTEST=1` inversion), plus a deterministic read of the hook's effect on a
vanilla table.
**Blocker to resolve first:** the no-repo/no-in-game-leg fact; without an
author repo (or a licensed fallback leg) every shelf lands at unit level only,
and the parity rule keeps the in-game rows blocked.

## Shelves top-up gate (2026-12-18, pin 7ec3f5b) — blocked(no-author-repo), no bump

The slice the previous `## Next slice` proposed (the remaining shelves), dispatched under the
hosted-only ruling. Nothing landed: no author repository exists, so the hosted pipeline cannot run,
and no local fallback leg is licensed in this slice. The delivered package is unchanged.

**Gate first** (logs in `ports/_shared/evidence/apothic_enchanting/topup-2026-12-18/`):

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| registry main head | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **404 Not Found** — no entry; `0.1.0` is delivered locally and unused upstream, so the next product version would be `0.2.0` |
| open PRs | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name` | `GraphQL: Could not resolve to a Repository` — the owner's 170 repos have only `apothic_spawners`/`dis_enchanting_table` in this family |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0, `ROUTE_BACKEND=groundbox`, `ROUTE_RUNNER_LABEL=groundbox-2vcpu-ubuntu-2404`, `ROUTE_RATIONALE=groundbox fourth … active 35 >= limit 20 …` |
| prepare | `gh-slice.sh prepare apothic_enchanting` | exit 1: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `clone of  (main) failed` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed
(`build-slot.sh`/`remote-slot.sh` are exit-77 stubs and the host-side toolchain ban applies), so there
is no red/green TDD cycle and no in-game leg. Per the hosted-only ruling the family is parked rather
than landed unproven: no code was edited, no version bumped (`apothic_enchanting.hmod` **41,645 B**,
`3c3c60df…1eb6`, manifest `0.1.0`).

**Shelf census recorded** (`…/shelf-census.md`; exact jar plus the 1.6.4 source read read-only and
deleted): 26 registered shelf blocks (27 blockstates; `infused_endshelf` is a dangling asset with no
block registration), 23 with stat files (hellshelf carried → 22 remain), 3 code-driven
(`filtering_shelf` books×0.5 power + books Arcana + enchantment blacklist, `geode_shelf` power 5 /
max 60 / quanta −15 / stability, `treasure_shelf` power 5 / max 70 / quanta −15 / arcana −15 /
treasure). The exact stat table is in the census file.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census ready; needs a hosted pipeline) |
| `filtering_shelf` (block entity, 6 book slots, blacklist) | `not ported` (machines sub-slice) |
| `geode_shelf`, `treasure_shelf` (stability / treasure flags) | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** no build artefacts were created (no cargo/rustc/rustfmt on this host, no
`target/` writes, no `~/.cache/horizon-e2e` export, no `native-<pin>-<hash>` dirs, no
`*.per-port` trees, no screenshot PNGs); the upstream analysis clone was deleted. The
gate logs and the census file are kept.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`
(readout Eterna/Quanta vs a vanilla-bookshelf differential, `SELFTEST=1`
inversion), plus a deterministic read of the hook's effect on a vanilla table.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up gate (2026-12-19, pin 7ec3f5b) — blocked(no-author-repo), no bump

The family the previous `## Next slice` proposed (the 22 remaining stat-file shelves plus the
three code-driven ones), dispatched under the hosted-only ruling. Nothing landed: no author
repository exists, so the hosted pipeline cannot run, and no local fallback leg is licensed in
this slice. The delivered package is unchanged.

**Gate first** (logs in `ports/_shared/evidence/apothic_enchanting/topup-2026-12-19/`):

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **404 Not Found** |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0, `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04`, `ROUTE_RATIONALE=github primary (… GH active 15/20, GH core 82%)` |
| prepare | `gh-slice.sh prepare apothic_enchanting` | exit 1: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `clone of  (main) failed` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed
(`build-slot.sh`/`remote-slot.sh` are exit-77 stubs and the host-side toolchain ban applies), so
there is no red/green TDD cycle and no in-game leg. The family is parked rather than landed
unproven: no code was edited, no version bumped (`apothic_enchanting.hmod` **41,645 B**,
`3c3c60df…1eb6`, manifest `0.1.0`).

**Census re-checked at the gate** (read-only, from the exact jar; `shelf-census-verify.log`):
26 `enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row matches the
2026-12-18 census (0 mismatches, Unicode minus normalised). 27 shelf blockstates
(`infused_endshelf` is the dangling asset with no block registration), 26 registered shelf
blocks, 3 code-driven (`filtering_shelf`, `geode_shelf`, `treasure_shelf`).

**Pin surface re-checked:** `hook:enchant_power_bonus` (`surface.json:14474`) and
`hook:enchantment_level_set` (`:14767`) are still present in
`ports/_shared/sdk/7ec3f5b/surface.json`, so the family is pin-workable and blocked only on the
pipeline.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf` (block entity, 6 book slots, blacklist) | `not ported` (machines sub-slice) |
| `geode_shelf`, `treasure_shelf` (stability / treasure flags) | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** no build artefacts were created (no cargo/rustc/rustfmt on this host, no `target/`
writes, no `~/.cache/horizon-e2e` export, no `native-<pin>-<hash>` dirs, no `*.per-port` trees,
no screenshot PNGs). The gate logs are kept.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up re-dispatch (2026-12-19, pin 7ec3f5b) — blocked(no-author-repo) again, no bump

The same shelf family was dispatched again; nothing landed. No author repository exists, so
the hosted pipeline cannot run, and no local fallback leg is licensed in this slice (host-side
toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered package is
unchanged. Fresh gate logs:
`ports/_shared/evidence/apothic_enchanting/topup-2026-12-19-redispatch/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and rank 4; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| open PRs | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04`, rationale: GH queued backlog ≥ 20, Cloudflare platform-ineligible, Sengi credits-exhausted, Groundbox at capacity, CircleCI token invalid |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates. Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set` (`:14767`).

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs (no cargo/rustc/rustfmt, no `target/`
writes, no `~/.cache/horizon-e2e` export, no `native-<pin>-<hash>` dirs, no `*.per-port` trees,
no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.


## Shelves top-up gate (2026-12-19 r3, pin 7ec3f5b) — blocked(no-author-repo), no bump

The shelf family was dispatched again; nothing landed. No author repository exists, so the
hosted pipeline cannot run, and no local fallback leg is licensed in this slice (host-side
toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered package is
unchanged. Fresh gate logs:
`ports/_shared/evidence/apothic_enchanting/topup-2026-12-19-r3/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and assets-ARR rank; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=groundbox`, `ROUTE_RUNNER_LABEL=groundbox-2vcpu-ubuntu-2404` (GH queued backlog 20, Cloudflare platform-ineligible, Sengi credits-exhausted, Groundbox ready 2/10) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-19-r3/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset). Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set` (`:14767`).

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up gate (2026-12-19 r4, pin 7ec3f5b) — blocked(no-author-repo), no bump

The shelf family was dispatched again; nothing landed. No author repository exists, so the
hosted pipeline cannot run, and no local fallback leg is licensed in this slice (host-side
toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered package is
unchanged. Fresh gate logs: `ports/_shared/evidence/apothic_enchanting/topup-2026-12-19-r4/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and assets-ARR rank; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04` (GH queued active 26 >= limit 20, Cloudflare platform-ineligible, Sengi credits-exhausted, Groundbox at capacity, CircleCI token invalid) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-19-r4/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset). Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set` (`:14767`).

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up gate (2026-12-19 r5, pin 7ec3f5b) — blocked(no-author-repo), no bump

The shelf family was dispatched again; nothing landed. No author repository exists, so the
hosted pipeline cannot run, and no local fallback leg is licensed in this slice (host-side
toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered package is
unchanged. Fresh gate logs: `ports/_shared/evidence/apothic_enchanting/topup-2026-12-19-r5/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04` (GH queued: circuit-open queue-stalled run 50474531464 age 1817s, backlog 34 >= 20; Cloudflare platform-ineligible; Sengi credits-exhausted; Groundbox quota-exhausted; CircleCI token invalid) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-19-r5/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset). Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set` (`:14767`).

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are still **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (no in-game leg can run: Tier G skipped (no-repo) for the hosted pipeline and no local fallback is licensed in this slice, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up gate (2026-12-21 r6, pin 7ec3f5b) — blocked(no-author-repo), no bump

The shelf family (the 22 remaining stat-file shelves plus the three code-driven ones) was dispatched
again; nothing landed. No author repository exists, so the hosted pipeline cannot run, and no local
fallback leg is licensed in this slice (host-side toolchain ban; `build-slot.sh`/`remote-slot.sh` are
exit-77 stubs). The delivered package is unchanged. Fresh gate logs:
`ports/_shared/evidence/apothic_enchanting/topup-2026-12-21/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and assets-ARR rank; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml/raw?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04` (GH queued: circuit-open queue-stalled run 50712533316 age 1816s; backlog 33 >= 20; Cloudflare platform-ineligible; Sengi credits-exhausted; Groundbox quota-exhausted; CircleCI token invalid) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-21/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset). Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set`.

**Harness inspected before any edit (owner screenshot ruling):** `tools/e2e.sh` launches the game
with `--offscreen` and has **no** `ctl screenshot` / `SHOT_DIR` capture. No leg ran in this slice
(blocked), so no capture call was added to unverified code; when a hosted pipeline exists, the
capture must be added to the same default e2e leg first, because the workflow's zero-PNG gate
fails a green in-game run without shots.

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are still **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (blocked(no-author-repo): no in-game leg ran this slice for the shelf family, Tier G skipped (no-repo) and no local fallback licensed, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up gate (2026-12-22 r8, pin 7ec3f5b) — blocked(no-author-repo), no bump

The shelf family was dispatched again; nothing landed. No author repository exists, so the
hosted pipeline cannot run, and no local fallback leg is licensed in this slice (host-side
toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered package is
unchanged. Fresh gate logs: `ports/_shared/evidence/apothic_enchanting/topup-2026-12-22/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and assets-ARR rank; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml/raw?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=github`, `ROUTE_RUNNER_LABEL=ubuntu-24.04` (GH circuit-open queue-stalled run 50945709917; backlog 42 >= 20; Cloudflare platform-ineligible; Sengi credits-exhausted; Groundbox quota-exhausted; CircleCI token invalid) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-22/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **0 mismatches**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset). Pin surface still carries `hook:enchant_power_bonus`
(`ports/_shared/sdk/7ec3f5b/surface.json:14474`) and `hook:enchantment_level_set`.

**Harness inspected before any edit (owner screenshot ruling):** `tools/e2e.sh` launches the game
with `--offscreen` and has **no** `ctl screenshot` / `SHOT_DIR` capture. No leg ran in this slice
(blocked), so no capture call was added to unverified code; when a hosted pipeline exists, the
capture must be added to the same default e2e leg first, because the workflow's zero-PNG gate
fails a green in-game run without shots.

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are still **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (blocked(no-author-repo): no in-game leg ran this slice for the shelf family, Tier G skipped (no-repo) and no local fallback licensed, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=github (ROUTE_DECISION backend=github kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up re-gate (2026-12-22 r9, pin 7ec3f5b) — blocked(no-author-repo), no bump

A respawn of the r8 top-up dispatch: re-run the pin-gated surface checks at `7ec3f5b` and record
them. **No product change** was expected or made. Fresh gate logs:
`ports/_shared/evidence/apothic_enchanting/topup-2026-12-22-r9/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and assets-ARR rank; the conservative pre-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml/raw?ref=main` | **404 File Not Found** |
| open PRs (GitHub mirror) | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` | empty |
| open MRs (GitLab) | `GET /projects/89912220/merge_requests?search=apothic_enchanting&state=opened` | `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=sengi`, `ROUTE_RUNNER_LABEL=sengi-basic-4-ubuntu-2404` (availability-aware: github at capacity 22/20, sengi 7/8 selected, groundbox quota-exhausted, circle token invalid, cloudflare platform-ineligible; `GH_CORE_PCT=93`) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)'`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so
there is no red/green TDD cycle and no in-game leg; the family is parked rather than landed
unproven (parity rule).

**Pin surface re-checked at `7ec3f5b`** (`ports/_shared/sdk/7ec3f5b/surface.json`, sha256
`1bb50067af03ad3f40321d0ac1657f14951696d43e3c790b3ffe9b9677d7b463`, surface hash
`04ed08b9683da208abe5d084cd486403`, schema 2): **854 hooks, 70 functions, 1,934 types, 244
traits, 2,031 handles, 6 parts**. `hook:enchant_power_bonus` is at `:14474` and
`hook:enchantment_level_set` at `:14767`; `container_accepts` still has **0** matches;
`attribute_value` appears only as two handle methods (`handle:LivingRef::attribute_value`,
`handle:UnspawnedMobRef::attribute_value`) and no hook/function; the book-related ids are
player/lectern/recipe-book only (no block-entity book renderer); `handle:ItemResource::enchant_randomly`
is present. The family is pin-workable and blocked only on the pipeline.

**Census re-verified at the gate** (read-only, exact jar, script kept at
`…/topup-2026-12-22-r9/shelf-census-verify.py`, log `shelf-census-verify.log`): 26
`enchanting_stats` files = 23 shelf rows + 3 vanilla-block rows; every shelf row equals the
2026-12-18 census (maxEterna/eterna/quanta/arcana/clues), **CENSUS_MISMATCHES=0**; **27** shelf
blockstates; `infused_endshelf` is the blockstate with no stat file and no code-driven class
(the dangling asset).

**Harness inspected before any edit (owner screenshot ruling):** `tools/e2e.sh` launches the game
with `--offscreen` (line 121) and has **no** `ctl screenshot` / `SHOT_DIR` capture. No leg ran in
this slice (blocked), so no capture call was added to unverified code; when a hosted pipeline
exists, the capture must be added to the same default e2e leg first, because the workflow's
zero-PNG gate fails a green in-game run without shots.

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table
textures are still **byte-identical to the jar's** entries (`apothic_side.png` 514 B
`d103a38c…f07f8`, `apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`),
and three lang values are copied verbatim from the jar's `en_us.json`. The licence gate calls
this port dispatchable only on the condition “regenerate every asset (0 bytes from the jar)”, so
those carried bytes must be regenerated in a future hosted slice before any publication; this
slice cannot rebuild the package.

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census verified; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |

**Cleanup:** this dispatch created only the gate logs and the census script/log (no
cargo/rustc/rustfmt, no `target/` writes, no `~/.cache/horizon-e2e` export, no
`native-<pin>-<hash>` dirs, no `*.per-port` trees, no screenshot PNGs).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (blocked(no-author-repo): no in-game leg ran this slice for the shelf family, Tier G skipped (no-repo) and no local fallback licensed, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=sengi (ROUTE_DECISION backend=sengi kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Shelves top-up re-gate (2026-12-24, pin ee172b7) — blocked(no-author-repo), no bump

The shelf family was dispatched again under `opencode-go/hy4-flash`; nothing landed. No author
repository exists, so the hosted pipeline cannot run, and no local fallback leg is licensed in this
slice (host-side toolchain ban; `build-slot.sh`/`remote-slot.sh` are exit-77 stubs). The delivered
package is unchanged. Fresh gate logs:
`ports/_shared/evidence/apothic_enchanting/topup-2026-12-24-ee172b7/`.

| Check | Command | Result |
|---|---|---|
| licence | `licence-gate.py apothic_enchanting` | exit 0: `assets-ARR only, code=MIT -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art` |
| dispatch | `dispatch-gate.py apothic_enchanting` | exit 0: `licence -> assets-ARR only, code=MIT`; `registry -> not on main: a first publication` |
| precheck (informational) | `precheck-mod.py apothic_enchanting` | exit 3: `DO NOT DISPATCH` — already `ported-partial` and ARR assets rank 4; conservative new-dispatch gate, while the brief's two gates above exit 0 |
| registry main head (GitHub mirror) | `gh api repos/horizon-rust/horizon-mods/contents/mods/apothic_enchanting.toml?ref=main` | **HTTP 404 Not Found** — no entry |
| registry main head (GitLab, authoritative) | `GET /projects/89912220/repository/files/mods%2Fapothic_enchanting.toml/raw?ref=main` | **404 File Not Found** |
| open PRs / MRs | `gh pr list -R horizon-rust/horizon-mods --search apothic_enchanting --state all` / GitLab `merge_requests?search=apothic_enchanting&state=opened` | empty / `[]` |
| author repo | `gh repo view AdLf0208/apothic_enchanting --json name,defaultBranchRef` | exit 1: `GraphQL: Could not resolve to a Repository with the name 'AdLf0208/apothic_enchanting'` |
| route | `gh-slice.sh route apothic_enchanting --kind full` | exit 0: `ROUTE_BACKEND=sengi`, `ROUTE_RUNNER_LABEL=sengi-basic-4-ubuntu-2404` (availability-aware least-utilization: github 14/20, sengi 2/8 selected; groundbox quota-exhausted; circle token invalid; cloudflare platform-ineligible; `GH_CORE_PCT=92`) |
| prepare | `gh-slice.sh prepare apothic_enchanting` | **exit 1**: `ERROR: no author repo resolves for apothic_enchanting … record 'Tier G skipped (no-repo)' — this helper creates NO repos`, then `ERROR: clone of  (main) failed` |
| package | delivered `apothic_enchanting.hmod` | unchanged: **41,645 B**, sha256 `3c3c60dff63351b465c8c55ebbef1bf2b4aeb613a26cefd2d8e5deba264a1eb6`, manifest `0.1.0` (still `7ec3f5b`/`26.3`; no re-cut without a proven product change) |

**Verdict: `blocked(no-author-repo)`.** No hosted run exists and no local build is licensed, so there is
no red/green TDD cycle and no in-game leg; the family is parked rather than landed unproven (parity rule).

**Pin surface re-checked at `ee172b7`** (`ports/_shared/sdk/ee172b7/surface.json`, hash
`c0dd0185d03c1947b1d5f98eeed24890`, schema 2): **961 hooks, 289 traits, 2,656 handles, 82 functions,
4 macros, 2,275 types, 6 parts, 16 capabilities, 3 behaviours**. `hook:enchant_power_bonus` is at
`:16730` and `hook:enchantment_level_set` at `:17023`; `container_accepts` has **0** matches. The family
is pin-workable and blocked only on the pipeline.

**Census re-verified at the gate** (`shelf-census-verify.py` / `shelf-census-verify.log`, read-only,
exact jar): 26 `enchanting_stats` files = 23 shelf rows + 3 vanilla rows, `CENSUS_MISMATCHES=0`;
27 shelf blockstates (`infused_endshelf` is the dangling asset with no stat file and no code-driven
class); 3 code-driven shelves (`filtering_shelf`, `geode_shelf`, `treasure_shelf`).

**Harness inspected before any edit (owner screenshot ruling):** `tools/e2e.sh` launches the game
with `--offscreen` (line 121) and has **no** `ctl screenshot` / `SHOT_DIR` capture. No leg ran in this
slice (blocked), so no capture call was added to unverified code; when a hosted pipeline exists, the
capture must be added to the same default e2e leg first, because the workflow's zero-PNG gate fails
a green in-game run without shots.

**Asset-licence duty re-checked (not fixed here):** the delivered package's three table textures are
still **byte-identical to the jar's** entries (`apothic_side.png` 514 B `d103a38c…f07f8`,
`apothic_top.png` 608 B `45cbb6d6…06e2`, `bottom.png` 285 B `da61f08c…5df9`), and three lang values
are copied verbatim from the jar's `en_us.json`. A future hosted slice must regenerate them
(0 bytes from the jar) before any publication; this blocked slice cannot rebuild the package.

### Final gates (this slice)

| Gate | Exit | Evidence |
|---|---:|---|
| `check-skills.py --notes ports/apothic_enchanting --strict` | 0 | Skills line present |
| `check-skills.py --vision <report>` / `--ci <report>` / `--cf <report>` | 0 | headless / `backend=sengi` / `CF: not-applicable` |
| `verify-sdk-package.py apothic_enchanting` | 0 | 1/1 on the unchanged delivered package |
| `check-e2e-logs.py apothic_enchanting --strict` | 0 | `logs=3 ok=3` (November history, not re-run) |
| `check-e2e-logs.py apothic_enchanting --strict --shots` | **1** | `shot-problems=2`: `NO-CAPTURE` (November harness has no screenshot call) and `NO-SHOTS` (no shots manifest for those historical green logs); no new in-game leg ran |
| `check-slice.py apothic_enchanting --strict` / `--strict --shots` | **1** | `INCOMPLETE apothic_enchanting: no evidence dir repin-ee172b7/ … or hosted mirror github-actions-probes/apothic_enchanting/run-*` |
| `publish.py` / `cf-slice.sh validate-release` | not run | no product change, no version to publish, no release artefact to validate |

### Coverage (this slice)

| Family | Status |
|---|---|
| the remaining 22 stat-file shelves | `not ported` (census re-verified, 0 mismatches; needs a hosted pipeline) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| shelf in-game assertion (readout vs vanilla-bookshelf differential, `SELFTEST=1`) | `blocked(no-in-game-leg)` |
| table, menu, screen, offers, press, command | unchanged; in-game assertions `blocked(no-in-game-leg)` |
| three jar-identical table textures, 3 verbatim lang values | `blocked(no-in-game-leg)` — regeneration duty outstanding |

**Cleanup:** this dispatch created no build artefacts (no cargo/rustc/rustfmt, no `target/` writes,
no `~/.cache/horizon-e2e` export, no `native-<pin>-<hash>` dirs, no `*.per-port` trees,
no screenshot PNGs). Only the gate/census logs and this section were written.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (blocked(no-author-repo): no in-game leg ran this slice for the shelf family, Tier G skipped (no-repo) and no local fallback licensed, so offscreen screenshots are unavailable), no frames, no visual claim
CI: backend=sengi (ROUTE_DECISION backend=sengi kind=full; no run dispatched: Tier G skipped (no-repo)); single backend: no other backend tried
Cloudflare validation in that blocked slice: not applicable (blocked(no-author-repo), no hosted pipeline, no product change or publication then; superseded by the 2026-12-25 publication below)

## Next slice

**Family:** the 22 remaining stat-file shelves (`basic_bookshelf`, `seashelf`,
`infused_seashelf`, `crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`,
`deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`,
`beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`,
`blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf`) plus the three
code-driven ones (`filtering_shelf` first among them, then `geode_shelf`,
`treasure_shelf`), each a content block + stat row + the same `ShelfPower` answer,
**after** regenerating the three jar-identical table textures and re-cutting the
manifest to `ee172b7`/`26.4.1`.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves —
their blocks are not carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part;
`filtering_shelf` also a block entity/container).
**In-game assertion it would need:** the shelf phase already in `tools/e2e.sh`,
extended to the next shelf: place `apothic_enchanting:seashelf` in a bookcase
position beside `apothic_enchanting:apothic_enchanting_table`, then
`ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=3`
(`quanta=15`, `arcana=3`); a vanilla `minecraft:bookshelf` at the same position
reads `eterna=2` (differential), two seashelves read `eterna=6`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Blocker to resolve first:** `blocked(no-author-repo)` — the owner must create
`AdLf0208/apothic_enchanting` (agents never create repos); with a hosted
pipeline the whole family can then be proven and packaged.

## Seashelf + assets regeneration slice (2026-12-24/25, pin ee172b7, manifest 0.1.1) — hosted green

The owner created `AdLf0208/apothic_enchanting` on 2026-12-24 and the slice ran the whole hosted
pipeline end to end. **Landed:** the Seashelf (`apothic_enchanting:seashelf`: content block + stat
row `SEASHELF_STATS(45, 3, 0, 3)` + `SeashelfPower` `BlockPart` + e2e phase), **six assets regenerated
procedurally** by `tools/gen_assets.py` (`--check` reproducible), and the screenshot capture added to
`tools/e2e.sh` in the same default leg. Manifest re-cut with
`ports/tools/repin-port.sh apothic_enchanting --bump patch --apply` to `0.1.1`, game `26.4.1`,
Horizon `ee172b7b26ebc080a62d0914363e5e3c4de68c84`, mixins `4b21053b491513f3991272cca1898e39889de06c`.

**Assets-ARR duty satisfied (0 jar-derived bytes):** the three table textures were replaced with
16x16 RGBA PNGs computed by `tools/gen_assets.py` (sha256 `59ce4d59…1835` side, `24bac151…626b` top,
`33d0d7f1…a20b` bottom), the table blockstate and both table models were rewritten as our own
JSON, and the three jar-verbatim lang values were rewritten (`Arcane Enchanting Table`, its desc,
`Infernal Bookshelf`). Audit (`…/slice-2026-12-24-ee172b7/jar-derived-bytes-audit.log`): 28 port
asset+data files checked, `byte-identical to any jar entry: 0`, `lang values identical to jar: 0`,
`JAR_DERIVED_ASSET_BYTES=0`. The Seashelf adds 7 own files (blockstate, block/item models, item
definition, block declaration, loot table; lang/creative-tab/axe-tag entries) and parents the vanilla
bookshelf model (no jar art).

**Hosted TDD cycle (Tier G primary, branch `test/github-actions-apothic_enchanting`):**
- **Red run** `51673922671`: ladder failure `EXIT:101` — `cannot find value SEASHELF_STATS` in
  `src/runtime.rs` (6 errors), e2e skipped (needs: ladder gate); mirrored in
  `ports/_shared/evidence/github-actions-probes/apothic_enchanting/run-51673922671/`.
- **Diagnostic runs** (launch/interaction fixes): `51679024309` (e2e `EXIT:3`: harness launch error
  was swallowed; added `ctl launch`/`wait-ready` diagnostics), `51692230255` (e2e `EXIT:1`: launch
  crash `sounds minecraft:wood is not a block` on the shelves' block declarations — fixed by letting
  both shelves inherit the `minecraft:bookshelf` template's sounds), `51696787618` (Seashelf phase
  PASSES: 3/15/3 and 6/15/6, vanilla bookshelf differential 2/15/0, removal 0/15/0; two frames
  captured; fails later at the survival menu open), `51707561674` (`ctl interact` error
  `block is 8.1 blocks away, out of reach (4.5)` — `ctl tp` is snapped back in survival; fixed by
  using the server `/tp @s` in `stand_near`).
- **Green run** `51709279690`: ladder **success** (`fmt EXIT:0`, `clippy EXIT:0` 0 warnings,
  `cargo test` **26 passed, 0 failed**, package build ×2 **byte-identical** `apothic_enchanting.hmod`
  **41,570 B** sha256 `d84c9af740553b97e5d26d2ac2edfbffb2438b9837dbe08e5ef4004481ae987b`,
  `cargo horizon-mod check EXIT:0` `for 26.4.1`, `fits EXIT:0` `ee172b7 made for`);
  e2e **success** (`E2E EXIT:0`, `PASS:` line), inverted `SELFTEST=1` leg **`E2E EXIT:1`** with
  `FAIL: SELFTEST: the Hellshelf gave 3 Eterna, expected the wrong 0 (selftest, must fail)`,
  `SHOT_GATE=PASS frames=4`. Mirror in
  `ports/_shared/evidence/github-actions-probes/apothic_enchanting/run-51709279690/`; branch head
  `c5e8b91cfd44bf36a780cf5ab8a71ceadd3362db`.
- **e2e assertions proven in game:** table bare/30 Eterna with 15 bookshelves/28 with 14, offers
  1/2/3 bare and 9,20,30 with shelves, Hellshelf 3/18 (6/21 for two), **Seashelf one = `eterna=3
  quanta=15 arcana=3 clues=1`, vanilla bookshelf differential at the same position = `eterna=2
  quanta=15 arcana=0`, two Seashelves = `eterna=6 quanta=15 arcana=6`, removal = `0/15/0`**,
  survival press enchants the sword (`ench=1`), spends one lapis (3→2) and charges 134 points
  (1395→1261, level 30→28), no-lapis press refused, enchanted item has no offers, vanilla table
  untouched (`screen: station`).

**Visual (read-open 4 frames, verdict recorded, PNGs deleted):** evidence
`ports/_shared/evidence/apothic_enchanting/shots-verdict-51709279690.txt` and
`…/shots-51709279690/shots-manifest.txt`; frames: `seashelf-table.png` (`e3bb20a1…facbf`, chat readout
`eterna=3 quanta=15 arcana=3`), `two-seashelves.png` (`362397a9…4eff2`, procedural table sigil visible,
readout `eterna=6 quanta=15 arcana=6`), `table-offers.png` (`2e6a5385…2043d`, "Arcane Enchanting Table"
menu with 2 slots and the sword; **disclosed gap:** the mod's `screen_draw` offer labels/stats line
are not visibly legible in this frame — parsed readout and post-press frame carry the proof),
`enchanted-sword.png` (`090d6e13…5fe1`, survival level 28 with `ench=1 lapis=2 points=1261 level=28`).
PNGs deleted locally after verdict + hashes (earlier failed-run frames also hashed in
`ports/_shared/evidence/SCREENSHOT-HASHES.txt` and deleted).

### Coverage (this slice)

| Family | Status |
|---|---|
| Seashelf block, item, stat row, hook answer (`SEASHELF_STATS`, `SeashelfPower`) | `tested` (unit `the_seashelf_carries_the_jars_numbers`, `the_stat_files_carry_the_jars_numbers`; in-game phase `== the Seashelf family…` 3/15/3, 6/15/6, removal) |
| three table textures + table blockstate/models regenerated (procedural) | `tested` (`gen_assets.py --check`, `JAR_DERIVED_ASSET_BYTES=0`, frames show the regenerated sigil) |
| Hellshelf family | `tested` in game (3/18, 6/21, differential 2/15) |
| table, menu, offers, press, command, XP charge | `tested` in game (green run 51709279690; offers/charge as parsed readout; offer row text rendering is a disclosed visual gap) |
| the remaining 21 stat-file shelves | `not ported` (one per-slice family at a time; census ready, `CENSUS_MISMATCHES=0`) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| vanilla table replacement | `not ported` (no block substitution; `hook:enchantment_level_set` route noted) |

**Upstream defects / fixes in this slice:** block declaration `sounds: "minecraft:wood"` is not a
valid block sound id and crashed the client at load (launch log `sounds minecraft:wood is not a
block`) — both shelf declarations now omit `sounds` and inherit `minecraft:bookshelf`'s wood sound.
Harness fixes: `ctl launch`/`wait-ready` failures are now surfaced; survival movement uses the
server `/tp @s` because the agent's `ctl tp` is snapped back in survival.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 4 frame(s), sha256 e3bb20a1ae532a87e79ab8bf6e0508707f079a05c04c44e1d2b050fd613facbf, 362397a92dac629a7bcea047cf89b4d3960046394ec090e01b4aed108784eff2, 2e6a538581ffcb752de1cb47b30bf94670ac067c68465b3493fce54596a2043d, 090d6e13b8c5d1ddeecf604d11476c2f0db78a2972f7f4fc7ad942a600f85fe1, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

**Published:** first publication **PR #4027** `Add apothic_enchanting 0.1.1`
(https://github.com/horizon-rust/horizon-mods/pull/4027, state OPEN; entry versions `['0.1.1']`;
release `apothic_enchanting-0.1.1`, asset `apothic_enchanting.hmod` 41,570 B sha256
`d84c9af740553b97e5d26d2ac2edfbffb2438b9837dbe08e5ef4004481ae987b`; credit
`https://github.com/Shadows-of-Fire/Apothic-Enchanting`, author `Shadows-of-Fire`). Cloudflare
release validation (`ports/tools/cf-slice.sh validate-release apothic_enchanting 0.1.1`) exited 0:

ROUTE_DECISION backend=cloudflare kind=release_validation_result mod=apothic_enchanting version=0.1.1 build=f67da216-8765-4c06-b843-0b53a314c175 trigger=push_event outcome=success version_id=ff015f39-eb22-47b7-8706-86c44b2e7fce sha256=d84c9af740553b97e5d26d2ac2edfbffb2438b9837dbe08e5ef4004481ae987b size=41570
BUILD_UUID=f67da216-8765-4c06-b843-0b53a314c175
VERSION_ID=ff015f39-eb22-47b7-8706-86c44b2e7fce
LIVE_VALIDATION=PASS mod=apothic_enchanting version=0.1.1 sha256=d84c9af740553b97e5d26d2ac2edfbffb2438b9837dbe08e5ef4004481ae987b size_bytes=41570
EXIT:0

## Next slice

**Family:** the next stat-file shelf batch after Seashelf — `basic_bookshelf`, `infused_seashelf`,
`crystal_seashelf`, `heart_seashelf`, `dormant_deepshelf`, `deepshelf`, `echoing_deepshelf`,
`soul_touched_deepshelf`, `echoing_sculkshelf`, `soul_touched_sculkshelf`, `endshelf`,
`pearl_endshelf`, `draconic_endshelf`, `beeshelf`, `melonshelf`, `stoneshelf`, `sightshelf`,
`sightshelf_t2`, `blazing_hellshelf`, `glowing_hellshelf`, `infused_hellshelf` (21 remaining), each a
content block + stat row + the same `ShelfPower` `BlockPart`, plus the three code-driven ones
(`filtering_shelf` first among them, then `geode_shelf`, `treasure_shelf`).
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves — their blocks are not
carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part; `filtering_shelf` also a
block entity/container).
**In-game assertion it would need:** extend the same `tools/e2e.sh` Seashelf phase to the next shelf,
e.g. `apothic_enchanting:deepshelf`: place it beside `apothic_enchanting:apothic_enchanting_table`,
then `ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=5 quanta=20 arcana=5 clues=1`
(jar row maxEterna 70, eterna 5, quanta 5, arcana 5), a vanilla `minecraft:bookshelf` at the same
position must read `eterna=2`, two deepshelves must read `eterna=10 quanta=25 arcana=10`, and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
**Also outstanding:** the `table-offers.png` visual gap — the mod's `screen_draw` offer labels and
stats line are not visibly drawn in the container screen frame; investigate and fix in the next slice.

## Deepshelf slice (2026-12-26, pin ee172b7, manifest 0.1.2) — hosted green

Resumed from the prior session cut off by a model usage limit: the manifest was already re-cut to
`0.1.2`, the tree carried the Deepshelf family and the run `51760695345` was green, but its
1-day-retention `e2e-shots` artifact had expired before mirroring (the 5 PNGs were captured on the
runner, `screenshot gate: 5 PNG frame(s)`, but the artifact was gone 24 h later). The same tree bytes
were re-prepared (`gh-slice.sh prepare`, branch head `b52e6e44c0e57bf6fec566ec3262c24d7dc19abc`) and
re-dispatched as **run `51931151789`** (push-triggered, same package sha256 `f29ecd61…c9cf`), which
completed `success` with fresh shots and was mirrored.

**Landed in 0.1.2:**
- **Deepshelf (`apothic_enchanting:deepshelf`, "Abyssal Bookshelf"):** content block on the
  `minecraft:bookshelf` template (hardness 1.5, inherited bookshelf sounds), with blockstate,
  block/item models, item definition, block declaration, loot table, axe tag, creative tab and lang
  entries; `DEEPSHELF_STATS(70, 5, 5, 5)` in `src/runtime.rs` (jar `enchanting_stats/deepshelf.json`,
  maxEterna 70, eterna 5, quanta 5, arcana 5, clues 0), `DeepshelfPower` `BlockPart` in
  `src/shelf.rs` (enchant power `eterna / 2 = 2.5`), stat row in `src/table.rs`, unit test
  `the_deepshelf_carries_the_jars_numbers`, and the e2e Deepshelf phase.
- **Offer/stats rendering:** `src/table.rs` `screen_draw` now draws the three offer rows and stats
  line legibly in the container frame — the 0.1.1 disclosed visual gap is closed (frame
  `table-offers.png` shows `9 (134 xp)`, `20 (1042 xp)`, `30 (3868 xp)` and `E 30  Q 15  A 0`).
- **Manifest:** `version = "0.1.2"`, description names three carried shelves (Hellshelf, Seashelf,
  Deepshelf); pin `ee172b7b26ebc080a62d0914363e5e3c4de68c84` / mixins
  `4b21053b491513f3991272cca1898e39889de06c`, game `26.4.1`; 44 entries, no jar-derived bytes added
  (Deepshelf reuses the vanilla bookshelf model like Hellshelf/Seashelf).

**Hosted TDD cycle (Tier G primary, branch `test/github-actions-apothic_enchanting`):**
- **Red run** `51760207548`: ladder failure `EXIT:1` — `cargo fmt --check` diff in `src/table.rs:247`
  (`draw.text(&stats, …)` not wrapped); e2e skipped (`needs: ladder`). Fixed formatting.
- **Green run** `51760695345`: ladder success, e2e `E2E EXIT:0` + `PASS:`, inverted `SELFTEST=1`
  `E2E EXIT:1`, package 45,506 B sha256 `f29ecd61…c9cf`; shots artifact expired before mirror.
- **Green run** `51931151789` (**current, mirrored**): ladder **success** — fmt `EXIT:0`, clippy
  `EXIT:0` **0 warnings**, `cargo test` **28 passed, 0 failed** (26 → 28 with the Deepshelf and stat
  tests), package build ×2 **byte-identical** (`BUILD_CMP=identical`, both sha256
  `f29ecd61ca2d0eb6a1959d1095aba3d0ce8fd111f07a136c160b18b9455fc9cf`), `cargo horizon-mod check
  EXIT:0` (`0.1.2`, native-mod, for `26.4.1`), `fits EXIT:0` (`ee172b7 made for`); e2e **success**
  (`E2E EXIT:0` + `PASS:`), inverted `SELFTEST=1` **`E2E EXIT:1`** with
  `FAIL: SELFTEST: the Hellshelf gave 3 Eterna, expected the wrong 0 (selftest, must fail)`,
  `SHOT_GATE=PASS frames=5`; mirror in
  `ports/_shared/evidence/github-actions-probes/apothic_enchanting/run-51931151789/`.

Package: `ports/apothic_enchanting/apothic_enchanting.hmod`, **45,506 B**, sha256
`f29ecd61ca2d0eb6a1959d1095aba3d0ce8fd111f07a136c160b18b9455fc9cf`, version inside `0.1.2`
(44 entries, deepshelf assets/data present).

**In-game assertions quoted from the green log (`e2e-human.log`):** Deepshelf one = `eterna=5
quanta=20 arcana=5 clues=1`, vanilla `minecraft:bookshelf` at the same position = `eterna=2
quanta=15 arcana=0`, two Deepshelves = `eterna=10 quanta=25 arcana=10`, removal = `0/15/0`;
Hellshelf 3/18 (6/21 for two), Seashelf 3/15/3 (6/15/6 for two), table 30 Eterna with 15 bookshelves
(28 with 14), offers 9/20/30 with xp 134/1042/3868, survival press `ench=2` lapis 3→2 points
1395→1261 level 30→28, no-lapis refused, vanilla table `station`.

### Coverage (this slice)

| Family | Status |
|---|---|
| Deepshelf block, item, stat row, hook answer (`DEEPSHELF_STATS`, `DeepshelfPower`) | `tested` (unit `the_deepshelf_carries_the_jars_numbers`, `the_stat_files_carry_the_jars_numbers`; in-game 5/20/5 clues=1, differential 2/15/0, two 10/25/10, removal 0/15/0) |
| table screen offer labels + stats line rendering | `tested` (frame `table-offers.png`: `9 (134 xp)`, `20 (1042 xp)`, `30 (3868 xp)`, `E 30  Q 15  A 0`) |
| Hellshelf family | `tested` in game (3/18, 6/21, differential 2/15) |
| Seashelf family | `tested` in game (3/15/3, 6/15/6, differential 2/15/0, removal) |
| table, menu, offers, press, command, XP charge | `tested` in game |
| the remaining 20 stat-file shelves | `not ported` (next slice) |
| `filtering_shelf`, `geode_shelf`, `treasure_shelf` | `not ported` |
| vanilla table replacement | `not ported` (no block substitution) |

Upstream defects fixed: none new this slice (Deepshelf reuses the bookshelf template and inherits
its sounds; no jar-derived asset bytes added).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 5 frame(s), sha256 86d6f97f02d139f85463a136953499c36e313f0827b67f2235e9a55188f2dc71, dc77324a9abb5abde5496f033dee342bf9e7c444c81986bd9c56c53f63594662, 64609ab2c0bbfef78835d0f610c3c3b078b516f4d62c37c7c0fbb48d9271467c, 40b12b61fe45cd414608dfb0412af30e9a9ff3313f8c45187aa73adc3fa3dcf5, d435ccfd69a20f967ecb370dfc23812b9859f13582f6e0512896169532fdf318, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Visual evidence recorded at `ports/_shared/evidence/apothic_enchanting/shots-verdict-51931151789.txt`
and `…/shots-51931151789/shots-manifest.txt`; all five frames were read-open against the parsed
assertions and the PNGs deleted locally (0 residual PNGs under the mod's evidence tree).

## Next slice

**Family:** the next stat-file shelf after Deepshelf — `infused_seashelf` (jar row maxEterna 60,
eterna 5, quanta 0, arcana 5, clues 0), then `crystal_seashelf`, `heart_seashelf`,
`dormant_deepshelf`, `echoing_deepshelf`, `soul_touched_deepshelf`, `echoing_sculkshelf`,
`soul_touched_sculkshelf`, `endshelf`, `pearl_endshelf`, `draconic_endshelf`, `beeshelf`,
`melonshelf`, `stoneshelf`, `sightshelf`, `sightshelf_t2`, `blazing_hellshelf`, `glowing_hellshelf`,
`infused_hellshelf` (20 remaining), plus the code-driven `filtering_shelf`/`geode_shelf`/
`treasure_shelf`.
**Gap line:** “The 24 shelves, the library, filtering/treasure/geode shelves — their blocks are not
carried, so their stats never apply”.
**Tier fit:** `machines` (content block + stat contribution through a Part; `filtering_shelf` also a
block entity/container).
**In-game assertion it would need:** extend the `tools/e2e.sh` Deepshelf phase to
`apothic_enchanting:infused_seashelf`: place it beside `apothic_enchanting:apothic_enchanting_table`,
then `ctl chat "/apothic_enchanting stats <x> <y> <z>"` must read `eterna=5 quanta=15 arcana=5 clues=1`
(jar row maxEterna 60, eterna 5, quanta 0, arcana 5, clues 0 on base quanta 15 / clues 1); a vanilla
`minecraft:bookshelf` at the same position must read `eterna=2 quanta=15 arcana=0`; two
`infused_seashelf` blocks must read `eterna=10 quanta=15 arcana=10`; removal returns to `0/15/0`; and
`SELFTEST=1` expecting 0 must fail with `EXIT:1`.
