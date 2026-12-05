#!/bin/sh
# Build one tool as static binaries.
#
#   ./build.sh <tool> [arch]
#
# arch is x86_64 or aarch64 and defaults to the host. Results go to
# out/<arch>/<binary>-<arch>; the exact sources and patches used go to out/src/.
set -eu

TOP=$(cd "$(dirname "$0")" && pwd)
. "$TOP/lib/common.sh"

TOOL=${1:?usage: build.sh <tool> [arch]}
ARCH=${2:-$(uname -m)}
case $ARCH in
x86_64 | aarch64) ;;
*) die "unsupported arch: $ARCH" ;;
esac

TDIR=$TOP/tools/$TOOL
[ -f "$TDIR/source" ] || die "unknown tool: $TOOL"

WORK=$TOP/work/$TOOL-$ARCH
OUT=$TOP/out/$ARCH
SRCOUT=$TOP/out/src
DL=$TOP/dl
JOBS=$(nproc 2>/dev/null || echo 2)

# shellcheck source=/dev/null
. "$TDIR/source"
# shellcheck source=/dev/null
. "$TDIR/build.sh" # defines BINS and build(), optionally smoke()

rm -rf "$WORK"
mkdir -p "$WORK" "$OUT" "$SRCOUT" "$DL"

log "$TOOL $VERSION for $ARCH"
(cd "$WORK" && build)

for b in $BINS; do
	f=$OUT/$b-$ARCH
	[ -f "$f" ] || die "$f was not produced"
	check_static "$f"
	log "$(basename "$f"): static, $(($(wc -c <"$f") / 1024)) KiB"
done

# run a quick test only where the binaries can execute
if [ "$ARCH" = "$(uname -m)" ] && command -v smoke >/dev/null 2>&1; then
	log "smoke test"
	(cd "$WORK" && smoke)
fi

# the license text travels with the binaries
if [ -n "${LICENSE_FILE:-}" ]; then
	cp "$WORK/s/$LICENSE_FILE" "$SRCOUT/$TOOL-LICENSE"
fi

# recipe, config and patches: with the upstream archive, the complete source
tar -czf "$SRCOUT/$TOOL-$VERSION-recipe.tar.gz" -C "$TOP" lib build.sh "tools/$TOOL"
log "done"
