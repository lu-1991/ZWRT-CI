#!/usr/bin/env bash
# Detect which subtarget (zx279133 / zx279132) owns <profile> in the upstream
# ZWRT source tree. Prints the subtarget name to stdout.
#
# Upstream nnp branch splits the zte target into two subtargets and moves some
# ZX279132 boards (G7615, G100, G7615A, HX5-FM1Pro, CMDC HX5-FM1Pro) out of
# zx279133. Deriving it from the source tree keeps master / next / nnp all
# working without hardcoding a per-branch device map.
#
# Usage: bash scripts/detect-subtarget.sh <source_dir> <profile>
set -euo pipefail

SRC="${1:?Usage: detect-subtarget.sh <source_dir> <profile>}"
PROFILE="${2:?Usage: detect-subtarget.sh <source_dir> <profile>}"

python3 - "$SRC" "$PROFILE" <<'PY'
import os, re, sys

src, profile = sys.argv[1], sys.argv[2]
tgt = os.path.join(src, "target/linux/zte")
img = os.path.join(tgt, "image")

def read(p):
    try:
        with open(p, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""

# Available subtargets from target/linux/zte/Makefile
mk = read(os.path.join(tgt, "Makefile"))
m = re.search(r"^SUBTARGETS\s*:=\s*(.+)$", mk, re.M)
subtargets = m.group(1).split() if m else ["zx279133"]

# Single-subtarget upstream (master / next): no ambiguity.
if len(subtargets) == 1:
    print(subtargets[0])
    sys.exit(0)

def devices_in(path):
    return set(re.findall(r"^TARGET_DEVICES\s*\+=\s*(\S+)", read(path), re.M))

default_sub = subtargets[0]          # zx279133 (first in SUBTARGETS)
sub_devs = {s: set() for s in subtargets}

# Explicit per-subtarget community .mk lists, e.g. ZX279132_COMMUNITY_MKS.
img_mk = read(os.path.join(img, "Makefile"))
for sm in re.finditer(r"(\w+?)_COMMUNITY_MKS\s*:=\s*(.*?)(?=\n\s*\n|\nifeq|\n\$\(eval)", img_mk, re.S):
    st = sm.group(1).lower()          # ZX279132 -> zx279132
    if st not in sub_devs:
        continue
    for f in re.findall(r"([\w./-]+\.mk)", sm.group(2)):
        sub_devs[st] |= devices_in(os.path.join(img, "boards/community", os.path.basename(f)))

# SUBTARGET-conditional TARGET_DEVICES blocks in image/*.mk (pon-onus.mk etc.)
for name in ("pon-onus.mk", "Makefile", "routers.mk"):
    cur = None
    for line in read(os.path.join(img, name)).splitlines():
        im = re.match(r"\s*ifeq\s*\(\$\(SUBTARGET\),(\w+)\)", line)
        if im:
            cur = im.group(1)
            continue
        if re.match(r"\s*endif\b", line):
            cur = None
            continue
        dm = re.match(r"\s*TARGET_DEVICES\s*\+=\s*(\S+)", line)
        if dm and cur in sub_devs:
            sub_devs[cur].add(dm.group(1))

# Attribute to the explicitly-listed non-default subtarget, else default.
for st in subtargets[1:]:
    if profile in sub_devs[st]:
        print(st)
        sys.exit(0)
print(default_sub)
PY
