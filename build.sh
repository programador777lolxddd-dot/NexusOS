#!/usr/bin/env bash
set -Eeuo pipefail

OS_NAME="NexusOS"
OS_VERSION="0.3-dev"
OS_CODENAME="Kestrel"
KERNEL_VERSION="6.12.6"
BUSYBOX_VERSION="1.36.1"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKDIR="${WORKDIR:-$PWD/nexusos-work}"
ROOTFS="$WORKDIR/rootfs"
SRC="$WORKDIR/src"
OUT="$WORKDIR/dist"
JOBS="${JOBS:-$(nproc)}"

log() { printf '[NexusOS] %s\n' "$*"; }
need() { command -v "$1" >/dev/null || { echo "Missing $1" >&2; exit 1; }; }

for cmd in wget tar make gcc cpio gzip xz bzip2 flex bison bc perl; do need "$cmd"; done
mkdir -p "$SRC" "$OUT"
rm -rf "$ROOTFS"
mkdir -p "$ROOTFS"/{bin,sbin,etc,proc,sys,dev,tmp,var,root,mnt,usr/bin,usr/sbin}
chmod 1777 "$ROOTFS/tmp"

download() {
  local url="$1" dest="$2"
  if [[ ! -s "$dest" ]]; then
    log "Downloading $url"
    wget --https-only --tries=3 -O "$dest.tmp" "$url"
    mv "$dest.tmp" "$dest"
  fi
}

log "Building static BusyBox $BUSYBOX_VERSION"
cd "$SRC"
download "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2" "busybox-$BUSYBOX_VERSION.tar.bz2"
[[ -d "busybox-$BUSYBOX_VERSION" ]] || tar -xf "busybox-$BUSYBOX_VERSION.tar.bz2"
cd "busybox-$BUSYBOX_VERSION"
make distclean
make defconfig
# BusyBox 1.36.1 tc uses CBQ definitions removed from newer Linux UAPI headers.
sed -i 's/^CONFIG_TC=y$/# CONFIG_TC is not set/' .config
sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
make -j"$JOBS"
make CONFIG_PREFIX="$ROOTFS" install

log "Building Linux $KERNEL_VERSION"
cd "$SRC"
download "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$KERNEL_VERSION.tar.xz" "linux-$KERNEL_VERSION.tar.xz"
[[ -d "linux-$KERNEL_VERSION" ]] || tar -xf "linux-$KERNEL_VERSION.tar.xz"
cd "linux-$KERNEL_VERSION"
make defconfig
./scripts/config --enable BLK_DEV_INITRD --enable DEVTMPFS --enable DEVTMPFS_MOUNT
./scripts/config --enable SERIAL_8250 --enable SERIAL_8250_CONSOLE
./scripts/config --enable FB --enable FB_VESA --enable FRAMEBUFFER_CONSOLE
./scripts/config --enable DRM --enable DRM_BOCHS
./scripts/config --enable INPUT_EVDEV --enable INPUT_KEYBOARD --enable INPUT_MOUSE
./scripts/config --enable PCI --enable PCI_MSI --enable PCIEPORTBUS --enable PCI_MMCONFIG --enable X86_IO_APIC --enable ACPI --enable TMPFS --enable PROC_FS --enable SYSFS --enable INPUT_MOUSEDEV --enable MOUSE_PS2 --enable DRM_FBDEV_EMULATION --enable DEVTMPFS
make olddefconfig
make -j"$JOBS" bzImage
cp arch/x86/boot/bzImage "$OUT/bzImage"

gcc -static -O2 -Wall -Wextra "$PROJECT_DIR/nexus_gui.c" -o "$ROOTFS/bin/nexus-gui"

cat > "$ROOTFS/etc/os-release" <<EOF
NAME="$OS_NAME"
PRETTY_NAME="$OS_NAME $OS_VERSION ($OS_CODENAME)"
VERSION="$OS_VERSION"
VERSION_ID="0.3"
ID=nexusos
EOF
echo nexusos > "$ROOTFS/etc/hostname"
cat > "$ROOTFS/etc/motd" <<EOF
Welcome to NexusOS $OS_VERSION ($OS_CODENAME)
Type sysinfo to see system information.
EOF
cat > "$ROOTFS/bin/sysinfo" <<'EOF'
#!/bin/sh
cat /etc/os-release
echo "Kernel: $(uname -r) ($(uname -m))"
echo "Uptime: $(cut -d ' ' -f1 /proc/uptime)s"
free -h
EOF
chmod +x "$ROOTFS/bin/sysinfo"

cat > "$ROOTFS/init" <<'EOF'
#!/bin/sh
export PATH=/sbin:/usr/sbin:/bin:/usr/bin
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev || mount -t tmpfs tmpfs /dev
hostname -F /etc/hostname
cat /etc/motd
if grep -qw NEXUS_UI=1 /proc/cmdline; then
  /bin/nexus-gui &
fi
echo NEXUS_BOOT_READY
while true; do setsid cttyhack /bin/sh; sleep 1; done
EOF
chmod +x "$ROOTFS/init"

log "Packing initramfs"
(cd "$ROOTFS" && find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9) > "$OUT/initramfs.cpio.gz"
cp "$ROOTFS/etc/os-release" "$OUT/os-release"
log "Done: $OUT"
log "QEMU test: qemu-system-x86_64 -kernel $OUT/bzImage -initrd $OUT/initramfs.cpio.gz -append 'console=ttyS0 pci=nocrs loglevel=7' -m 1024M -nographic"
