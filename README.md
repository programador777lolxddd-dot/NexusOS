# NexusOS 0.3-alpha — Kestrel

Experimental x86_64 Linux-based operating system. This repository contains a self-contained Bash builder for a Linux 6.6.63 kernel, static BusyBox 1.36.1 userland, and compressed initramfs.

## Build in the cloud

Open [Actions](../../actions/workflows/build.yml) and choose **Run workflow**. The workflow also runs after pushes to `main` and uploads **NexusOS-0.3-alpha-Kestrel-x86_64** under the completed workflow run's Artifacts section.

## Boot on your computer

Download and extract the artifact ZIP. From the directory containing `bzImage` and `initramfs.cpio.gz`, run:

```bash
qemu-system-x86_64 -kernel bzImage -initrd initramfs.cpio.gz -append "console=ttyS0" -m 512M -nographic
```

Use **Ctrl+A**, then **X**, to quit QEMU. This build is a minimal bootable shell and system-info foundation. The native framebuffer desktop from the Google Docs prototype is **not yet included**; it needs to be added and validated separately.

## Build locally (optional)

```bash
bash build.sh
```

Outputs are written to `nexusos-work/dist/`. Compilation may take considerable time. The build has not yet been validated as successful on GitHub Actions.

## Notes

The script downloads source code from kernel.org and busybox.net and builds on Ubuntu. It requires a Linux x86_64 host with common compiler and archive tools. Artifacts are a kernel + initramfs pair, not a bootable ISO.
