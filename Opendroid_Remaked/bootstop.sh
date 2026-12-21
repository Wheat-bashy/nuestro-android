touch /tmp/boot_done
sleep 0.3
printf '\033c' 2>/dev/null > /dev/tty0
