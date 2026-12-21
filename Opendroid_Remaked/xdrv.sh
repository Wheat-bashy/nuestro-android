#!/bin/sh
. /etc/tenv
cd $HOME || exit 1
for k in fbdev evdev; do
  f=$(ls /src 2>/dev/null | grep "$k" | sort -V | tail -1)
  echo "== $k -> $f"
  [ -n "$f" ] || { echo "falta $k en /src"; continue; }
  rm -rf b-$k; mkdir b-$k
  case $f in *.xz) xz -dc /src/$f;; *) gzip -dc /src/$f;; esac | tar x -C b-$k || continue
  cd b-$k/* || continue
  if ./configure --prefix=$PREFIX > ../$k.log 2>&1 && make -j2 >> ../$k.log 2>&1 && make install >> ../$k.log 2>&1; then
    echo "OK $k"
  else
    echo "FALLO $k"; tail -5 ../$k.log
  fi
  cd ../..
done
ls $PREFIX/lib/xorg/modules/drivers $PREFIX/lib/xorg/modules/input
