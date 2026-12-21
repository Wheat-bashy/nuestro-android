sudo qemu-system-x86_64 -accel kvm \
  -cpu Nehalem -smp 4 -m 2G -vga virtio -vnc :0 \
  -kernel linux-x86/arch/x86/boot/bzImage -initrd initramfs64.cpio.gz \
  -drive file=data.img,format=raw,if=virtio \
  -netdev user,id=n0,hostfwd=tcp::5901-:5901 -device virtio-net-pci,netdev=n0 \
  -append "console=ttyS0 console=tty0 video=Virtual-1:800x600 quiet loglevel=3 vt.global_cursor_default=0"

