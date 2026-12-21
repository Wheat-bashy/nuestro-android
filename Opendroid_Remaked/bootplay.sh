while [ ! -f /tmp/boot_done ]; do
  for f in /anim/*.raw; do
    [ -f /tmp/boot_done ] && break
    cat $f > /dev/fb0
    sleep 0.08
  done
done
