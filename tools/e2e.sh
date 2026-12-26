#!/usr/bin/env bash
# In-game check for the Apothic Enchanting table slice, SDK-v2.
#
# One offscreen creative launch of the game carrying this port's single flat
# package (`--dev-mod ports/apothic_enchanting`: block, assets, data and code in
# one file), then in the Overworld on a platform:
#   1. the table places and reads zero Eterna with no shelves, and its three
#      offers are vanilla's 1/2/3;
#   2. fifteen bookshelves in vanilla's bookcase ring raise it to exactly 30
#      Eterna (the jar's `1 Eterna = 1 level`), with the base 15 Quanta and one
#      clue; removing one shelf drops it to 28 and putting it back restores 30;
#   3. a second table with no shelves stays at 0 — the sweep is positional;
#   4. a survival player at level 30 with a diamond sword and three lapis opens
#      the table's menu, sees a non-zero offer, presses it, and the sword gains
#      an enchantment, one lapis is spent and the experience drops by exactly
#      the points the offer costs (`MiscUtil.getExpCostForSlot`);
#   5. controls: no lapis refuses the press and loses nothing, an already
#      enchanted item has no offers, and a vanilla enchanting table beside it is
#      untouched and is not this table;
#   6. the Hellshelf family: one Hellshelf in a bookcase position raises the
#      bare table to exactly 3 Eterna and 18 Quanta, a vanilla bookshelf at the
#      same position gives 2 (the differential: the shelf answers its own stat
#      file, not vanilla's), a second Hellshelf reaches 6 Eterna and 21 Quanta,
#      and removing them returns to 0 and 15;
#   7. the Seashelf family: one Seashelf in a bookcase position raises the bare
#      table to exactly 3 Eterna, 15 Quanta and 3 Arcana (a vanilla bookshelf at
#      the same position reads 2 Eterna as the differential), two Seashelves
#      read 6 / 15 / 6, and removing them returns to 0 / 15 / 0.
#   8. the Deepshelf family: one Deepshelf raises the bare table to exactly
#      5 Eterna, 20 Quanta and 5 Arcana, a vanilla bookshelf at the same
#      position reads 2 (the differential), two Deepshelves read 10 / 25 / 10,
#      and removing them returns to 0 / 15 / 0.
#   9. in the same default leg, capture frames with `ctl screenshot` into
#      $SHOT_DIR (offscreen renderer keeps screenshots enabled), for read-open
#      visual verification against these parsed assertions.
#
# The Hellshelf's `enchant_power_bonus` answer for a *vanilla* table is not
# asserted here: the vanilla offers are random, so the hook's effect cannot be
# read deterministically; it is compiled and checked (`horizon-mod check`) but
# has no in-game assertion yet.
#
# SELFTEST=1 runs the same scenario but asserts the wrong Eterna: that must fail
# (exit 1), proving the assertions are not vacuous.
#
# CONTROL=1 first launches the same game **without** `--dev-mod`, where the
# table's ids must be unknown (the package is the only source of its content).
#
set -euo pipefail
trap 'echo "FAILED at line $LINENO: $BASH_COMMAND" >&2' ERR

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/apothic_enchanting
SHARED=$CLONE/ports/_shared/bin/horizon-ee172b7
CTL=${CTL:-$SHARED/horizon-ctl}
GAME=${GAME:-$PORT/target/horizon-cargo/fast/horizon-client}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.4.1}}
SOCK=${SOCK:-/tmp/opencode/apothic_enchanting-e2e.sock}
SELFTEST=${SELFTEST:-0}
CONTROL=${CONTROL:-0}
SHOT_DIR=${SHOT_DIR:-$PWD/e2e-shots}
LOG=${LOG:-}
mkdir -p "$SHOT_DIR"
if [ -n "$LOG" ]; then
    mkdir -p "$(dirname "$LOG")"
    exec > >(tee "$LOG") 2>&1
fi

TABLE=apothic_enchanting:apothic_enchanting_table
SHELF=apothic_enchanting:hellshelf
SEASHELF=apothic_enchanting:seashelf
DEEPSHELF=apothic_enchanting:deepshelf
SWORD=minecraft:diamond_sword
LAPIS=minecraft:lapis_lazuli
VANILLA=minecraft:enchanting_table
WORLD=ApothicEnchantingE2E
CONTROL_WORLD=ApothicEnchantingControl
LAUNCH_ARGS=(--dev-mod "$PORT")

[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/horizon-mod.toml" ] || { echo "missing package manifest: $PORT/horizon-mod.toml" >&2; exit 1; }
[ -f "$PORT/apothic_enchanting.hmod" ] || { echo "missing package: $PORT/apothic_enchanting.hmod" >&2; exit 1; }

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}"/apothic_enchanting-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
GAME_DIR=$SCRATCH/game
mkdir -p "$(dirname "$SOCK")" "$GAME_DIR"
rm -f "$SOCK"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
say() { echo "== $* =="; }
shot() { # capture a frame in the same default e2e leg (skip the inverted leg)
    local name=$1 target
    [ "$SELFTEST" = 1 ] && return 0
    target="$SHOT_DIR/$name.png"
    mkdir -p "$SHOT_DIR"
    ctl screenshot "$target" >/dev/null || fail "ctl screenshot $target failed"
    echo "  captured $target ($(stat -c %s "$target") B)"
}
count_item() { ctl inventory | jq -r --arg i "$1" '.counts[$i] // 0'; }
reply() { ctl messages 6 | jq -r '.chat[]' | tr '\n' '|'; }

info() { # x y z -> that table's readout, waiting for the fresh reply
    local at="@$1,$2,$3:" line i try
    for try in 1 2 3; do
        ctl chat "/apothic_enchanting stats $1 $2 $3" >/dev/null
        i=0
        while [ "$i" -lt 20 ]; do
            line=$(ctl messages 1 | jq -r '.chat[-1] // ""')
            case "$line" in
                *"$at"*) echo "$line"; return 0 ;;
            esac
            ctl wait 1 >/dev/null
            i=$((i + 1))
        done
    done
    echo ""
}
field() { # key [line]
    local line=${2:-$LINE}
    echo "$line" | sed -n "s/.* $1=\([^ ]*\).*/\1/p"
}

finish() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
    echo "E2E EXIT:$status"
    sleep 1
}
trap finish EXIT

launch() { # world [extra launch args...]
    local world=$1 out
    shift
    rm -f "$SOCK"
    if ! out=$("$CTL" --socket "$SOCK" launch \
        --game "$GAME" --world "$world" --seed 20261110 --creative --offscreen --wait \
        --game-dir "$GAME_DIR" --resources "$RES" "$@" 2>&1); then
        echo "ctl launch failed: $out" >&2
        [ -f "${SOCK}.log" ] && tail -60 "${SOCK}.log" >&2 || true
        fail "the game did not launch"
    fi
    if ! out=$(ctl wait-ready 180 2>&1); then
        echo "ctl wait-ready failed: $out" >&2
        [ -f "${SOCK}.log" ] && tail -60 "${SOCK}.log" >&2 || true
        fail "the game did not become ready"
    fi
    if grep -q "content mods not loaded" "${SOCK}.log" 2>/dev/null; then
        grep "content mods not loaded" "${SOCK}.log" >&2
        fail "the content mod did not load"
    fi
    ctl wait 10
}

stand_near() { # x y z -> beside the block, inside the bookcase ring so the
    # sight line is clear (the ring occupies radius 2 at the table's own y).
    # Use the server's /tp so a survival player actually moves (the agent's
    # `ctl tp` is snapped back by the server in survival).
    ctl command "tp @s $1.5 $(($2 + 1)) $(( $3 + 1 )).5" >/dev/null 2>&1 || ctl tp "$1.5" "$(($2 + 1))" "$(( $3 + 1 )).5" >/dev/null
    ctl look 180 20 >/dev/null
    ctl wait 10 >/dev/null
}

place_block() { # x y z block
    stand_near "$1" "$2" "$3"
    ctl command "setblock $1 $2 $3 $4" >/dev/null
    ctl wait 2 >/dev/null
    [ "$(ctl block "$1" "$2" "$3" | jq -r '.block // "unknown"')" = "$4" ] \
        || fail "the placed block at $1 $2 $3 is not $4"
}

hold_if_empty() { # a block whose template is enchanting_table opens its mod menu on use; make sure the hand is not empty
    local held
    held=$(ctl state 2>/dev/null | jq -r '.held.item // ""' 2>/dev/null || echo "")
    if [ -z "$held" ]; then
        ctl command "item replace entity @s hotbar.0 with minecraft:stick 1" >/dev/null 2>&1 || true
        ctl select 1 >/dev/null 2>&1 || true
        ctl wait 2 >/dev/null
    fi
}

open_menu() { # x y z -> opens the table's menu, retrying the click
    local attempt=1 slots reply
    while [ "$attempt" -le 3 ]; do
        stand_near "$1" "$2" "$3"
        hold_if_empty
        ctl look-at-block "$1" "$2" "$3" up >/dev/null 2>&1 \
            || ctl look-at "$1.5" "$2.5" "$3.5" >/dev/null 2>&1 \
            || ctl look 180 20 >/dev/null
        ctl wait 2 >/dev/null
        reply=$(ctl interact "$1" "$2" "$3" 2>&1 || true)
        echo "  interact attempt $attempt: $reply" >&2
        if ctl wait-for screen container --timeout 10 >/dev/null 2>&1; then
            slots=$(ctl screen | jq '[.slots[] | select(.slot >= 300)] | length' 2>/dev/null || echo 0)
            [ "$slots" = 2 ] && return 0
            echo "  the table menu shows $slots slots, expected 2" >&2
        else
            echo "  attempt $attempt: the table did not open a menu (screen=$(ctl state | jq -r '.screen // ""'))" >&2
        fi
        ctl close >/dev/null 2>&1 || true
        ctl wait 2 >/dev/null
        attempt=$((attempt + 1))
    done
    fail "the table did not open a menu (screen=$(ctl state | jq -r '.screen // ""'))"
}

clear_hand() { ctl command "clear @s" >/dev/null 2>&1 || true; ctl wait 2 >/dev/null; }

put_item() { # menu-slot item [count] -> through the menu, verified on the server
    local slot=$1 item=$2 count=${3:-1} attempt=1 src
    while [ "$attempt" -le 3 ]; do
        clear_hand
        ctl close >/dev/null 2>&1 || true
        ctl wait 2 >/dev/null
        ctl command "item replace entity @s hotbar.0 with $item $count" >/dev/null \
            || fail "cannot give $item"
        ctl select 1 >/dev/null || fail "cannot select the $item hotbar slot"
        ctl wait 4 >/dev/null
        open_menu "$X" "$Y" "$Z"
        # The server's menu window arrives a tick or two after the screen: a
        # click sent before it is dropped, which looks like a client-only move.
        ctl wait 10 >/dev/null
        src=$(ctl screen | jq -r --arg i "$item" \
            '[.slots[] | select(.slot < 36 and .item == $i) | .slot] | .[0] // ""' 2>/dev/null || true)
        [ -n "$src" ] || { ctl screen >&2; fail "$item is not in the inventory"; }
        ctl click-slot "$src" >/dev/null || fail "cannot pick up $item from slot $src"
        ctl wait 6 >/dev/null
        ctl click-slot "$slot" >/dev/null || fail "cannot place $item into table slot $slot"
        ctl wait 6 >/dev/null
        ctl close >/dev/null 2>&1 || true
        ctl wait 4 >/dev/null
        LINE=$(info "$X" "$Y" "$Z")
        case "$slot" in
            300) [ "$(field item "$LINE")" = "$item" ] && return 0 ;;
            301) [ "$(field lapis "$LINE")" = "$count" ] && return 0 ;;
        esac
        echo "  attempt $attempt did not land $item in slot $slot: $LINE" >&2
        attempt=$((attempt + 1))
    done
    fail "the table's slot $slot never took $item: $LINE"
}

offer_click() { # slot-index -> presses that offer row on the open screen
    local ui rect ox oy cx cy
    ui=$(ctl ui)
    rect=$(jq -c '[.widgets[] | select(.id == "slot-300") | .bounds][0]' <<<"$ui")
    [ "$rect" != null ] || { echo "$ui" >&2; fail "the table screen has no slot-300 widget"; }
    # Our screen places the item slot at 15, 47 (`native_screen`).
    ox=$(jq -r '.[0] - 15' <<<"$rect")
    oy=$(jq -r '.[1] - 47' <<<"$rect")
    cx=$(python3 -c "print(int($ox + 60 + 54))")
    cy=$(python3 -c "print(int($oy + 14 + 19 * $1 + 9))")
    echo "  pressing offer $1 at $cx,$cy"
    ctl click-at "$cx" "$cy" >/dev/null || fail "the offer press failed"
    ctl wait 8 >/dev/null
}

shelves() { # x y z -> places 15 of the ring's 16 bookcase positions
    local x=$1 y=$2 z=$3 dx dz dy n=0
    for dy in 0 1; do
        for dx in -2 0 2; do
            for dz in -2 0 2; do
                [ "$dx" = 0 ] && [ "$dz" = 0 ] && continue
                [ "$n" = 15 ] && continue
                place_block "$((x + dx))" "$((y + dy))" "$((z + dz))" minecraft:bookshelf
                n=$((n + 1))
            done
        done
    done
    echo "  placed $n bookshelves"
}

control_leg() { # the package is not loaded: the ids must be unknown
    say "control: the same game without --dev-mod"
    launch "$CONTROL_WORLD"
    arena
    ctl command "give @s $TABLE 1" >/dev/null || true
    ctl wait 3 >/dev/null
    local gave
    gave=$(reply)
    echo "  give: $gave"
    case "$gave" in
        *"Unknown item '$TABLE'"*) ;;
        *) fail "the control game knows the table item: $gave" ;;
    esac
    ctl command "setblock $X $Y $Z $TABLE" >/dev/null || true
    ctl wait 3 >/dev/null
    local placed name
    placed=$(reply)
    echo "  setblock: $placed"
    case "$placed" in
        *"Unknown block type '$TABLE'"*) ;;
        *) fail "the control game knows the table block: $placed" ;;
    esac
    name=$(ctl block "$X" "$Y" "$Z" | jq -r '.block // "unknown"')
    [ "$name" = "minecraft:air" ] || fail "the control game holds $name, so the block id was known"
    local readout
    readout=$(info "$X" "$Y" "$Z")
    echo "  readout: $readout"
    case "$readout" in
        *"not an apothic enchanting table"*) ;;
        *) fail "the control's readout did not report a missing table: $readout" ;;
    esac
    ctl quit >/dev/null 2>&1 || true
    sleep 2
}

arena() {
    PX=$(ctl state | jq -r '.player.position[0]' | cut -d. -f1)
    PZ=$(ctl state | jq -r '.player.position[2]' | cut -d. -f1)
    ctl command "fill $((PX-12)) 100 $((PZ-12)) $((PX+12)) 100 $((PZ+12)) minecraft:stone" >/dev/null
    ctl command "fill $((PX-12)) 101 $((PZ-12)) $((PX+12)) 110 $((PZ+12)) minecraft:air" >/dev/null
    ctl tp "$PX.5" 101 "$((PZ + 6)).5" >/dev/null
    ctl wait 10
    ctl command "gamerule spawn_mobs false" >/dev/null
    ctl command "gamerule spawn_monsters false" >/dev/null
    ctl command "kill @e[type=!minecraft:player]" >/dev/null
    ctl wait 20
    Y=101
    X=$PX;          Z=$((PZ + 2))      # the table under test
    CX=$((PX - 6)); CZ=$((PZ - 4))     # a table with no shelves
    VX=$((PX + 6)); VZ=$((PZ - 4))     # a vanilla enchanting table
}

if [ "$CONTROL" = 1 ]; then control_leg; fi

say "launch (offscreen renderer, with --dev-mod $PORT)"
launch "$WORLD" "${LAUNCH_ARGS[@]}"

say "an Overworld platform at y=100, away from the terrain"
arena

say "the table places and starts at zero Eterna with the base stats"
place_block "$X" "$Y" "$Z" "$TABLE"
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ -n "$LINE" ] || fail "the table has no block entity: the readout is not a table line"
[ "$(field eterna)" = 0 ] || fail "an empty table has Eterna $(field eterna): $LINE"
[ "$(field quanta)" = 15 ] || fail "the base Quanta is $(field quanta), expected 15: $LINE"
[ "$(field arcana)" = 0 ] || fail "an empty table has Arcana: $LINE"
[ "$(field clues)" = 1 ] || fail "the base clue count is $(field clues), expected 1: $LINE"
# No item, no offers: the menu computes them only for an enchantable item.
[ "$(field costs)" = "0,0,0" ] || fail "an empty table offers $(field costs): $LINE"

say "a second table with no shelves stays at 0 (the sweep is positional)"
place_block "$CX" "$Y" "$CZ" "$TABLE"
CLINE=$(info "$CX" "$Y" "$CZ")
echo "control table: $CLINE"
[ "$(field eterna "$CLINE")" = 0 ] || fail "the control table has Eterna: $CLINE"

say "with no shelves an enchantable item is offered vanilla's 1/2/3"
put_item 300 "$SWORD" 1
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ "$(field item)" = "$SWORD" ] || fail "the item slot did not take the sword: $LINE"
[ "$(field eterna)" = 0 ] || fail "the bare table gained Eterna: $LINE"
[ "$(field costs)" = "1,2,3" ] || fail "a bare table offers $(field costs), expected 1,2,3: $LINE"

say "fifteen bookshelves raise it to exactly 30 Eterna"
shelves "$X" "$Y" "$Z"
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ "$(field eterna)" = 30 ] || fail "15 bookshelves gave Eterna $(field eterna), expected 30: $LINE"
[ "$(field costs | cut -d, -f3)" = 30 ] || fail "the top offer is not 30: $LINE"
CLINE=$(info "$CX" "$Y" "$CZ")
[ "$(field eterna "$CLINE")" = 0 ] || fail "the shelf ring reached the other table: $CLINE"

say "removing one shelf drops it to 28; putting it back restores 30"
ctl command "setblock $((X + 2)) $Y $Z minecraft:air" >/dev/null
ctl wait 4 >/dev/null
[ "$(ctl block "$((X + 2))" "$Y" "$Z" | jq -r '.block')" = minecraft:air ] \
    || fail "the shelf at $((X + 2)) $Y $Z was not removed"
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ "$(field eterna)" = 28 ] || fail "14 shelves gave Eterna $(field eterna), expected 28: $LINE"
ctl command "setblock $((X + 2)) $Y $Z minecraft:bookshelf" >/dev/null
ctl wait 3 >/dev/null
LINE=$(info "$X" "$Y" "$Z")
[ "$(field eterna)" = 30 ] || fail "the restored shelf did not bring Eterna back: $LINE"

say "the Hellshelf family: one shelf gives its own 3 Eterna and 3 Quanta"
place_block "$((CX + 2))" "$Y" "$CZ" "$SHELF"
SLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $SLINE"
if [ "$SELFTEST" = 1 ]; then
    # The inverted expectation: the shelf must read 0 Eterna. It reads 3, so
    # this fails with the observed value, proving the assertion is alive.
    [ "$(field eterna "$SLINE")" = 0 ] || fail "SELFTEST: the Hellshelf gave $(field eterna "$SLINE") Eterna, expected the wrong 0 (selftest, must fail)"
fi
[ "$(field eterna "$SLINE")" = 3 ] || fail "one Hellshelf gave Eterna $(field eterna "$SLINE"), expected 3: $SLINE"
[ "$(field quanta "$SLINE")" = 18 ] || fail "one Hellshelf gave Quanta $(field quanta "$SLINE"), expected 18: $SLINE"

say "a vanilla bookshelf at the same position gives 2, not the shelf's 3 (differential)"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:bookshelf" >/dev/null
ctl wait 4 >/dev/null
BLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $BLINE"
[ "$(field eterna "$BLINE")" = 2 ] || fail "a vanilla bookshelf gave Eterna $(field eterna "$BLINE"), expected 2: $BLINE"

say "a second Hellshelf raises it to 6 Eterna and 21 Quanta"
ctl command "setblock $((CX + 2)) $Y $CZ $SHELF" >/dev/null
place_block "$CX" "$Y" "$((CZ + 2))" "$SHELF"
SLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $SLINE"
[ "$(field eterna "$SLINE")" = 6 ] || fail "two Hellshelves gave Eterna $(field eterna "$SLINE"), expected 6: $SLINE"
[ "$(field quanta "$SLINE")" = 21 ] || fail "two Hellshelves gave Quanta $(field quanta "$SLINE"), expected 21: $SLINE"

say "removing the shelves returns the table to 0 Eterna and 15 Quanta"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:air" >/dev/null
ctl command "setblock $CX $Y $((CZ + 2)) minecraft:air" >/dev/null
ctl wait 4 >/dev/null
SLINE=$(info "$CX" "$Y" "$CZ")
[ "$(field eterna "$SLINE")" = 0 ] || fail "the table kept Eterna after the shelves were removed: $SLINE"
[ "$(field quanta "$SLINE")" = 15 ] || fail "the table kept Quanta after the shelves were removed: $SLINE"

say "the Seashelf family: one shelf gives its own 3 Eterna, 15 Quanta and 3 Arcana"
place_block "$((CX + 2))" "$Y" "$CZ" "$SEASHELF"
SEALINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $SEALINE"
if [ "$SELFTEST" = 1 ]; then
    # Inverted assertion: the seashelf must read 0 Eterna; it reads 3.
    [ "$(field eterna "$SEALINE")" = 0 ] || fail "SELFTEST: the Seashelf gave $(field eterna "$SEALINE") Eterna, expected the wrong 0 (selftest, must fail)"
fi
[ "$(field eterna "$SEALINE")" = 3 ] || fail "one Seashelf gave Eterna $(field eterna "$SEALINE"), expected 3: $SEALINE"
[ "$(field quanta "$SEALINE")" = 15 ] || fail "one Seashelf gave Quanta $(field quanta "$SEALINE"), expected 15: $SEALINE"
[ "$(field arcana "$SEALINE")" = 3 ] || fail "one Seashelf gave Arcana $(field arcana "$SEALINE"), expected 3: $SEALINE"
shot "seashelf-table"

say "a vanilla bookshelf at the same position gives 2, not the Seashelf's 3 (differential)"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:bookshelf" >/dev/null
ctl wait 4 >/dev/null
SBLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $SBLINE"
[ "$(field eterna "$SBLINE")" = 2 ] || fail "a vanilla bookshelf gave Eterna $(field eterna "$SBLINE"), expected 2: $SBLINE"
[ "$(field arcana "$SBLINE")" = 0 ] || fail "a vanilla bookshelf gave Arcana $(field arcana "$SBLINE"), expected 0: $SBLINE"

say "a second Seashelf raises it to 6 Eterna, 15 Quanta and 6 Arcana"
ctl command "setblock $((CX + 2)) $Y $CZ $SEASHELF" >/dev/null
place_block "$CX" "$Y" "$((CZ + 2))" "$SEASHELF"
SEALINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $SEALINE"
[ "$(field eterna "$SEALINE")" = 6 ] || fail "two Seashelves gave Eterna $(field eterna "$SEALINE"), expected 6: $SEALINE"
[ "$(field quanta "$SEALINE")" = 15 ] || fail "two Seashelves gave Quanta $(field quanta "$SEALINE"), expected 15: $SEALINE"
[ "$(field arcana "$SEALINE")" = 6 ] || fail "two Seashelves gave Arcana $(field arcana "$SEALINE"), expected 6: $SEALINE"
shot "two-seashelves"

say "removing the Seashelves returns the table to 0 Eterna, 15 Quanta and 0 Arcana"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:air" >/dev/null
ctl command "setblock $CX $Y $((CZ + 2)) minecraft:air" >/dev/null
ctl wait 4 >/dev/null
SEALINE=$(info "$CX" "$Y" "$CZ")
[ "$(field eterna "$SEALINE")" = 0 ] || fail "the table kept Eterna after the Seashelves were removed: $SEALINE"
[ "$(field quanta "$SEALINE")" = 15 ] || fail "the table kept Quanta after the Seashelves were removed: $SEALINE"
[ "$(field arcana "$SEALINE")" = 0 ] || fail "the table kept Arcana after the Seashelves were removed: $SEALINE"

say "the Deepshelf family: one shelf gives its own 5 Eterna, 20 Quanta and 5 Arcana"
place_block "$((CX + 2))" "$Y" "$CZ" "$DEEPSHELF"
DEEPLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $DEEPLINE"
if [ "$SELFTEST" = 1 ]; then
    # Inverted assertion: the deepshelf must read 0 Eterna; it reads 5.
    [ "$(field eterna "$DEEPLINE")" = 0 ] || fail "SELFTEST: the Deepshelf gave $(field eterna "$DEEPLINE") Eterna, expected the wrong 0 (selftest, must fail)"
fi
[ "$(field eterna "$DEEPLINE")" = 5 ] || fail "one Deepshelf gave Eterna $(field eterna "$DEEPLINE"), expected 5: $DEEPLINE"
[ "$(field quanta "$DEEPLINE")" = 20 ] || fail "one Deepshelf gave Quanta $(field quanta "$DEEPLINE"), expected 20: $DEEPLINE"
[ "$(field arcana "$DEEPLINE")" = 5 ] || fail "one Deepshelf gave Arcana $(field arcana "$DEEPLINE"), expected 5: $DEEPLINE"
[ "$(field clues "$DEEPLINE")" = 1 ] || fail "one Deepshelf gave clues $(field clues "$DEEPLINE"), expected 1: $DEEPLINE"
shot "deepshelf-table"

say "a vanilla bookshelf at the same position gives 2, not the Deepshelf's 5 (differential)"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:bookshelf" >/dev/null
ctl wait 4 >/dev/null
DBLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $DBLINE"
[ "$(field eterna "$DBLINE")" = 2 ] || fail "a vanilla bookshelf gave Eterna $(field eterna "$DBLINE"), expected 2: $DBLINE"
[ "$(field arcana "$DBLINE")" = 0 ] || fail "a vanilla bookshelf gave Arcana $(field arcana "$DBLINE"), expected 0: $DBLINE"

say "a second Deepshelf raises it to 10 Eterna, 25 Quanta and 10 Arcana"
ctl command "setblock $((CX + 2)) $Y $CZ $DEEPSHELF" >/dev/null
place_block "$CX" "$Y" "$((CZ + 2))" "$DEEPSHELF"
DEEPLINE=$(info "$CX" "$Y" "$CZ")
echo "readout: $DEEPLINE"
[ "$(field eterna "$DEEPLINE")" = 10 ] || fail "two Deepshelves gave Eterna $(field eterna "$DEEPLINE"), expected 10: $DEEPLINE"
[ "$(field quanta "$DEEPLINE")" = 25 ] || fail "two Deepshelves gave Quanta $(field quanta "$DEEPLINE"), expected 25: $DEEPLINE"
[ "$(field arcana "$DEEPLINE")" = 10 ] || fail "two Deepshelves gave Arcana $(field arcana "$DEEPLINE"), expected 10: $DEEPLINE"

say "removing the Deepshelves returns the table to 0 Eterna, 15 Quanta and 0 Arcana"
ctl command "setblock $((CX + 2)) $Y $CZ minecraft:air" >/dev/null
ctl command "setblock $CX $Y $((CZ + 2)) minecraft:air" >/dev/null
ctl wait 4 >/dev/null
DEEPLINE=$(info "$CX" "$Y" "$CZ")
[ "$(field eterna "$DEEPLINE")" = 0 ] || fail "the table kept Eterna after the Deepshelves were removed: $DEEPLINE"
[ "$(field quanta "$DEEPLINE")" = 15 ] || fail "the table kept Quanta after the Deepshelves were removed: $DEEPLINE"
[ "$(field arcana "$DEEPLINE")" = 0 ] || fail "the table kept Arcana after the Deepshelves were removed: $DEEPLINE"

say "survival at level 30, the sword in the table and no lapis yet"
ctl command "gamemode survival" >/dev/null
ctl command "xp add @s 1395 points" >/dev/null
ctl wait 4 >/dev/null
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ "$(field item)" = "$SWORD" ] || fail "the item slot lost the sword: $LINE"
[ "$(field ench)" = 0 ] || fail "the sword arrived enchanted: $LINE"
[ "$(field lapis)" = 0 ] || fail "the fuel slot is not empty: $LINE"
[ "$(field points)" = 1395 ] || fail "the player is not at 1395 points: $LINE"
[ "$(field level)" = 30 ] || fail "the player is not at level 30: $LINE"

say "control: a press with no lapis is refused and loses nothing"
BEFORE_XP=$(field points)
open_menu "$X" "$Y" "$Z"
ctl wait 10 >/dev/null
shot "table-offers"
offer_click 0
ctl close >/dev/null 2>&1 || true
ctl wait 4 >/dev/null
LINE=$(info "$X" "$Y" "$Z")
echo "after the refused press: $LINE"
[ "$(field ench)" = 0 ] || fail "a press without lapis enchanted the sword: $LINE"
[ "$(field points)" = "$BEFORE_XP" ] || fail "a refused press charged experience: $LINE"

say "three lapis go into the fuel slot"
put_item 301 "$LAPIS" 3
LINE=$(info "$X" "$Y" "$Z")
echo "readout: $LINE"
[ "$(field lapis)" = 3 ] || fail "the fuel slot does not hold three lapis: $LINE"
[ "$(field points)" = 1395 ] || fail "the player left 1395 points: $LINE"

say "pressing the first offer enchants the sword and charges its own price"
OFFERS=$(field costs)
L0=$(echo "$OFFERS" | cut -d, -f1)
C0=$(echo "$(field xp)" | cut -d, -f1)
echo "offer 0: level $L0, $C0 points"
[ "$C0" -gt 0 ] || fail "offer 0 costs nothing: $LINE"
# The client's menu window id can trail the screen by a tick, and a press sent
# before it is dropped: press, read the server's table, and press again only
# when nothing changed.
attempt=1
while [ "$attempt" -le 3 ]; do
    open_menu "$X" "$Y" "$Z"
    ctl wait 10 >/dev/null
    offer_click 0
    ctl close >/dev/null 2>&1 || true
    ctl wait 4 >/dev/null
    LINE=$(info "$X" "$Y" "$Z")
    case "$(field ench "$LINE")" in
        ''|0) echo "  attempt $attempt: the press did not land: $LINE" >&2 ;;
        *) break ;;
    esac
    attempt=$((attempt + 1))
done
echo "readout: $LINE"
[ "$(field item)" = "$SWORD" ] || fail "the sword is gone: $LINE"
[ "$(field ench)" -ge 1 ] || fail "the sword gained no enchantment: $LINE"
[ "$(field lapis)" = 2 ] || fail "the press did not spend one lapis: $LINE"
[ "$(field points)" = "$((1395 - C0))" ] || fail "the charge was $((1395 - $(field points))) points, expected $C0: $LINE"
[ "$(field level)" -lt 30 ] || fail "the charge did not lower the level: $LINE"
[ "$(field costs)" = "0,0,0" ] || fail "an enchanted item still has offers: $LINE"
shot "enchanted-sword"

say "control: a vanilla enchanting table is untouched and is not this table"
place_block "$VX" "$Y" "$VZ" "$VANILLA"
VLINE=$(info "$VX" "$Y" "$VZ")
echo "vanilla readout: $VLINE"
case "$VLINE" in
    *"not an apothic enchanting table"*) ;;
    *) fail "the vanilla table answered as this table: $VLINE" ;;
esac
[ "$(ctl block "$VX" "$Y" "$VZ" | jq -r '.block')" = "$VANILLA" ] || fail "the vanilla table changed"
SCREEN=""
for attempt in 1 2 3 4; do
    stand_near "$VX" "$Y" "$VZ"
    ctl look-at "$VX.5" "$Y.5" "$VZ.5" >/dev/null 2>&1 || true
    ctl wait 6 >/dev/null
    ctl interact "$VX" "$Y" "$VZ" >/dev/null 2>&1 || true
    ctl wait 6 >/dev/null
    SCREEN=$(ctl state | jq -r '.screen // ""')
    case "$SCREEN" in
        station|*enchant*) break ;;
    esac
    echo "  attempt $attempt: the vanilla table opened '$SCREEN'" >&2
    ctl close >/dev/null 2>&1 || true
    ctl wait 2 >/dev/null
done
echo "vanilla enchanting table screen: $SCREEN"
case "$SCREEN" in
    station|*enchant*) ;;
    *) fail "the vanilla enchanting table opened '$SCREEN', not a station menu" ;;
esac
ctl close >/dev/null 2>&1 || true
ctl wait 3 >/dev/null

if [ "$SELFTEST" = 1 ]; then
    say "selftest: expect 20 Eterna under fifteen shelves (must fail)"
    LINE=$(info "$X" "$Y" "$Z")
    [ "$(field eterna)" = 20 ] || fail "SELFTEST: the table reads $(field eterna), so the check is alive (selftest, must fail)"
    echo "SELFTEST unexpectedly saw 20 Eterna"
    exit 0
fi

echo "PASS: the table reads 30 Eterna from fifteen bookshelves (28 with fourteen, 0 with none), offers vanilla's 1/2/3 with no shelves and 30 with them, enchants a sword on a pressed offer, spends one lapis and charges exactly that offer's experience; no lapis refuses, an enchanted item has no offers, a vanilla enchanting table is untouched, a Hellshelf gives its own 3 Eterna / 3 Quanta (6 / 21 for two), a Seashelf gives 3 Eterna / 15 Quanta / 3 Arcana (6 / 15 / 6 for two) and a Deepshelf gives 5 Eterna / 20 Quanta / 5 Arcana (10 / 25 / 10 for two) where a vanilla bookshelf gives 2 Eterna / 15 Quanta / 0 Arcana"
