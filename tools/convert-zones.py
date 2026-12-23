#!/usr/bin/env python3
"""Turns SurfTimer's zone table (scripts/mysql-files/ck_zones.sql) into one text file per map.

Usage: tools/convert-zones.py <ck_zones.sql> <output dir>

Each line is: type track data x1 y1 z1 x2 y2 z2 [trigger name]
type is the timer's own zone number, track 0 is the main route and 1 and up are bonuses,
data is the stage number for stage zones.
"""
import collections
import pathlib
import re
import sys

ROW = re.compile(r"^\('(surf_[^']+)', (.*)\)[,;]\s*$")
FIELD = re.compile(r"'((?:[^'\\]|\\.|'')*)'|([^,\s]+)")
STOP, START, END, STAGE = 0, 1, 2, 3
TYPES = {START: 0, END: 1, STOP: 3, STAGE: 12}
MAX_ZONES, MAX_TRACK, MAX_STAGE = 128, 8, 69


def zones(sql):
    for line in sql.splitlines():
        row = ROW.match(line)
        if row:
            values = [a or b for a, b in FIELD.findall(row[2])]
            yield row[1].lower(), values


def main():
    source, target = map(pathlib.Path, sys.argv[1:3])
    maps, skipped = collections.defaultdict(list), collections.Counter()
    for name, value in zones(source.read_text(encoding="utf-8", errors="replace")):
        kind, number = int(value[1]), int(value[2])
        corners = [float(v) for v in value[3:9]]
        track, hook = int(value[11]), value[13]
        hook = "" if hook in ("None", "") else hook
        if kind not in TYPES:
            skipped["type %d" % kind] += 1
            continue
        data = number + 2 if kind == STAGE else 0
        if track > MAX_TRACK or data > MAX_STAGE:
            skipped["track or stage too high"] += 1
            continue
        if not hook and any(corners[i] == corners[i + 3] for i in range(3)):
            skipped["empty box"] += 1
            continue
        if not re.fullmatch(r"[^\x00-\x1f\"]{0,63}", hook):
            skipped["odd trigger name"] += 1
            continue
        maps[name].append((track, TYPES[kind], data, corners, hook))

    target.mkdir(parents=True, exist_ok=True)
    written = 0
    for name, rows in sorted(maps.items()):
        if not re.fullmatch(r"[\w\-]+", name):
            skipped["odd map name"] += 1
            continue
        # A route without both a start and an end can't be timed.
        whole = {t for t in {r[0] for r in rows} if {0, 1} <= {r[1] for r in rows if r[0] == t}}
        rows = sorted(r for r in rows if r[0] in whole)
        if 0 not in whole:
            skipped["map without a start or end"] += 1
            continue
        if len(rows) > MAX_ZONES:
            skipped["map with too many zones"] += 1
            continue
        lines = [
            " ".join([str(kind), str(track), str(data), *("%g" % round(c, 3) if abs(c) < 1e5 else "%.1f" % c for c in corners), *([hook] if hook else [])])
            for track, kind, data, corners, hook in rows
        ]
        (target / (name + ".txt")).write_text("\n".join(lines) + "\n")
        written += 1
    print("%d maps, %d zones" % (written, sum(len(p.read_text().splitlines()) for p in target.glob("*.txt"))))
    for reason, count in skipped.most_common():
        print("skipped, %s: %d" % (reason, count))


main()
