grep -q VERSION_CODENAME os-release || echo 'VERSION_CODENAME="Rusty Manage"' >> os-release
cat > fastfetch.jsonc << 'EOT'
{
  "modules": [
    "title", "separator",
    { "type": "os", "format": "OpenDroid 1.0 (Rusty Manage) x86_64" },
    "kernel", "uptime", "packages", "shell", "terminal", "cpu", "memory"
  ]
}
EOT
cat > bootstart.sh << 'EOT'
[ -c /dev/fb0 ] && [ -d /anim ] || exit 0
/bin/sh /bin/bootplay.sh &
EOT
cat > bootplay.sh << 'EOT'
while [ ! -f /tmp/boot_done ]; do
  for f in /anim/*.raw; do
    [ -f /tmp/boot_done ] && break
    cat $f > /dev/fb0
    sleep 0.08
  done
done
EOT
cat > bootstop.sh << 'EOT'
touch /tmp/boot_done
sleep 0.3
printf '\033c' 2>/dev/null > /dev/tty0
EOT
for f in rootfs/init build.sh; do
  sed -i '/anim\/\*\.raw/d' $f
  grep -q bootstart $f || sed -i '/mount -t devtmpfs none/a /bin/sh /bin/bootstart.sh' $f
  grep -q bootstop $f || sed -i '/echo "Bienvenido a/i /bin/sh /bin/bootstop.sh' $f
  sed -i 's/Bienvenido a nuestro Android/Bienvenido a OpenDroid - Rusty Manage/' $f
done
grep -q bootplay build64.sh || sed -i '/cp -a rootfs rootfs64/a cp bootstart.sh bootplay.sh bootstop.sh rootfs64/bin/; chmod +x rootfs64/bin/boot*.sh' build64.sh
grep -q 'quiet loglevel' rungui.sh || sed -i 's/video=Virtual-1:800x600/& quiet loglevel=3 vt.global_cursor_default=0/' rungui.sh
