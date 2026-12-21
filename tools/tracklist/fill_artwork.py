#!/usr/bin/env python3
"""Adds covers and Apple Music links (iTunes lookup) to `rows` from the log
of a run made without them. rows.json in, rows.json out; found ones are kept
in a cache beside it so it can run again."""
import json, re, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
src, dst = sys.argv[1], sys.argv[2]
rows = json.load(open(src))
try: cache = json.load(open(dst + ".cache"))
except FileNotFoundError: cache = {}
words = lambda s: {w for w in re.split(r"\W+", s.lower()) if len(w) > 2}
def find(row):
    key = row["artist"] + "|" + row["title"]
    if key in cache: return
    title = re.sub(r"[\(\[].*", "", row["title"]).strip() or row["title"]
    q = urllib.parse.urlencode({"term": f'{row["artist"]} {title}', "entity": "song", "limit": 5, "country": "cz"})
    try: found = json.load(urllib.request.urlopen("https://itunes.apple.com/search?" + q, timeout=15))["results"]
    except Exception as error: print("later:", key, error); return
    for r in found:
        if words(title) & words(r["trackName"]) and words(row["artist"]) & words(r["artistName"]):
            cache[key] = [r["artworkUrl100"].replace("100x100bb", "600x600bb"), r["trackViewUrl"]]; return
    cache[key] = [None, None]
with ThreadPoolExecutor(4) as pool: list(pool.map(find, rows))
json.dump(cache, open(dst + ".cache", "w"))
for row in rows:
    art, link = cache.get(row["artist"] + "|" + row["title"], [None, None])
    if art: row["artwork_url"] = art
    if link: row["apple_music_url"] = link
json.dump(rows, open(dst, "w"), ensure_ascii=False)
print(len(rows), "songs,", sum("artwork_url" in r for r in rows), "with a cover")
