# shellcheck shell=sh
BINS="nibble"

build() {
	src=$(fetch "$URL" "$SHA256" "nibble-$VERSION.tar.gz")
	keep_source "$src"
	unpack "$src" s
	apply_patches "$TDIR/patches" s
	cd s
	# pure Go: no cgo means a static binary; modules are checked against go.sum
	CGO_ENABLED=0 GOFLAGS="-buildvcs=false -mod=readonly" \
		go build -trimpath -ldflags "-s -w -X main.version=$VERSION+static" \
		-o "$OUT/nibble-$ARCH" .
}

smoke() {
	"$OUT/nibble-$ARCH" -v
	# headless scan of loopback with a listener on a known port
	nc -l -p 31339 >/dev/null 2>&1 &
	sleep 1
	"$OUT/nibble-$ARCH" -i 127.0.0.1 -p 31339 -o scan.json
	kill $! 2>/dev/null || true
	grep -q '"port": 31339' scan.json
	echo "headless scan ok"
}
