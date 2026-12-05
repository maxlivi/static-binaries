# shellcheck shell=sh
BINS="ddrescue ddrescuelog"

build() {
	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	./configure CXXFLAGS="-O2" LDFLAGS="-static -s"
	make -j"$JOBS"
	for b in $BINS; do
		cp "$b" "$OUT/$b-$ARCH"
	done
}

smoke() {
	"$OUT/ddrescue-$ARCH" --version | head -1
	# rescue a small file end to end
	head -c 1048576 /dev/urandom >in.img
	"$OUT/ddrescue-$ARCH" -q in.img out.img map
	cmp in.img out.img
	"$OUT/ddrescuelog-$ARCH" -t map | tail -n 3
}
