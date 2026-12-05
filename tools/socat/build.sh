# shellcheck shell=sh
BINS="socat"

build() {
	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	./configure LDFLAGS="-static" --disable-readline --disable-libwrap
	make -j"$JOBS" socat
	strip -o "$OUT/socat-$ARCH" socat
}

smoke() {
	x=$OUT/socat-$ARCH
	"$x" -V | head -n 2
	"$x" -h | grep -qi vsock || { echo "no vsock support" >&2; return 1; }
	"$x" -h | grep -q OPENSSL || { echo "no openssl support" >&2; return 1; }
	"$x" -u TCP-LISTEN:31340,bind=127.0.0.1,reuseaddr OPEN:got.txt,creat &
	sleep 1
	echo hello | "$x" -u - TCP:127.0.0.1:31340
	wait
	grep -q hello got.txt
	echo "tcp loopback ok"
}
