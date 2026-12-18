#!/usr/bin/env python3
"""App Store screenshots with a caption, in the station's colours.

Takes the plain screens from AppStoreScreenshotTests ("cs 1 home.png", ...)
and puts each on a 1320 x 2868 card: a benefit in Manrope ExtraBold at the
top, the screen in a phone outline below it, over the app's night blue with
soft clouds in the colours of the home screen's own (HeaderClouds). The
clouds run on from card to card, so the five read as one strip in the App
Store.

    python3 tools/appstore/frame.py <screens dir> <output dir> [style] [--play]

With --bare the screen stands on its own, without a phone outline.
With --play the cards are 1080 x 1920 (Google Play's 9:16) instead of
1320 x 2868, for the Android screens from StoreScreenshotTest.
With --ipad the cards are 2064 x 2752 (App Store Connect's 13" iPad slot),
for screens from the iPad Pro 13-inch simulator.

Styles (the background): clouds (the one in use, the default), panorama
(the sunset strip of 1.0), glow, sun, red, night.

Needs Pillow. Run by the appstore-screenshots job in
.github/workflows/ui-tests.yml.
"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = os.path.join(ROOT, "SlowDownRadijo/Resources/Fonts/Manrope-ExtraBold.ttf")

NIGHT = (18, 14, 37)        # Theme.background #120E25
LIVE_RED = (219, 48, 78)    # Theme.liveRed
SUN_YELLOW = (250, 184, 23)
SUN_ORANGE = (232, 101, 43)
SUN_RED = (224, 74, 79)
VIOLET = (107, 79, 191)
LAVENDER = (184, 175, 220)  # Theme.mutedText

# The home screen's clouds (Views/Home/HeaderClouds.swift).
CLOUD_RED = (196, 24, 58)       # #C4183A
CLOUD_VIOLET = (107, 63, 160)   # #6B3FA0
CLOUD_PINK = (224, 32, 106)     # #E0206A
CLOUD_INDIGO = (59, 31, 122)    # #3B1F7A
CLOUD_LILAC = (155, 127, 212)   # #9B7FD4

# The clouds behind all five cards, laid out on one 5-card-wide strip
# (x 0…6600, y 0…2868): centre x, centre y, radius x, radius y, colour,
# strength. Most sit around the captions; the ones at 1320, 2640, 3960
# and 5280 straddle two cards so each card runs on into the next. A few
# lower ones show beside and below the phones. Bigger, softer and fainter
# than the app's own, so the phone's screen reads as the same light seen
# closer, not a second layer competing with it.
CLOUDS = [
    (560, 260, 820, 640, CLOUD_RED, 0.55),
    (1320, 120, 760, 600, CLOUD_VIOLET, 0.55),
    (2080, 430, 700, 560, CLOUD_PINK, 0.38),
    (2640, 180, 860, 660, CLOUD_RED, 0.5),
    (3360, 470, 760, 620, CLOUD_INDIGO, 0.75),
    (3960, 150, 800, 620, CLOUD_VIOLET, 0.55),
    (4640, 400, 760, 580, CLOUD_PINK, 0.4),
    (5280, 190, 860, 660, CLOUD_RED, 0.5),
    (6150, 420, 720, 600, CLOUD_LILAC, 0.32),
    (0, 2050, 560, 620, CLOUD_VIOLET, 0.4),
    (1320, 2350, 640, 560, CLOUD_INDIGO, 0.6),
    (2640, 2550, 600, 520, CLOUD_LILAC, 0.22),
    (3960, 2250, 640, 600, CLOUD_RED, 0.3),
    (5280, 2500, 600, 520, CLOUD_VIOLET, 0.42),
    (6600, 2150, 560, 600, CLOUD_INDIGO, 0.55),
    (6600, 160, 840, 640, CLOUD_PINK, 0.42),
    (7360, 420, 760, 600, CLOUD_VIOLET, 0.5),
    (7920, 2400, 600, 560, CLOUD_RED, 0.3),
]

# Per screen: the caption in each language and the glow behind it
# (colour, centre x as a fraction of the width).
SCREENS = {
    "1 home": {
        "cs": "Hudba vybraná lidmi,\nne algoritmy",
        "en": "Music picked by people,\nnot algorithms",
        "glow": [(SUN_ORANGE, 0.15), (SUN_RED, 0.85)],
    },
    "2 chat": {
        "cs": "Piš si s ostatními\nběhem vysílání",
        "en": "Chat with listeners\nduring the show",
        "glow": [(SUN_RED, 0.1), (VIOLET, 0.9)],
    },
    "3 profile": {
        "cs": "Staň se\nSlowriderem",
        "en": "Become\na Slowrider",
        "glow": [(VIOLET, 0.2), (LIVE_RED, 0.95)],
    },
    "4 stats": {
        "cs": "Týdenní a měsíční\nžebříček posluchačů",
        "en": "Weekly and monthly\nlistener leaderboards",
        "glow": [(LIVE_RED, 0.1), (SUN_ORANGE, 0.9)],
    },
    "5 programme": {
        "cs": "Celý týden programu\ns připomínkami",
        "en": "The whole week's shows,\nwith reminders",
        "glow": [(VIOLET, 0.2), (LIVE_RED, 0.95)],
    },
    "7 halloffame": {
        "cs": "Síň slávy\nposluchačů měsíce",
        "en": "Hall of Fame:\nlisteners of the month",
        "glow": [(SUN_YELLOW, 0.15), (SUN_ORANGE, 0.85)],
    },
    "7 contest": {
        "cs": "Soutěž o ceny\nod rádia",
        "en": "Win prizes\nfrom the station",
        "glow": [(SUN_YELLOW, 0.15), (SUN_ORANGE, 0.85)],
    },
    "6 message": {
        "cs": "Pošli vzkaz\npřímo do vysílání",
        "en": "Send a voice message\nstraight to the studio",
        "glow": [(SUN_ORANGE, 0.1), (SUN_YELLOW, 0.85)],
    },
}

PHONE_W = 960                 # the screen's width on the card
BEZEL = 26
SCREEN_RADIUS = 118
PHONE_TOP = 640
CAPTION_SIZE = 92
CAPTION_Y = 330
BARE = False  # --bare: the screen without a phone outline


ORDER = list(SCREENS)


def fade(strength=0.85, length=1.45):
    """Opaque at the top, gone by about two thirds down."""
    mask = Image.linear_gradient("L").resize((W, H))
    return mask.point(lambda v: int(max(0, 255 - v * length) * strength))


def glow_background(glows):
    card = Image.new("RGB", (W, H), NIGHT)
    layer = Image.new("RGB", (W, H), NIGHT)
    draw = ImageDraw.Draw(layer)
    for colour, x in glows:
        cx, cy, r = int(W * x), 260, 1050
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=colour)
    layer = layer.filter(ImageFilter.GaussianBlur(320))
    # Strong at the top, gone by two thirds down.
    mask = Image.linear_gradient("L").resize((W, H))
    mask = mask.point(lambda v: int(max(0, 255 - v * 1.45) * 0.85))
    card.paste(layer, (0, 0), mask)
    return card


def panorama_background(index):
    """One sunset running across all five cards: yellow, orange, red,
    the app's red, violet."""
    stops = [SUN_YELLOW, SUN_ORANGE, SUN_RED, LIVE_RED, VIOLET, (60, 40, 140)]
    total = W * len(ORDER)
    strip = Image.new("RGB", (len(stops), 1))
    for i, c in enumerate(stops):
        strip.putpixel((i, 0), c)
    row = strip.resize((total, 1), Image.BILINEAR).crop((index * W, 0, index * W + W, 1))
    layer = row.resize((W, H))
    card = Image.new("RGB", (W, H), NIGHT)
    card.paste(layer, (0, 0), fade(0.9, 1.3))
    return card


_cloud_strip = None


def cloud_strip():
    """All five cards' background at once (drawn at a quarter size, as it's
    only soft blur), so the clouds cross from one card to the next."""
    global _cloud_strip
    if _cloud_strip is None:
        k = 4
        sw, sh = W * len(ORDER) // k, H // k
        strip = Image.new("RGB", (sw, sh), NIGHT)
        for cx, cy, rx, ry, colour, strength in CLOUDS:
            mask = Image.new("L", (sw, sh), 0)
            ImageDraw.Draw(mask).ellipse(((cx - rx) / k, (cy - ry) / k, (cx + rx) / k, (cy + ry) / k),
                                         fill=int(255 * strength))
            mask = mask.filter(ImageFilter.GaussianBlur(300 / k))
            strip.paste(Image.new("RGB", (sw, sh), colour), (0, 0), mask)
        _cloud_strip = strip.resize((W * len(ORDER), H), Image.BICUBIC)
    return _cloud_strip


def clouds_background(index):
    return cloud_strip().crop((index * W, 0, index * W + W, H)).copy()


def sun_background(index):
    """The logo's striped sun rising behind the phone, on night blue."""
    card = Image.new("RGB", (W, H), NIGHT)
    d = 1500
    cx, cy = W // 2, 1250
    grad = Image.new("RGB", (1, 3))
    for i, c in enumerate([SUN_YELLOW, SUN_ORANGE, SUN_RED]):
        grad.putpixel((0, i), c)
    sun = grad.resize((d, d), Image.BILINEAR)
    mask = Image.new("L", (d, d), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((0, 0, d - 1, d - 1), fill=255)
    # Gaps that widen towards the bottom, like the logo's sun.
    y, gap, band = 0, 6, 120
    while y < d:
        y += band
        md.rectangle((0, y, d, y + gap), fill=0)
        y += gap
        band = max(40, band - 9)
        gap += 7
    halo = Image.new("RGB", (W, H), NIGHT)
    ImageDraw.Draw(halo).ellipse((cx - d // 2 - 200, cy - d // 2 - 200, cx + d // 2 + 200, cy + d // 2 + 200),
                                 fill=SUN_RED)
    halo = halo.filter(ImageFilter.GaussianBlur(260))
    card = Image.blend(card, halo, 0.35)
    card.paste(sun, (cx - d // 2, cy - d // 2), mask)
    return card


def red_background(index):
    """The app's red only, glowing from the top."""
    x = [0.2, 0.8, 0.35, 0.65, 0.5][index]
    return glow_background([(LIVE_RED, x)])


def night_background(index):
    """Night blue with a faint violet light, the caption in sunset
    colours instead."""
    return glow_background([((60, 40, 120), 0.5)])


def background(spec, style):
    index = ORDER.index(spec)
    if style == "clouds":
        return clouds_background(index)
    if style == "panorama":
        return panorama_background(index)
    if style == "sun":
        return sun_background(index)
    if style == "red":
        return red_background(index)
    if style == "night":
        return night_background(index)
    return glow_background(SCREENS[spec]["glow"])


def rounded(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    return mask


def frame(screen_path, lang, key, out_path, style="clouds"):
    spec = SCREENS[key]
    card = background(key, style)

    # Caption.
    draw = ImageDraw.Draw(card)
    font = ImageFont.truetype(FONT, CAPTION_SIZE)
    text = spec[lang]
    box = draw.multiline_textbbox((0, 0), text, font=font, spacing=26, align="center")
    tw, th = box[2] - box[0], box[3] - box[1]
    origin = ((W - tw) / 2 - box[0], CAPTION_Y - th / 2 - box[1])
    if style == "night":
        # The caption in the logo's sunset gradient.
        grad = Image.new("RGB", (1, 3))
        for i, c in enumerate([SUN_YELLOW, SUN_ORANGE, SUN_RED]):
            grad.putpixel((0, i), c)
        fill = grad.resize((W, int(th) + 40), Image.BILINEAR)
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).multiline_text(origin, text, font=font, fill=255, spacing=26, align="center")
        full = Image.new("RGB", (W, H))
        full.paste(fill, (0, int(CAPTION_Y - th / 2) - 20))
        card.paste(full, (0, 0), mask)
    else:
        draw.multiline_text(origin, text, font=font, fill=(255, 255, 255), spacing=26, align="center")

    screen = Image.open(screen_path).convert("RGB")
    if BARE:
        # No phone: the screen itself with rounded corners and a soft shadow.
        sh = round(screen.height * PHONE_W / screen.width)
        screen = screen.resize((PHONE_W, sh), Image.LANCZOS)
        px = (W - PHONE_W) // 2
        shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).rounded_rectangle((px, PHONE_TOP + 24, px + PHONE_W, PHONE_TOP + 24 + sh), 48, fill=(0, 0, 0, 140))
        shadow = shadow.filter(ImageFilter.GaussianBlur(44))
        card = Image.alpha_composite(card.convert("RGBA"), shadow)
        card.paste(screen, (px, PHONE_TOP), rounded(screen.size, 48))
        card.convert("RGB").save(out_path)
        return

    # The screen in a phone outline, with a soft shadow.
    sh = round(screen.height * PHONE_W / screen.width)
    screen = screen.resize((PHONE_W, sh), Image.LANCZOS)
    pw, ph = PHONE_W + 2 * BEZEL, sh + 2 * BEZEL
    px = (W - pw) // 2

    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((px, PHONE_TOP + 30, px + pw, PHONE_TOP + 30 + ph),
                                             SCREEN_RADIUS + BEZEL, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(50))
    card = Image.alpha_composite(card.convert("RGBA"), shadow)

    body = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle((0, 0, pw - 1, ph - 1), SCREEN_RADIUS + BEZEL, fill=(12, 10, 22, 255))
    # A thin light edge, like the phone's rim catching the glow.
    bd.rounded_rectangle((0, 0, pw - 1, ph - 1), SCREEN_RADIUS + BEZEL, outline=(*LAVENDER, 90), width=3)
    body.paste(screen, (BEZEL, BEZEL), rounded(screen.size, SCREEN_RADIUS))
    card.alpha_composite(body, (px, PHONE_TOP))

    card.convert("RGB").save(out_path)


def use_play_size():
    """Google Play wants 9:16 (1080 x 1920): the same card, drawn at
    1320 x 2347 with a smaller phone, scaled down on save."""
    global H, PHONE_W, PHONE_TOP, SCREEN_RADIUS, CLOUDS, _cloud_strip
    scale = 2347 / H
    CLOUDS = [(cx, cy * scale, rx, ry * scale, c, k) for cx, cy, rx, ry, c, k in CLOUDS]
    H, PHONE_W, PHONE_TOP, SCREEN_RADIUS = 2347, 860, 600, 70
    _cloud_strip = None


def use_ipad_size():
    """App Store Connect's 13" iPad slot (2064 x 2752): a wider card, the
    clouds stretched to it, and the screen in a tablet outline."""
    global W, H, PHONE_W, PHONE_TOP, SCREEN_RADIUS, BEZEL, CLOUDS, CAPTION_SIZE, CAPTION_Y, _cloud_strip
    sx, sy = 2064 / W, 2752 / H
    CLOUDS = [(cx * sx, cy * sy, rx * sx, ry * sy, c, k) for cx, cy, rx, ry, c, k in CLOUDS]
    W, H = 2064, 2752
    PHONE_W, PHONE_TOP, SCREEN_RADIUS, BEZEL = 1480, 600, 56, 30
    CAPTION_SIZE, CAPTION_Y = 104, 320
    _cloud_strip = None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--ipad" in sys.argv:
        use_ipad_size()
    play = "--play" in sys.argv
    global BARE
    BARE = "--bare" in sys.argv
    src, out = args[0], args[1]
    style = args[2] if len(args) > 2 else "clouds"
    if play:
        use_play_size()
    os.makedirs(out, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(src, "*"))):
        name = os.path.splitext(os.path.basename(path))[0].replace("_", " ")
        lang, key = name.split(" ", 1)
        if key not in SCREENS or lang not in ("cs", "en"):
            continue
        target = os.path.join(out, f"{lang} {key}.png")
        frame(path, lang, key, target, style)
        if play:
            Image.open(target).convert("RGB").resize((1080, 1920), Image.LANCZOS).save(target)
        print(target)


if __name__ == "__main__":
    main()
