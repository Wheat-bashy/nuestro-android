#!/bin/sh
# bootanim [veces]: muestra la boot animation en tty7
[ "$(id -u)" = 0 ] || exec su -c "sh /bin/bootanim $*"
N=${1:-3}
cur=$(cat /sys/class/tty/tty0/active 2>/dev/null); cur=${cur#tty}; cur=${cur:-1}
trap 'printf "\033[?25h" > /dev/tty7; chvt $cur' EXIT INT
chvt 7
printf '\033[?25l' > /dev/tty7
i=0
while [ $i -lt $N ]; do
  for f in /anim/*.raw; do cat $f > /dev/fb0; sleep 0.08; done
  i=$((i+1))
done
