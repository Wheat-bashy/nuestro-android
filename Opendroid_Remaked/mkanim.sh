rm -rf anim && mkdir anim
ffmpeg -v error -i bootanim.mp4 -r 12 -vf "crop=1254:440:26:170,scale=800:280,pad=800:600:0:160:black" -pix_fmt bgra -c:v rawvideo -f image2 anim/%03d.raw
ls anim | wc -l
