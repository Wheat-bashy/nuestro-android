cd bionic/lib64
for l in libEGL libGLESv1_CM libGLESv2 libvulkan; do
  [ -s $l.so ] || (cd ../..; debugfs -R "dump /lib64/$l.so bionic/lib64/$l.so" sfs/system.img 2>/dev/null)
  [ -s $l.so ] || continue
  cp $l.so libandroid-${l#lib}.so
  patchelf --set-soname libandroid-${l#lib}.so libandroid-${l#lib}.so
  for f in *.so; do patchelf --replace-needed $l.so libandroid-${l#lib}.so $f 2>/dev/null; done
done
ls libandroid-*.so
