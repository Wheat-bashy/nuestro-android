#!/bin/bash
cd ~/../workspaces/nuestro-android/Opendroid_Remaked 2>/dev/null || true
mkdir -p bionic/lib64
for i in 1 2 3 4; do
  for f in bionic/bin/toybox bionic/lib64/*.so; do
    readelf -d "$f" 2>/dev/null | grep -o 'NEEDED.*\[.*\]' | sed 's/.*\[\(.*\)\]/\1/'
  done | sort -u | while read l; do
    [ -f "bionic/lib64/$l" ] || debugfs -R "dump /lib64/$l bionic/lib64/$l" sfs/system.img 2>/dev/null
  done
done
ls -lh bionic/lib64
