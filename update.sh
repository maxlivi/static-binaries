#!/bin/sh
# Look for newer upstream releases and update tools/*/source in place.
#
#   ./update.sh > summary.md
#
# For each new version the source is downloaded, its signature checked when
# upstream signs releases (keys in keys/), and VERSION/SHA256 rewritten.
# A version whose signature does not verify is left alone. stdout is a
# markdown summary; nothing is committed here.
set -eu

TOP=$(cd "$(dirname "$0")" && pwd)
cd "$TOP"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

say() { echo "$*" >>"$TMP/summary"; }
fetch() { curl -fsSL --retry 3 -o "$2" "$1"; }

ghapi() {
	if [ -n "${GITHUB_TOKEN:-}" ]; then
		curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" "https://api.github.com/$1"
	else
		curl -fsSL "https://api.github.com/$1"
	fi
}

# newest <url> <regex with one group>: highest version in a directory listing
newest() {
	curl -fsSL "$1" | grep -oE "$2" | sed -E "s|$2|\1|" | sort -uV | tail -n 1
}

get() { sed -n "s|^$2=||p" "tools/$1/source"; }
put() { sed -i "s|^$2=.*|$2=$3|" "tools/$1/source"; }

# value of a variable after sourcing the tool's file (URLs contain $VERSION)
eval_var() { (. "./tools/$1/source" && eval "echo \"\$$2\""); }

is_newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$2" ]; }

# gpg_ok <key> <file> <sig>: detached signature check against one public key
gpg_ok() {
	gpg --dearmor <"keys/$1.asc" >"$TMP/$1.gpg"
	gpgv --keyring "$TMP/$1.gpg" "$3" "$2" >/dev/null 2>&1
}

# bump <tool> <prefix> <new version> <check>
#   prefix: "" for VERSION/URL/SHA256, "PCAP_" for PCAP_VERSION/...
#   check:  how the new source is verified (see the case below)
bump() {
	t=$1 p=$2 new=$3 check=$4
	old=$(get "$t" "${p}VERSION")
	[ -n "$new" ] || {
		say "- $t: could not read the upstream version, skipped"
		return 0
	}
	is_newer "$old" "$new" || return 0

	cp "tools/$t/source" "$TMP/source.bak"
	put "$t" "${p}VERSION" "$new"
	url=$(eval_var "$t" "${p}URL")
	f=$TMP/${url##*/}
	if ! fetch "$url" "$f"; then
		cp "$TMP/source.bak" "tools/$t/source"
		say "- $t $new: download failed, not updated"
		return 0
	fi

	case $check in
	sig:*) # detached signature next to the file (or in another place)
		key=${check#sig:}
		case $t in
		ncat) sigurl=https://nmap.org/dist/sigs/${url##*/}.asc ;;
		*) sigurl=$url.sig ;;
		esac
		fetch "$sigurl" "$f.sig" && gpg_ok "$key" "$f" "$f.sig" && how="signature OK" || how=FAIL
		;;
	kernelorg:*) # kernel.org signs the uncompressed tar
		key=${check#kernelorg:}
		fetch "${url%.tar.xz}.tar.sign" "$f.sign" && xz -dc "$f" >"$TMP/plain.tar" &&
			gpg_ok "$key" "$TMP/plain.tar" "$f.sign" && how="signature OK" || how=FAIL
		;;
	alpine:*) # no upstream signature: compare with Alpine's packaging
		a=$(curl -fsSL "https://gitlab.alpinelinux.org/alpine/aports/-/raw/master/${check#alpine:}/APKBUILD" || true)
		mine=$(sha512sum "$f" | cut -d' ' -f1)
		if echo "$a" | grep -q "^$mine  ${url##*/}"; then
			how="no upstream signature, sha512 matches Alpine aports"
		else
			how="no upstream signature, **not yet in Alpine: check by hand**"
		fi
		;;
	https) how="no signature, downloaded over https from the official release" ;;
	esac

	if [ "$how" = FAIL ]; then
		cp "$TMP/source.bak" "tools/$t/source"
		say "- **$t $new: signature check FAILED, not updated**"
		return 0
	fi
	put "$t" "${p}SHA256" "$(sha256sum "$f" | cut -d' ' -f1)"
	name=$t
	[ "$p" = PCAP_ ] && name="$t (libpcap)"
	say "- **$name** $old → $new ($how)"
}

bump ddrescue "" "$(newest https://ftp.gnu.org/gnu/ddrescue/ 'ddrescue-([0-9][0-9.]*[0-9])\.tar\.lz')" sig:ddrescue
bump ncat "" "$(newest https://nmap.org/dist/ 'nmap-([0-9][0-9.]*[0-9])\.tar\.bz2')" sig:nmap
bump tcpdump "" "$(newest https://www.tcpdump.org/release/ 'tcpdump-([0-9][0-9.]*[0-9])\.tar\.xz')" sig:tcpdump
bump tcpdump PCAP_ "$(newest https://www.tcpdump.org/release/ 'libpcap-([0-9][0-9.]*[0-9])\.tar\.xz')" sig:tcpdump
bump e2fsprogs "" "$(newest https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/ 'v([0-9][0-9.]*[0-9])/')" kernelorg:e2fsprogs
bump socat "" "$(newest http://www.dest-unreach.org/socat/download/ 'socat-([0-9][0-9.]*[0-9])\.tar\.gz')" alpine:main/socat
bump strace "" "$(ghapi repos/strace/strace/releases/latest | sed -n 's/.*"tag_name": *"v\([0-9.]*\)".*/\1/p')" https
bump nibble "" "$(ghapi repos/backendsystems/nibble/releases/latest | sed -n 's/.*"tag_name": *"v\([0-9.]*\)".*/\1/p')" https

# busybox follows git master: a new commit means a new source archive
old=$(get busybox COMMIT)
new=$(ghapi repos/vda-linux/busybox_mirror/commits/master | sed -n 's/^  "sha": "\([0-9a-f]\{40\}\)".*/\1/p' | head -n 1)
if [ -n "$new" ] && [ "$new" != "$old" ]; then
	f=$TMP/busybox.tar.gz
	if fetch "https://github.com/vda-linux/busybox_mirror/archive/$new.tar.gz" "$f"; then
		mk=$(tar -xzOf "$f" "busybox_mirror-$new/Makefile" | head -n 5)
		v=$(echo "$mk" | sed -n 's/^VERSION = //p').$(echo "$mk" | sed -n 's/^PATCHLEVEL = //p').$(echo "$mk" | sed -n 's/^SUBLEVEL = //p')
		oldv=$(get busybox VERSION)
		put busybox COMMIT "$new"
		put busybox VERSION "$v-git-$(echo "$new" | cut -c1-9)"
		put busybox SHA256 "$(sha256sum "$f" | cut -d' ' -f1)"
		say "- **busybox** $oldv → $v-git-$(echo "$new" | cut -c1-9) (git master, GitHub archive over https)"
	else
		say "- busybox: download of master $new failed, not updated"
	fi
fi

# Bootlin uClibc-ng toolchains used for busybox
old=$(get busybox TC_RELEASE)
new=$(newest https://toolchains.bootlin.com/downloads/releases/toolchains/x86-64/tarballs/ \
	'x86-64--uclibc--(bleeding-edge-[0-9]{4}\.[0-9]{2}-[0-9]+)\.tar\.xz')
if [ -n "$new" ] && is_newer "$old" "$new"; then
	ok=1
	for a in x86-64 aarch64; do
		s=$(curl -fsSL "https://toolchains.bootlin.com/downloads/releases/toolchains/$a/tarballs/$a--uclibc--$new.sha256" | cut -d' ' -f1) || ok=0
		[ -n "$s" ] || ok=0
		case $a in x86-64) sx=$s ;; *) sa=$s ;; esac
	done
	if [ $ok = 1 ]; then
		put busybox TC_RELEASE "$new"
		put busybox TC_SHA256_x86_64 "$sx"
		put busybox TC_SHA256_aarch64 "$sa"
		say "- **Bootlin toolchain** $old → $new (sha256 published by Bootlin, https)"
	else
		say "- Bootlin toolchain $new: checksums not found, not updated"
	fi
fi

# Alpine image used by the musl builds
old=$(sed -n 's/.*alpine:\(3\.[0-9]*\).*/\1/p' .github/workflows/build.yml | head -n 1)
new=$(curl -fsSL "https://hub.docker.com/v2/repositories/library/alpine/tags?page_size=100" |
	grep -oE '"name":"3\.[0-9]+"' | grep -oE '3\.[0-9]+' | sort -uV | tail -n 1 || true)
if [ -n "$new" ] && is_newer "$old" "$new"; then
	sed -i "s/alpine:$old/alpine:$new/" .github/workflows/build.yml
	say "- **Alpine** $old → $new (build image)"
fi

if [ -s "$TMP/summary" ]; then
	echo "New upstream versions found by the monthly check:"
	echo
	cat "$TMP/summary"
	echo
	echo "The build workflow runs on this branch; merge when it is green and a release is tagged automatically."
fi
