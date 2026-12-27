#!/usr/bin/env python3
"""Adds a phone's status bar over the bare Android screens of StoreScreenshotTest:
statusbar.py <screens cs|en> <out>, needs ImageMagick. The top row carries on under it."""
import glob, os, subprocess, sys
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../SlowDownRadijo/Resources/Fonts/Manrope-Bold.ttf")
NAMES = {"1_home": "1 home", "2_chat": "2 chat", "3_profile": "3 profile", "4_stats": "4 stats", "5_programme": "5 programme", "6_message": "6 message", "7_halloffame": "7 halloffame", "8_tracklist": "8 tracklist"}
os.makedirs(sys.argv[2], exist_ok=True)
for file in glob.glob(sys.argv[1] + "/*.png"):
    name = os.path.splitext(os.path.basename(file))[0]
    subprocess.run(["magick", "(", file, "-crop", "x1+0+0", "+repage", "-resize", "x112!", ")", file, "-append", "-fill", "white",
        "-font", FONT, "-pointsize", "39", "-annotate", "+66+72", "9:41",
        "-draw", "path 'M 846,48 a 34,34 0 0 1 44,0 L 868,74 Z'", "-draw", "path 'M 938,42 L 938,74 L 906,74 Z'",
        "-draw", "roundrectangle 962,40 980,74 4,4", "-draw", "rectangle 967,36 975,42", f"{sys.argv[2]}/{NAMES[name]}.png"], check=True)
