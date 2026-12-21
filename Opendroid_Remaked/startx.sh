#!/bin/sh
# startx [xorg|xvnc]  (por defecto: xorg en tty7, DISPLAY=:0)
. /etc/tenv
MODE=${1:-xorg}
export DISPLAY=:0
mkdir -p /tmp/.X11-unix; [ -n "$PREFIX" ] && { mkdir -p $PREFIX/tmp; rm -rf $PREFIX/tmp/.X11-unix; ln -s /tmp/.X11-unix $PREFIX/tmp/.X11-unix; }

# busca eventN del teclado y del mouse en /proc/bus/input/devices
detect() {
  k=; m=; h=; ev=
  while IFS= read -r l; do
    case $l in
      "H: Handlers="*) h=${l#H: Handlers=} ;;
      "B: EV="*) ev=${l#B: EV=} ;;
      "")
        e=$(echo "$h" | grep -o 'event[0-9]*' | head -1)
        if [ -n "$e" ]; then
          case $h in
            *mouse*) [ -z "$m" ] && m=$e ;;
            *kbd*)   [ "$ev" = 120013 ] && [ -z "$k" ] && k=$e ;;
          esac
        fi
        h=; ev= ;;
    esac
  done < /proc/bus/input/devices
  echo "$k $m"
}

if [ "$MODE" = xorg ]; then
  [ "$(id -u)" = 0 ] || exec su -c "sh /bin/startx xorg"
  set -- $(detect); K=${1:-event0}; M=${2:-event1}
  cat > /tmp/xorg.conf <<EOF
Section "Files"
  ModulePath "/usr/lib/xorg/modules"
  FontPath "/usr/share/fonts/X11/misc"
EndSection
Section "ServerFlags"
  Option "AutoAddDevices" "false"
  Option "AutoEnableDevices" "false"
EndSection
Section "InputDevice"
  Identifier "kbd"
  Driver "evdev"
  Option "Device" "/dev/input/$K"
EndSection
Section "InputDevice"
  Identifier "mouse"
  Driver "evdev"
  Option "Device" "/dev/input/$M"
EndSection
Section "Device"
  Identifier "fb"
  Driver "fbdev"
  Option "fbdev" "/dev/fb0"
EndSection
Section "Screen"
  Identifier "scr"
  Device "fb"
EndSection
Section "ServerLayout"
  Identifier "lay"
  Screen "scr"
  InputDevice "kbd" "CoreKeyboard"
  InputDevice "mouse" "CorePointer"
EndSection
EOF
  echo "teclado=$K mouse=$M"
  env -u LD_LIBRARY_PATH /usr/bin/Xorg :0 vt7 -config /tmp/xorg.conf -noreset -nolisten tcp > /tmp/xorg.log 2>&1 &
else
  Xvnc :0 -rfbport 5901 -geometry 800x600 -depth 24 -SecurityTypes None -localhost no > /tmp/xvnc.log 2>&1 &
fi
XPID=$!
i=0
while [ ! -S /tmp/.X11-unix/X0 ] && [ $i -lt 20 ]; do
  kill -0 $XPID 2>/dev/null || { echo "X no arrancó; mira /tmp/xorg.log"; exit 1; }
  sleep 1; i=$((i+1))
done
wmaker &
xterm &
wait $XPID
chvt 1 2>/dev/null

