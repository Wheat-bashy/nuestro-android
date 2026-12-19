grep -q 'cp -r anim' build64.sh || sed -i '/cp -a rootfs rootfs64/a cp -r anim rootfs64/anim' build64.sh
for f in rootfs/init build.sh; do
  grep -q '/anim/' $f || sed -i '/mount -t devtmpfs none/a if [ -c /dev/fb0 ] \&\& [ -d /anim ]; then for n in 1 2; do for f in /anim/*.raw; do cat $f > /dev/fb0; sleep 0.08; done; done; fi' $f
done
grep -c anim build64.sh rootfs/init
