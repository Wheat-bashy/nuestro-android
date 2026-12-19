qemu-system-x86_64 -cpu max -m 2G -vga std -vnc :0 \
  -kernel linux-x86/arch/x86/boot/bzImage -initrd initramfs64.cpio.gz \
  -drive file=data.img,format=raw,if=virtio \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0 \
  -append "console=ttyS0 console=tty0 video=Virtual-1:800x600"
