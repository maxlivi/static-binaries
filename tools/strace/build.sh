# shellcheck shell=sh
BINS="strace"

build() {
	src=$(fetch "$URL" "$SHA256")
	keep_source "$src"
	unpack "$src" s
	cd s
	./configure LDFLAGS="-static" --enable-mpers=no
	make -j"$JOBS"
	strip -o "$OUT/strace-$ARCH" src/strace
}

smoke() {
	x=$OUT/strace-$ARCH
	"$x" -V | head -n 1
	# ptrace may be forbidden in some containers: report, do not fail
	if "$x" -f -e trace=execve -o trace.txt /bin/true 2>/dev/null; then
		grep -q execve trace.txt && echo "trace ok"
	else
		echo "ptrace not allowed here, trace test skipped"
	fi
}
