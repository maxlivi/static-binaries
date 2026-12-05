# Helpers shared by build.sh and the per-tool recipes (POSIX sh).

die() {
	echo "error: $*" >&2
	exit 1
}

log() {
	echo "==> $*" >&2
}

# fetch <url> <sha256> [name]: download once into $DL, always verify.
# Prints the local path.
fetch() {
	f=$DL/${3:-${1##*/}}
	if [ ! -f "$f" ]; then
		curl -fsSL --retry 3 -o "$f.part" "$1" || die "download failed: $1"
		mv "$f.part" "$f"
	fi
	echo "$2  $f" | sha256sum -c - >/dev/null 2>&1 || die "sha256 mismatch: $f"
	echo "$f"
}

# unpack <archive> <dir>: extract with the top directory stripped.
unpack() {
	mkdir -p "$2"
	case $1 in
	*.tar.gz | *.tgz) gzip -dc "$1" ;;
	*.tar.bz2) bzip2 -dc "$1" ;;
	*.tar.xz) xz -dc "$1" ;;
	*.tar.lz) lzip -dc "$1" ;;
	*) die "unknown archive type: $1" ;;
	esac | tar -xf - -C "$2" --strip-components=1
}

# keep_source <archive>: publish the exact upstream source next to the binaries.
keep_source() {
	cp -f "$1" "$SRCOUT/"
}

# apply_patches <patchdir> <srcdir>: quilt-style series, -p1.
apply_patches() {
	[ -f "$1/series" ] || return 0
	grep -v '^[[:space:]]*\(#\|$\)' "$1/series" | while read -r p; do
		log "patch $p"
		patch -d "$2" -p1 -s <"$1/$p" || die "patch failed: $p"
	done
}

# check_static <file>: an ELF with no interpreter and no shared libraries.
check_static() {
	readelf -h "$1" >/dev/null 2>&1 || die "$1: not an ELF file"
	if readelf -l "$1" | grep -q 'program interpreter'; then
		die "$1: dynamically linked (has an interpreter)"
	fi
	if readelf -d "$1" 2>/dev/null | grep -q '(NEEDED)'; then
		die "$1: needs shared libraries"
	fi
}
