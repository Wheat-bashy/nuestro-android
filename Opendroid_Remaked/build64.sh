#!/bin/bash
set -e
# 1. Kernel x86_64 (worktree aparte, no toca el arm64)
[ -d linux-x86 ] || git -C linux worktree add --detach ../linux-x86
cd linux-x86
make x86_64_defconfig
scripts/config -e STAGING -e ANDROID -e ANDROID_BINDER_IPC -e ANDROID_BINDERFS \
  -e DEVTMPFS -e DEVTMPFS_MOUNT -e BLK_DEV_INITRD \
  -e NETDEVICES -e VIRTIO_PCI -e VIRTIO_NET -e VIRTIO_BLK -e DRM -e DRM_BOCHS -e DRM_FBDEV_EMULATION -e FB -e FRAMEBUFFER_CONSOLE -e EXT4_FS -e BLK_DEV
make olddefconfig
make -j$(nproc) bzImage
cd ..

# 2. toybox de Android para probar bionic
debugfs -R "dump /bin/toybox bionic/bin/toybox" sfs/system.img

# 3. initramfs con bionic
rm -rf rootfs64 && cp -a rootfs rootfs64
cp -r drvsrc rootfs64/src
cp xdrv.sh rootfs64/bin/xdrv; chmod +x rootfs64/bin/xdrv
cp startx.sh rootfs64/bin/startx; cp xorg.conf rootfs64/etc/xorg.conf; chmod +x rootfs64/bin/startx
cp bootanim rootfs64/bin/bootanim; chmod +x rootfs64/bin/bootanim
cp bootstart.sh bootplay.sh bootstop.sh rootfs64/bin/; chmod +x rootfs64/bin/boot*.sh
cp fastfetch.jsonc rootfs64/etc/fastfetch.jsonc
cp -r anim rootfs64/anim
cp os-release rootfs64/etc/os-release; mkdir -p rootfs64/usr/lib; cp os-release rootfs64/usr/lib/os-release
mkdir -p rootfs64/data/data/com.termux/files; cp -a termux-files/usr rootfs64/data/data/com.termux/files/; cp termux-files/tenv rootfs64/etc/tenv
cp busybox-x86/busybox rootfs64/bin/busybox; chmod 4755 rootfs64/bin/busybox
mkdir -p rootfs64/system/bin rootfs64/system/lib64
cp bionic/bin/linker64 bionic/bin/toybox rootfs64/system/bin/
cp bionic/min/*.so stubs/*.so rootfs64/system/lib64/
chmod 755 rootfs64/system/bin/*
[ -f data.img ] || { truncate -s 2G data.img; mkfs.ext4 -q -F -d rootfs64/data data.img; }; rm -rf rootfs64/data; mkdir rootfs64/data
(cd rootfs64 && find . | cpio -o -R 0:0 -H newc | gzip > ../initramfs64.cpio.gz)

# 4. QEMU (salir: Ctrl+A y luego X)
qemu-system-x86_64 -cpu Nehalem -m 2G -nographic \
  -kernel linux-x86/arch/x86/boot/bzImage -initrd initramfs64.cpio.gz \
  -drive file=data.img,format=raw,if=virtio -netdev user,id=n0 -device virtio-net-pci,netdev=n0 \
  -append "console=ttyS0 rdinit=/init"
