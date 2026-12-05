# shellcheck shell=sh
BINS="tcpdump"

build() {
	pcap=$(fetch "$PCAP_URL" "$PCAP_SHA256")
	keep_source "$pcap"
	unpack "$pcap" pcap-src
	(cd pcap-src &&
		./configure --prefix="$WORK/pcap" --disable-shared \
			--disable-dbus --disable-rdma --disable-bluetooth --without-libnl &&
		make -j"$JOBS" && make install)

	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	# pcap-config of the libpcap just built, not a system one
	PATH="$WORK/pcap/bin:$PATH" ./configure LDFLAGS="-static" \
		--without-crypto --without-smi --without-cap-ng
	make -j"$JOBS"
	strip -o "$OUT/tcpdump-$ARCH" tcpdump
}

smoke() {
	t=$OUT/tcpdump-$ARCH
	"$t" --version
	# decode a capture from the upstream test suite
	"$t" -n -r s/tests/print-flags.pcap | head -n 3
	[ "$("$t" -n -r s/tests/print-flags.pcap | wc -l)" -gt 0 ]
}
