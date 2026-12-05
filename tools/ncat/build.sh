# shellcheck shell=sh
BINS="ncat"

build() {
	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	./configure LDFLAGS="-static" \
		--with-openssl=/usr --with-libpcap=included \
		--without-liblua --without-zenmap --without-ndiff \
		--without-nping --without-libssh2 --with-libz=included
	make -j"$JOBS" build-ncat
	strip -o "$OUT/ncat-$ARCH" ncat/ncat
}

smoke() {
	n=$OUT/ncat-$ARCH
	"$n" --version 2>&1 | head -1
	"$n" --help 2>&1 | grep -q -- '--vsock' || { echo "no vsock support" >&2; return 1; }
	# plain TCP and TLS over loopback
	"$n" -l 127.0.0.1 31337 >got.txt &
	sleep 1
	echo hello | "$n" --send-only 127.0.0.1 31337
	wait
	grep -q hello got.txt
	"$n" --ssl -l 127.0.0.1 31338 >got-tls.txt &
	sleep 2
	echo hello-tls | "$n" --ssl --send-only 127.0.0.1 31338
	wait
	grep -q hello-tls got-tls.txt
	echo "tcp and tls loopback ok"
}
