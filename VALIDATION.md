# Validation — Apothic Enchanting slice 1

> **Historical (slice 1, retired `.hnmod` format, pin `1d63e0a`).** The SDK-v2
> migration at pin `7ec3f5b` is recorded in `notes.md` and `RECEIPT.md`; its
> in-game leg could not run (no author repo, no local fallback).

Pin **Horizon `1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9`** + horizon-mixins
**`5a64af938ec86b00d53d16a408aabc0038fb3e57`**. Every step ran through
`ports/tools/build-slot.sh` (`CARGO_INCREMENTAL=0`, no `--target-dir`, no bare
cargo).

## Ladder

| Step | Command (in a lease) | Result | Evidence |
|---|---|---|---|
| fmt | `cargo fmt --all --check` | clean | `target/` (lease log) |
| clippy | `cargo clippy --all-targets --locked --offline -- -D warnings` | **0 warnings** | `tools/fmt-clippy.sh` |
| unit tests | `cargo test --locked --offline` | **20 passed, 0 failed** | `target/` |
| stage | `python3 tools/horizon.py stage` | `stage_changed: true` | plan applied, 3 modules + 14 injections |
| check | `tools/ladder.sh check` | `cargo_exit 0`, **0 warnings** | `target/horizon-check.log` |
| embedded tests | `tools/ladder.sh test` | **22 passed, 0 failed** (1240 filtered) | `target/horizon-test.log` |
| build | `tools/ladder.sh build` | `cargo_exit 0` | `target/horizon-build.log` |
| package | `tools/package.sh` | `.hmod` + `.hnmod` + `horizon-mod check --kind native-mod` | `target/ladder/package-*.log` |
| e2e (default) | `tools/e2e-capture.sh e2e` | `PASS` + `EXIT:0` | `../_shared/evidence/apothic_enchanting/e2e.log` |
| e2e (selftest) | `SELFTEST=1 tools/e2e-capture.sh e2e-selftest` | `FAIL` + `EXIT:1` (fail-capable) | `…/e2e-selftest.log` |
| e2e (embedded) | `EMBEDDED=1 tools/e2e-capture.sh e2e-embedded` | `PASS` + `EXIT:0`; control `Unknown item`/`Unknown block type` | `…/e2e-embedded.log` |
| e2e logs gate | `check-e2e-logs.py apothic_enchanting --strict` | `logs=3 ok=3`, exit 0 | printed table |
| skills gate | `check-skills.py --notes ports/apothic_enchanting` | PASS | `notes.md` |
| upstream gate | `upstream_ready.py apothic_enchanting` | **blocked** (rank-4 assets; add-on parent not listed) | reported, not worked around |

## Test counts

- standalone `runtime.rs`: **20 tests**
  (`no_shelves_leave_the_base_quanta_and_one_clue`,
  `fifteen_bookshelves_reach_thirty_eterna`,
  `the_ladder_counts_the_lowest_cap_first`, `a_negative_quanta_block_lowers_quanta`,
  `every_stat_is_clamped_to_its_range`, `slots_zero_and_one_roll_within_their_bounds`,
  `an_empty_table_still_offers_three_levels`, `quanta_stretches_power_both_ways`,
  `power_is_held_between_one_and_two_hundred`, `arcana_guarantees_one_two_or_three_picks`,
  `extra_picks_stop_at_the_available_enchantments`,
  `level_up_chance_rises_then_stops_at_one`, `experience_for_a_level_matches_vanilla`,
  `experience_barriers_match_vanilla`, `a_players_total_points_come_from_level_and_progress`,
  `a_click_charges_the_levels_of_every_slot_up_to_it`,
  `a_click_needs_lapis_levels_and_an_offer`, `rarity_and_arcana_follow_the_legacy_tables`,
  `the_data_slots_carry_the_stats_and_the_offers`,
  `the_item_slot_holds_one_and_the_fuel_slot_only_lapis`).
- injected: **22** — the same 20 as `game::apothic_enchanting::tests::*` plus
  `game::apothic_enchanting_state::tests::{the_stat_files_carry_the_jars_numbers,
  only_the_tables_blocks_are_recognised}`.

## Artefacts

| File | Size | SHA-256 | Entries |
|---|---:|---|---:|
| `content/apothic_enchanting.hmod` | **6,226 B** | `4f8f395761074623f79146c1d218969ce49570cd2ccd5a4d9ddcfe48e4898dfc` | 16 |
| `apothic_enchanting.hnmod` | **27,594 B** | `8aa27ab9dde1989ee3c8ad5cb62b0ad9122418a630f7395700f7970d11200557` | 19 |

Both rebuilt by a second `tools/package.sh` with the **same hashes**
(reproducible). The `.hnmod` carries the built content at
`mixins/apothic_enchanting/data/apothic_enchanting-content.hmod` (the AE2
pattern) and `horizon-mod check --kind native-mod` accepts it.

## What the e2e shows (numbers from the logs)

- no shelves: `eterna=0 quanta=15 arcana=0 clues=1`; with a sword in the table
  `costs=1,2,3 xp=6,22,49` (the 1.5 floor);
- fifteen bookshelves: `eterna=30 costs=10,23,30 xp=159,1429,3868`; fourteen:
  `eterna=28 costs=10,21,28`; restored: 30; a second table with no shelves: 0;
- survival, level 30, 1395 points: a press with **no lapis** changes nothing
  (`ench=0`, points 1395); after three lapis, the first offer press gives
  `ench=2`, `lapis=2`, `points=1236` (exactly the 159 points the offer costs)
  and `level=28`, and the enchanted item then has `costs=0,0,0`;
- a vanilla enchanting table beside it answers `not an apothic enchanting table`
  and opens a vanilla `station` screen.
