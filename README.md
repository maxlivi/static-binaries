# static-binaries

Small, statically linked tools for the moment something is broken: a system
without a package manager, a rescue shell, an initramfs, an Android phone.
Each file is a single binary that runs on any Linux kernel of the right
architecture, with no shared libraries.

Built from source by GitHub Actions for **x86_64** and **aarch64**, refreshed
every month.

| Tool | Binaries | What for | License |
|---|---|---|---|
| [BusyBox](https://busybox.net/) | `busybox` | shell and 300+ core utilities, plus `ecryptfs_mount` and `fscrypt_key` | GPL-2.0 |
| [GNU ddrescue](https://www.gnu.org/software/ddrescue/) | `ddrescue`, `ddrescuelog` | copy data off a failing disk | GPL-2.0-or-later |
| [Ncat](https://nmap.org/ncat/) | `ncat` | netcat with TLS, proxies and vsock | NPSL 0.95 |
| [nibble](https://github.com/backendsystems/nibble) | `nibble` | what is on this LAN: hosts, vendors, open ports; keyboard UI or JSON | MIT |
| [tcpdump](https://www.tcpdump.org/) | `tcpdump` | capture and decode network traffic (with its own libpcap) | BSD-3-Clause |
| [socat](http://www.dest-unreach.org/socat/) | `socat` | relay anything to anything: TCP, UDP, TLS, UNIX, vsock, serial | GPL-2.0 |
| [strace](https://strace.io/) | `strace` | trace system calls and signals of a process | LGPL-2.1-or-later |
| [e2fsprogs](https://e2fsprogs.sourceforge.net/) | `e2fsck`, `mke2fs`, `tune2fs`, `resize2fs`, `dumpe2fs`, `debugfs` | check, repair, create and inspect ext2/3/4 | GPL-2.0 |

## Download

The latest release always has the same URLs:

```sh
curl -LO https://github.com/maxlivi/static-binaries/releases/latest/download/ncat-x86_64
chmod +x ncat-x86_64
```

Replace `x86_64` with `aarch64` for 64-bit ARM (Raspberry Pi 4/5, Android).

### Check what you downloaded

```sh
curl -LO https://github.com/maxlivi/static-binaries/releases/latest/download/SHA256SUMS
sha256sum -c SHA256SUMS --ignore-missing
```

Every file also carries a build provenance attestation, which proves it was
built by this repository's workflow from a given commit:

```sh
gh attestation verify ncat-x86_64 --repo maxlivi/static-binaries
```

## Notes on the builds

- **busybox** is built against uClibc-ng rather than musl, so `who` and `last`
  read utmp/wtmp. It carries two extra applets, `ecryptfs_mount` and
  `fscrypt_key`. The `tc` applet is disabled. Run it as `busybox-x86_64 <applet>`,
  or link applet names to it.
- **nibble** waits longer for slow (WiFi) hosts and uses readable colours on
  dark terminals; see `tools/nibble/patches`.
- **ncat** is built on its own from the Nmap source, without nmap or nping.
  vsock support is upstream (`ncat --vsock`).
- Other tools are built against musl on Alpine Linux.

## Sources

Every release includes, next to the binaries, the exact upstream source
archives, the build recipe with config and patches
(`<tool>-<version>-recipe.tar.gz`) and each
tool's license text (`<tool>-LICENSE`). Versions and checksums are pinned in
`tools/<tool>/source`; the build steps are in `tools/<tool>/build.sh`.

To build locally (Alpine for the musl tools, any x86_64 glibc system for
busybox):

```sh
./build.sh ddrescue          # host architecture
./build.sh busybox aarch64   # cross-built with the Bootlin toolchain
```

## Updates

On the 1st of every month `.github/workflows/update.yml` runs `update.sh`,
which looks for new upstream releases. For each one it downloads the source,
checks the signature where upstream signs releases (public keys in `keys/`),
and records the new version and sha256 in `tools/<tool>/source`.

- If something changed, it opens a pull request and runs the builds on it.
  Merging the pull request tags the next `YYYY.MM` release automatically.
- If nothing changed, it tags a release anyway: the rebuild picks up fixes in
  the Alpine libraries (OpenSSL, musl) and in the Go toolchain.

Actions are pinned to commit SHAs; Dependabot proposes their updates.

## License

The build scripts are MIT licensed (see `LICENSE`). Each tool keeps its own
license; the patches under `tools/*/patches` are under the license of the tool
they modify.
