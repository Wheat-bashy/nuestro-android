#!/bin/bash
# buildxorg.sh - compila Xorg + fbdev + evdev en el Codespace (Ubuntu) -> ./xorg-out
# Uso (desde Opendroid_Remaked/):  bash buildxorg.sh 2>&1 | tee buildxorg.log
set -e
TOP=$PWD
OUT=$TOP/xorg-out
W=$TOP/xorg-build
rm -rf "$OUT"; mkdir -p "$OUT" "$W"

echo "== dependencias"
sudo apt-get update -y
sudo apt-get install -y build-essential meson ninja-build pkg-config git ca-certificates \
  autoconf automake libtool xutils-dev xz-utils \
  x11proto-dev xtrans-dev libx11-dev libxau-dev libxdmcp-dev libxext-dev \
  libpixman-1-dev libxfont-dev libxkbfile-dev libxshmfence-dev libdrm-dev \
  libpciaccess-dev libepoxy-dev libxcvt-dev libssl-dev libudev-dev \
  libevdev-dev libmtdev-dev x11-xkb-utils xkb-data

echo "== xorg-server (ultimo tag 21.1.x)"
cd "$W"
TAG=$(git ls-remote --tags --refs https://gitlab.freedesktop.org/xorg/xserver.git 'xorg-server-21.1.*' \
      | sed 's|.*/||' | sort -V | tail -1)
echo "tag: $TAG"
rm -rf xserver; git clone --depth 1 --branch "$TAG" https://gitlab.freedesktop.org/xorg/xserver.git xserver
cd xserver
OPTS=""
opt(){ grep -q "option('$1'" meson.options 2>/dev/null || grep -q "option('$1'" meson_options.txt 2>/dev/null \
       && OPTS="$OPTS -D$1=$2" || true; }
for kv in xorg=true glamor=false glx=false dri2=false dri3=false xephyr=false xnest=false xwayland=false \
          xvfb=false xdmcp=false xdm-auth-1=false secure-rpc=false udev=false udev_kms=false \
          systemd_logind=false int10=false suid_wrapper=false; do opt "${kv%%=*}" "${kv#*=}"; done
echo "opciones:$OPTS"
meson setup build --prefix=/usr --libdir=lib $OPTS \
  -Dxkb_dir=/usr/share/X11/xkb -Dxkb_output_dir=/tmp -Dxkb_bin_dir=/usr/bin
ninja -C build
sudo ninja -C build install            # headers/.pc reales para compilar los drivers
DESTDIR=$OUT ninja -C build install    # copia para el rootfs

echo "== drivers"
export PKG_CONFIG_PATH=/usr/lib/pkgconfig:/usr/share/pkgconfig
for d in video-fbdev input-evdev; do
  cd "$W"; rm -rf "drv-$d"; mkdir "drv-$d"
  tar xf "$TOP"/drvsrc/xserver-xorg-${d}_*.tar.gz -C "drv-$d"
  cd "drv-$d"/*
  ./configure --prefix=/usr --libdir=/usr/lib
  make -j"$(nproc)"
  make install DESTDIR=$OUT
done

echo "== xkbcomp y datos de teclado"
mkdir -p "$OUT/usr/bin" "$OUT/usr/share/X11"
cp -a /usr/bin/xkbcomp "$OUT/usr/bin/"
cp -aL /usr/share/X11/xkb "$OUT/usr/share/X11/"

echo "== librerias en tiempo de ejecucion"
mkdir -p "$OUT/lib/x86_64-linux-gnu" "$OUT/lib64"
for f in "$OUT"/usr/bin/Xorg "$OUT"/usr/bin/xkbcomp $(find "$OUT/usr/lib/xorg/modules" -name '*.so'); do
  ldd "$f" 2>/dev/null | awk '/=> \//{print $3} /^\t?\/lib64\/ld-linux/{print $1}'
done | sort -u | while read -r l; do
  case $l in */ld-linux*) cp -L "$l" "$OUT/lib64/";; *) cp -L "$l" "$OUT/lib/x86_64-linux-gnu/";; esac
done
echo "== listo"; ls -l "$OUT/usr/bin/Xorg" "$OUT/usr/lib/xorg/modules/drivers" "$OUT/usr/lib/xorg/modules/input"
du -sh "$OUT"

