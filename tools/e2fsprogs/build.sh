# shellcheck shell=sh
BINS="e2fsck mke2fs tune2fs resize2fs dumpe2fs debugfs"

build() {
	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	# internal libuuid/libblkid, no NLS, no FUSE, no daemons
	./configure LDFLAGS="-static" --disable-nls --disable-fuse2fs \
		--disable-uuidd --enable-libuuid --enable-libblkid \
		--disable-e2initrd-helper --disable-defrag
	make -j"$JOBS"
	strip -o "$OUT/e2fsck-$ARCH" e2fsck/e2fsck
	strip -o "$OUT/mke2fs-$ARCH" misc/mke2fs
	strip -o "$OUT/tune2fs-$ARCH" misc/tune2fs
	strip -o "$OUT/dumpe2fs-$ARCH" misc/dumpe2fs
	strip -o "$OUT/resize2fs-$ARCH" resize/resize2fs
	strip -o "$OUT/debugfs-$ARCH" debugfs/debugfs
}

smoke() {
	o=$OUT
	a=$ARCH
	"$o/mke2fs-$a" -V 2>&1 | head -n 1
	# a whole life cycle on a 64 MiB image file, no root or loop device needed
	"$o/mke2fs-$a" -q -F -t ext4 -L sbtest fs.img 64M
	"$o/e2fsck-$a" -f -n fs.img
	"$o/tune2fs-$a" -l fs.img | grep -q 'sbtest'
	"$o/debugfs-$a" -w -R 'mkdir hello' fs.img
	"$o/debugfs-$a" -R 'ls -l /' fs.img | grep -q hello
	truncate -s 128M fs.img
	"$o/resize2fs-$a" fs.img 128M
	"$o/dumpe2fs-$a" -h fs.img 2>/dev/null | grep -q 'Block count'
	"$o/e2fsck-$a" -f -n fs.img
	echo "ext4 create, write, resize, check ok"
}
