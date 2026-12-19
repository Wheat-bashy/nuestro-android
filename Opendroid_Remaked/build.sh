#!/bin/bash
set -e
sudo apt update
sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev \
  gcc-aarch64-linux-gnu qemu-system-arm cpio git wget

export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
J=$(nproc)

# 1. Kernel
[ -d linux ] || git clone --depth 1 --branch v6.6 https://github.com/torvalds/linux.git
cd linux
make defconfig
scripts/config -e ANDROID_BINDER_IPC -e ANDROID_BINDERFS \
  -e DEVTMPFS -e DEVTMPFS_MOUNT -e BLK_DEV_INITRD -e VIRTIO_NET -e VIRTIO_MMIO -e NETDEVICES
make olddefconfig
make -j$J Image
cd ..

# 2. BusyBox arm64 estático
[ -d busybox-1.36.1 ] || { wget -q https://busybox.net/downloads/busybox-1.36.1.tar.bz2 && tar xf busybox-1.36.1.tar.bz2; }
cd busybox-1.36.1
make defconfig
sed -i 's/.*CONFIG_STATIC.*/CONFIG_STATIC=y/; s/CONFIG_TC=y/# CONFIG_TC is not set/' .config
make -j$J
cd ..

# 3. initramfs
rm -rf rootfs && mkdir -p rootfs/{bin,proc,sys,dev,tmp}
cp busybox-1.36.1/busybox rootfs/bin/busybox
cat > rootfs/init << 'INIT'
#!/bin/busybox sh
/bin/busybox --install -s /bin
chmod 1777 /tmp
mkdir -p /data/data/com.termux/cache/apt/archives/partial; chown -R 1000:1000 /data/data/com.termux/cache
mount -t proc none /proc
hostname localhost
echo localhost > /etc/hostname
mount -t sysfs none /sys
mount -t devtmpfs none /dev
if [ -c /dev/fb0 ] && [ -d /anim ]; then for n in 1 2; do for f in /anim/*.raw; do cat $f > /dev/fb0; sleep 0.08; done; done; fi
echo "Detecting OpenDroid-x86_64..."; sleep 1; echo "Mounting /data..."
mkdir -p /dev/pts; mount -t devpts devpts /dev/pts
mount -t ext4 /dev/vda /data
mkdir -p /data/data/com.termux/cache/apt/archives/partial
chown -R 1000:1000 /data/data/com.termux/cache
mkdir -p /dev/binderfs && mount -t binder binder /dev/binderfs
ip link set lo up; ip link set eth0 up; udhcpc -i eth0 -q -n -s /usr/share/udhcpc/default.script
mkdir -p /system/etc; echo "172.67.200.228 packages-cf.termux.dev" > /system/etc/hosts
echo "Bienvenido a nuestro Android (kernel $(uname -r))"
chown 1000:1000 /home/Guesty
chown -R 1000:1000 /home/Guesty /data/data/com.termux/files
export ENV=/etc/tenv
setsid cttyhack su Guesty
sync; umount /data; poweroff -f
INIT
mkdir -p rootfs/etc rootfs/home/Guesty; printf "root::0:0:root:/root:/bin/sh\nGuesty:x:1000:1000:Guesty:/home/Guesty:/bin/sh\n" > rootfs/etc/passwd; printf "root:x:0:\nGuesty:x:1000:\n" > rootfs/etc/group
mkdir -p rootfs/usr/share/udhcpc rootfs/etc/ssl/certs; cp busybox-1.36.1/examples/udhcp/simple.script rootfs/usr/share/udhcpc/default.script; chmod +x rootfs/usr/share/udhcpc/default.script; cp /etc/ssl/certs/ca-certificates.crt rootfs/etc/ssl/certs/
chmod 4755 rootfs/bin/busybox
cp os-release rootfs/etc/os-release
cp os-release rootfs/etc/os-release
chmod +x rootfs/init
(cd rootfs && find . | cpio -o -R 0:0 -H newc | gzip > ../initramfs.cpio.gz)

# 4. Arrancar en QEMU (salir: Ctrl+A y luego X)
qemu-system-aarch64 -M virt -cpu cortex-a72 -m 1G -nographic \
  -kernel linux/arch/arm64/boot/Image -initrd initramfs.cpio.gz \
  -netdev user,id=n0 -device virtio-net-device,netdev=n0 \
  -append "console=ttyAMA0 rdinit=/init"
