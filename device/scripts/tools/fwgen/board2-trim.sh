#!/bin/sh
# board2-trim.sh -- trim an ath12k board-2.bin to the boards one machine uses.
#
# The vendor board-2.bin is a container of ~25 board files (QCA calibrates one
# per OEM/board-id) plus one regdb. A single machine only ever matches one of
# them, so the rest can be dropped. Uses the official container tool
# (ath12k-bdencoder from qca-swiss-army-knife) end to end:
#
#   --info  ->  --extract  ->  keep the matching board  ->  --create  ->  --info
#
# and then re-extracts the new container to prove the payload survived byte for
# byte. Nothing here is device specific: point --match at the name of whichever
# board the driver asks for (ath12k prints it as
# "board_id ... variant ..." / the DMI-derived name in dmesg).
#
# Output is still vendor calibration data: keeping it does not make it
# redistributable.

set -eu

PROG=$(basename "$0")
BDENCODER=${ATH12K_BDENCODER:-/tmp/ath12k-bdencoder}
KEEP_REGDB=1
IN=
MATCH=
OUT=
WORK=
SET_NAME_OLD=
SET_NAME_NEW=

usage() {
	cat <<EOF
usage: $PROG --in board-2.bin --match SUBSTRING --out trimmed.bin [options]

  --in FILE         source container (left untouched)
  --match SUBSTR    substring of one board's name, exactly one must match,
                    e.g. 'subsystem-device=e0e6,qmi-board-id=255,variant=LE_Eiger'
                    Prefix with '=' to compare a whole name instead, e.g.
                    '=bus=pci,vendor=17cb,...,qmi-board-id=255'
  --set-name OLD NEW
                    rewrite one IE name (exact string) while keeping the board
                    payload untouched; needed when the driver asks for a name
                    the vendor container does not carry (see README). Names
                    contain '=', so OLD and NEW are two separate arguments.
  --out FILE        trimmed container to write
  --work DIR        scratch directory (default: mktemp -d)
  --no-regdb        drop the regdb image as well
  --bdencoder PATH  ath12k-bdencoder (default \$ATH12K_BDENCODER or
                    /tmp/ath12k-bdencoder)
  -h                this help
EOF
}

while [ $# -gt 0 ]; do
	case $1 in
	--in) IN=$2; shift 2 ;;
	--match) MATCH=$2; shift 2 ;;
	--out) OUT=$2; shift 2 ;;
	--work) WORK=$2; shift 2 ;;
	--set-name) SET_NAME_OLD=$2; SET_NAME_NEW=$3; shift 3 ;;
	--no-regdb) KEEP_REGDB=0; shift ;;
	--bdencoder) BDENCODER=$2; shift 2 ;;
	-h|--help) usage; exit 0 ;;
	*) echo "$PROG: unknown argument $1" >&2; usage >&2; exit 2 ;;
	esac
done

if [ -z "$IN" ] || [ -z "$MATCH" ] || [ -z "$OUT" ]; then
	usage >&2
	exit 2
fi
for f in "$IN" "$BDENCODER"; do
	[ -f "$f" ] || { echo "$PROG: missing $f" >&2; exit 2; }
done

# --info/--extract/--output paths are resolved from the scratch directory, so
# make the caller's relative paths absolute first.
abspath() {
	case $1 in
	/*) echo "$1" ;;
	*) echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")" ;;
	esac
}
IN=$(abspath "$IN")
OUT=$(abspath "$OUT")

[ -n "$WORK" ] || WORK=$(mktemp -d)
mkdir -p "$WORK/full" "$WORK/trim" "$WORK/rt"

# The container tool resolves the "data" paths in its JSON relative to the
# current directory, so every step runs inside its own scratch directory.
bdenc() {
	dir=$1
	shift
	( cd "$dir" && python3 "$BDENCODER" "$@" )
}

echo "== source container"
bdenc "$WORK/full" --info "$IN" > "$WORK/info-before.txt"
sha256sum "$IN"
wc -c < "$IN" | tr -d ' ' | sed 's/^/bytes /'

echo "== extract"
bdenc "$WORK/full" --extract "$IN" > "$WORK/extract.log"
BOARD_FILE=$(python3 - "$WORK/full/board-2.json" "$MATCH" <<'PY'
import json, sys
def matches(names, needle):
    # a leading '=' asks for one exact name instead of a substring
    if needle.startswith("="):
        return needle[1:] in names
    return any(needle in name for name in names)

mapping = json.load(open(sys.argv[1]))[0]
hits = [e for e in mapping["board"] if matches(e["names"], sys.argv[2])]
if len(hits) != 1:
    sys.exit(f"expected exactly one board matching {sys.argv[2]!r}, got {len(hits)}")
print(hits[0]["data"])
PY
)
echo "   board: $BOARD_FILE"

echo "== keep one board (+ regdb unless --no-regdb), rebuild"
python3 - "$WORK/full/board-2.json" "$WORK/trim/board-2.json" "$MATCH" \
	"$KEEP_REGDB" "$SET_NAME_OLD" "$SET_NAME_NEW" <<'PY'
import json, sys
src, dst, match = sys.argv[1], sys.argv[2], sys.argv[3]
keep_regdb, old_name, new_name = sys.argv[4] == "1", sys.argv[5], sys.argv[6]

def matches(names, needle):
    # a leading '=' asks for one exact name instead of a substring
    if needle.startswith("="):
        return needle[1:] in names
    return any(needle in name for name in names)

mapping = json.load(open(src))[0]
hits = [e for e in mapping["board"] if matches(e["names"], match)]
if old_name:
    for entry in hits:
        if old_name not in entry["names"]:
            sys.exit(f"{old_name!r} is not one of the selected board's names")
        entry["names"] = [new_name if n == old_name else n for n in entry["names"]]
    print(f"   name rewritten: {old_name}\n              -> {new_name}")
out = {"board": hits}
if keep_regdb:
    out["regdb"] = mapping["regdb"]
json.dump([out], open(dst, "w"), indent=4)
print(f"   mapping: {len(hits)} board, {len(out.get('regdb', []))} regdb -> {dst}")
PY
# data files are referenced by bare filename, so they must sit next to the JSON
cp "$WORK/full"/*.bin "$WORK/full"/*.regdb "$WORK/trim/"
bdenc "$WORK/trim" --create "$WORK/trim/board-2.json" --output "$OUT"

echo "== trimmed container"
sha256sum "$OUT"
wc -c < "$OUT" | tr -d ' ' | sed 's/^/bytes /'
bdenc "$WORK/rt" --info "$OUT" > "$WORK/info-after.txt"

echo "== --info field self-check"
python3 - "$WORK/info-before.txt" "$WORK/info-after.txt" "$MATCH" "$SET_NAME_OLD" "$SET_NAME_NEW" <<'PY'
import re, sys

def parse(path):
    fields = {"boards": [], "regdbs": []}
    for line in open(path):
        m = re.match(r"^\s*(Board|Regdb)(Names|Length|CRC32|MD5)\[(\d+)\]: (.*)$", line)
        if not m:
            continue
        kind, field, idx, value = m.group(1), m.group(2), int(m.group(3)), m.group(4)
        bucket = fields["boards" if kind == "Board" else "regdbs"]
        while len(bucket) <= idx:
            bucket.append({})
        if field == "Names":
            bucket[idx]["names"] = [n.strip("'") for n in value.split("','")]
        else:
            bucket[idx][field.lower()] = value.strip()
    return fields

before, after, match = parse(sys.argv[1]), parse(sys.argv[2]), sys.argv[3]
sel = [b for b in before["boards"]
       if (match[1:] in b["names"] if match.startswith("=")
           else any(match in n for n in b["names"]))]
assert len(sel) == 1, f"{len(sel)} source boards match {match!r}"
want = sel[0]
ok = True
print(f"source: {len(before['boards'])} board / {len(before['regdbs'])} regdb")
print(f"trimmed: {len(after['boards'])} board / {len(after['regdbs'])} regdb")
if len(after["boards"]) != 1:
    print("  FAIL board count is not 1"); ok = False
if old_name := sys.argv[4]:
    new_name = sys.argv[5]
    want["names"] = [new_name if n == old_name else n for n in want["names"]]
got = after["boards"][0] if after["boards"] else {}
for field in ("names", "length", "crc32", "md5"):
    same = got.get(field) == want.get(field)
    ok = ok and same
    print(f"  board {field:<6} {'OK ' if same else 'DIFF'} {want.get(field)}"
          + ("" if same or field == "names" else f" -> {got.get(field)}"))
for i, want_regdb in enumerate(before["regdbs"]):
    have = [r for r in after["regdbs"] if r.get("names") == want_regdb["names"]]
    same = bool(have) and all(have[0].get(f) == want_regdb.get(f)
                              for f in ("length", "crc32", "md5"))
    ok = ok and same
    print(f"  regdb {want_regdb['names'][0]:<10} {'OK ' if same else 'DIFF'} "
          f"len {want_regdb.get('length')} crc32 {want_regdb.get('crc32')} "
          f"md5 {want_regdb.get('md5')}")
sys.exit(0 if ok else 1)
PY

echo "== payload round-trip"
bdenc "$WORK/rt" --extract "$OUT" > "$WORK/rt-extract.log"
RT_COUNT=$(ls "$WORK/rt"/*.bin | wc -l | tr -d ' ')
[ "$RT_COUNT" = 1 ] || { echo "expected 1 board file, got $RT_COUNT" >&2; exit 1; }
cmp "$WORK/full/$BOARD_FILE" "$WORK/rt/"*.bin
echo "   $WORK/full/$BOARD_FILE"
echo "   == $WORK/rt/$(ls "$WORK/rt" | grep '\.bin$') (byte for byte)"
python3 - "$IN" "$WORK/full/$BOARD_FILE" <<'PY'
import sys
blob = open(sys.argv[1], "rb").read()
board = open(sys.argv[2], "rb").read()
hits, start = [], 0
while True:
    i = blob.find(board, start)
    if i < 0:
        break
    hits.append(i)
    start = i + 1
print(f"   payload {len(board)} B occurs {len(hits)}x in the source container"
      f" at {[hex(h) for h in hits]}")
if not hits:
    sys.exit("the extracted board payload is not present verbatim in the source")
if len(hits) > 1:
    print("   note: several entries share these bytes (same calibration "
          "reused across subsystem ids)")
PY

BEFORE=$(wc -c < "$IN" | tr -d ' ')
AFTER=$(wc -c < "$OUT" | tr -d ' ')
echo "== size"
echo "   $BEFORE -> $AFTER bytes (-$((BEFORE - AFTER)), saved $(( (BEFORE - AFTER) * 100 / BEFORE ))%)"
echo "   logs and extracted files kept in $WORK"
