#!/bin/sh
# Synthesizes Media/*.ogg with ffmpeg. From the repo root:  sh tools/sounds.sh
# make <name> <seconds> <expression of t>
make() {
    ffmpeg -v error -y -f lavfi -i "aevalsrc='$3':s=44100:d=$2" -af "afade=t=out:st=$(echo "$2" | awk '{print $1 * 0.75}'):d=$(echo "$2" | awk '{print $1 * 0.25}')" \
        -ac 1 -c:a libvorbis -q:a 5 "Media/$1.ogg"
}

# the mouse goes from one icon to the next: heard very often, so tiny and quiet
make Tick 0.05 "0.16*sin(2*PI*1900*t)*exp(-140*t)*(1-exp(-4000*t))+0.05*(2*random(0)-1)*exp(-900*t)"
# the bar opens and closes: two soft notes, rising and falling
make Open 0.22 "0.16*sin(2*PI*(420*t+1300*t*t))*exp(-14*t)*(1-exp(-200*t))"
make Close 0.20 "0.14*sin(2*PI*(700*t-1100*t*t))*exp(-16*t)*(1-exp(-200*t))"
# a dragged icon falls into its place
make Drop 0.12 "0.5*sin(2*PI*(230*t-420*t*t))*exp(-34*t)*(1-exp(-1500*t))+0.12*(2*random(0)-1)*exp(-500*t)"
# an icon is taken out: a short tone that rises quickly, like a bubble
make Pop 0.16 "0.85*sin(2*PI*(380*t+5200*t*t))*exp(-38*t)*(1-exp(-1500*t))+0.25*(2*random(0)-1)*exp(-400*t)"
