# shellcheck shell=sh
BINS="busybox"

build() {
	case $ARCH in
	x86_64) tca=x86-64 tcsha=$TC_SHA256_x86_64 prefix=x86_64-buildroot-linux-uclibc- ;;
	aarch64) tca=aarch64 tcsha=$TC_SHA256_aarch64 prefix=aarch64-buildroot-linux-uclibc- ;;
	esac
	tcname=$tca--uclibc--$TC_RELEASE.tar.xz
	tc=$(fetch "https://toolchains.bootlin.com/downloads/releases/toolchains/$tca/tarballs/$tcname" "$tcsha")
	unpack "$tc" tc
	# Bootlin toolchains are relocatable once this has run
	[ -x tc/relocate-sdk.sh ] && tc/relocate-sdk.sh >/dev/null

	src=$(fetch "$URL" "$SHA256" "busybox-$COMMIT.tar.gz")
	keep_source "$src"
	unpack "$src" s
	apply_patches "$TDIR/patches" s
	cd s
	cp "$TDIR/busybox.config" .config
	# tc needs CBQ structures that recent kernel headers no longer have
	sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' .config
	yes '' | make oldconfig >/dev/null
	make -j"$JOBS" CROSS_COMPILE="$WORK/tc/bin/$prefix"
	cp busybox "$OUT/busybox-$ARCH"
}

smoke() {
	b=$OUT/busybox-$ARCH
	"$b" | head -1
	for a in ecryptfs_mount fscrypt_key who last sh; do
		"$b" --list | grep -qx "$a" || { echo "missing applet $a" >&2; return 1; }
	done
	"$b" sh -c 'echo $((6 * 7))' | grep -qx 42
	"$b" sleep 0.1
	echo "applets ok"
}
