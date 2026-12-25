#!/usr/bin/env python3
"""Reproducibly generate the Apothic Enchanting port's own table assets.

The upstream assets are All Rights Reserved (`LICENSE_ASSETS`), so this port
carries **zero bytes** from the jar. Every pixel below is computed from its
coordinate and a fixed palette; every JSON file is written from a dict below.
No image, palette, model, blockstate or byte string from the jar is read. The
three generated 16x16 RGBA PNGs are pure procedural art in the same visual
family (arcane purple/crimson runes on dark wood and stone).

Usage:
    python3 tools/gen_assets.py            # write the six generated files
    python3 tools/gen_assets.py --check    # assert the on-disk bytes match
"""
import hashlib
import json
import os
import struct
import sys
import zipfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets", "apothic_enchanting")
TEX = os.path.join(ASSETS, "textures", "blocks", "tables")
JAR = os.path.join(
    os.path.dirname(ROOT),
    "_shared",
    "licence-cache",
    "ApothicEnchanting-1.21.1-1.6.4.jar",
)

# Fixed, original colour ramps (RGBA); none is copied from the jar.
WOOD_DARK = (44, 28, 20, 255)
WOOD_MID = (78, 48, 30, 255)
WOOD_LIGHT = (104, 66, 40, 255)
STONE = (56, 58, 74, 255)
STONE_HI = (76, 78, 98, 255)
RUNE = (128, 104, 222, 255)
RUNE_HI = (188, 172, 240, 255)
CRIMSON = (146, 36, 72, 255)
CRIMSON_HI = (184, 56, 96, 255)


def png(width: int, height: int, rows: list[list[tuple[int, int, int, int]]]) -> bytes:
    """Encode RGBA rows as a deterministic PNG (stdlib only)."""
    raw = b"".join(
        b"\x00" + bytes(channel for px in row for channel in px) for row in rows
    )

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def side() -> bytes:
    """Wood frame with a diagonal arcane band and rune knots (16x16)."""
    rows = []
    for y in range(16):
        row = []
        for x in range(16):
            edge = x in (0, 15) or y in (0, 15)
            plank = (x + 2 * y) % 5
            px = [WOOD_DARK, WOOD_MID, WOOD_MID, WOOD_LIGHT, WOOD_MID][plank]
            if edge:
                px = WOOD_DARK
            elif y in (7, 8):
                if (x + y) % 4 == 0:
                    px = RUNE_HI
                elif (x + y) % 2 == 0:
                    px = CRIMSON
                else:
                    px = STONE
            elif 3 <= x <= 12 and 3 <= y <= 12 and abs(x - y) <= 1:
                px = RUNE if (x + y) % 3 else RUNE_HI
            row.append(px)
        rows.append(row)
    return png(16, 16, rows)


def top() -> bytes:
    """Concentric arcane sigil on dark stone (16x16)."""
    rows = []
    for y in range(16):
        row = []
        for x in range(16):
            dx, dy = x - 7.5, y - 7.5
            d2 = dx * dx + dy * dy
            if x in (0, 15) or y in (0, 15):
                px = STONE
            elif abs(d2 - 30.25) < 2.2:
                px = RUNE_HI
            elif abs(d2 - 12.25) < 1.8:
                px = CRIMSON_HI if (x + y) % 2 else CRIMSON
            elif (x + y) % 7 == 0 and d2 < 42:
                px = RUNE
            elif (x - y) % 7 == 0 and d2 < 42:
                px = RUNE
            elif (x * 3 + y * 5) % 9 == 0:
                px = STONE_HI
            else:
                px = STONE
            row.append(px)
        rows.append(row)
    return png(16, 16, rows)


def bottom() -> bytes:
    """Alternating plank grain on dark wood (16x16)."""
    rows = []
    for y in range(16):
        row = []
        for x in range(16):
            band = (y // 4 + x // 5) % 3
            grain = (x * 2 + y * 3) % 7
            if y % 4 == 0:
                px = WOOD_DARK
            elif grain == 0:
                px = WOOD_LIGHT
            else:
                px = [WOOD_DARK, WOOD_MID, WOOD_MID][band]
            row.append(px)
        rows.append(row)
    return png(16, 16, rows)


GENERATED = {
    "textures/blocks/tables/apothic_side.png": side,
    "textures/blocks/tables/apothic_top.png": top,
    "textures/blocks/tables/bottom.png": bottom,
    # Our own blockstate and model descriptions: the table's 16x12 pedestal
    # wears the three procedurally generated textures above.
    "blockstates/apothic_enchanting_table.json": lambda: json_txt(
        {"variants": {"": {"model": "apothic_enchanting:block/apothic_enchanting_table"}}}
    ),
    "models/block/apothic_enchanting_table.json": lambda: json_txt(
        {
            "parent": "block/block",
            "textures": {
                "bottom": "apothic_enchanting:blocks/tables/bottom",
                "particle": "apothic_enchanting:blocks/tables/bottom",
                "side": "apothic_enchanting:blocks/tables/apothic_side",
                "top": "apothic_enchanting:blocks/tables/apothic_top",
            },
            "elements": [
                {
                    "from": [0, 0, 0],
                    "to": [16, 12, 16],
                    "faces": {
                        face: {
                            "uv": [0, 0, 16, 16] if face in ("down", "up") else [0, 4, 16, 16],
                            "texture": "#" + slot,
                            **({"cullface": face} if face in ("down", "north", "south", "west", "east") else {}),
                        }
                        for face, slot in (
                            ("down", "bottom"),
                            ("up", "top"),
                            ("north", "side"),
                            ("south", "side"),
                            ("west", "side"),
                            ("east", "side"),
                        )
                    },
                }
            ],
        }
    ),
    "models/item/apothic_enchanting_table.json": lambda: json_txt(
        {"parent": "apothic_enchanting:block/apothic_enchanting_table"}
    ),
}


def json_txt(obj: object) -> bytes:
    """Deterministic JSON bytes written from our own description."""
    return (json.dumps(obj, indent=2, sort_keys=True) + "\n").encode("utf-8")


def main() -> int:
    os.makedirs(TEX, exist_ok=True)
    check = sys.argv[1:] == ["--check"]
    jar_hashes: set[str] = set()
    if os.path.isfile(JAR):
        with zipfile.ZipFile(JAR) as z:
            jar_hashes = {
                hashlib.sha256(z.read(n)).hexdigest()
                for n in z.namelist()
                if not n.endswith("/")
            }
    for rel, make in GENERATED.items():
        data = make()
        path = os.path.join(ASSETS, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        sha = hashlib.sha256(data).hexdigest()
        if check:
            disk = open(path, "rb").read()
            if disk != data:
                print(f"MISMATCH {rel}: on-disk {hashlib.sha256(disk).hexdigest()} != {sha}")
                return 1
        else:
            with open(path, "wb") as f:
                f.write(data)
        if sha in jar_hashes:
            print(f"JAR-DERIVED-BYTE {rel}: generated bytes match a jar entry")
            return 1
        print(f"{rel}: {len(data)} B sha256 {sha} (procedural, 0 jar-derived bytes)")
    print("GEN_ASSETS_OK: 6 regenerated assets, 0 bytes from the jar")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
