rm -rf stubs && mkdir stubs
for l in libjnigraphics libmediandk libcamera2ndk; do
  nm -D --defined-only bionic/lib64/$l.so | awk '$2~/^[TtWw]$/{print "void *" $3 "(void){return 0;}"} $2~/^[BbDdRr]$/{print "char " $3 "[64];"}' | sort -u > stubs/$l.c
  gcc -shared -fPIC -nostdlib -Wl,-soname,$l.so -o stubs/$l.so stubs/$l.c
done
rm -rf bionic/min && mkdir bionic/min
cp bionic/lib64/libc.so bionic/lib64/libm.so bionic/lib64/libdl.so bionic/min/
queue="bionic/bin/toybox"
while [ -n "$queue" ]; do
  next=""
  for f in $queue; do
    for l in $(readelf -d $f 2>/dev/null | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p'); do
      [ -f bionic/min/$l ] && continue
      [ -f bionic/lib64/$l ] || continue
      cp bionic/lib64/$l bionic/min/$l
      next="$next bionic/min/$l"
    done
  done
  queue=$next
done
ls bionic/min stubs/*.so
