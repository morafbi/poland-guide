"""Daily updater for poland-guide (tvprofil PL -> guide_pl.txt + pl_en.json).
Source: https://tvprofil.com/pl/program/ + https://tvprofil.com/tvprogram/
Channels: HBO, HBO2, HBO3, Cinemax, Cinemax2, CANAL+ Premium/Film/Seriale/360, Ale Kino+
Output keeps HOTBIRD header + Cairo times (PL+1h). Never truncates, merges.
Requires: pip install playwright && playwright install chromium
Run in poland-guide repo root.
"""
import re, json, datetime

CHANNELS = {
    "HBO.pl": "hbo-pl",
    "HBO2.pl": "hbo2-pl",
    "HBO3.pl": "hbo3-pl",
    "Cinemax.pl": "cinemax-pl",
    "Cinemax2.pl": "cinemax-2-pl",
    "CanalPlusPremium.pl": "canal-premium-pl",
    "CanalPlusFilm.pl": "canal-film-pl",
    "CanalPlusSeriale.pl": "canal-seriale-pl",
    "CanalPlus360.pl": "canal-family-pl",
    "AleKino.pl": "ale-kino",
}

SID_MAP = {
    "HBO.pl": ("HBO Poland", "12284 H 27500 3/4 DVB-S2 8PSK SID 10510"),
    "HBO2.pl": ("HBO 2 Poland", "11488 H 27500 5/6 DVB-S2 8PSK SID 5108"),
    "HBO3.pl": ("HBO 3 Poland", "11488 H 27500 5/6 DVB-S2 8PSK SID 5113"),
    "Cinemax.pl": ("Cinemax Poland", "11449 H 27500 5/6 DVB-S2 8PSK + mirror 12616 H"),
    "Cinemax2.pl": ("Cinemax 2 Poland", "11449 H 27500 5/6 DVB-S2 8PSK"),
    "CanalPlusPremium.pl": ("CANAL+ Premium Poland", "11278 V 27500 3/4 DVB-S2 8PSK"),
    "CanalPlusFilm.pl": ("CANAL+ Film Poland", "11411 H 27500 5/6 DVB-S2 8PSK"),
    "CanalPlusSeriale.pl": ("CANAL+ Seriale Poland", "11411 H 27500 5/6 DVB-S2 8PSK"),
    "CanalPlus360.pl": ("CANAL+ 360 Poland", "11411 H 27500 5/6 DVB-S2 8PSK"),
    "AleKino.pl": ("Ale Kino+ Poland", "11411 H 27500 5/6 DVB-S2 8PSK"),
}
ORDER = ["HBO.pl", "HBO2.pl", "HBO3.pl", "Cinemax.pl", "Cinemax2.pl",
         "CanalPlusPremium.pl", "CanalPlusFilm.pl", "CanalPlusSeriale.pl",
         "CanalPlus360.pl", "AleKino.pl"]

def cairo_plus1(t):
    h, m = map(int, t.split(":"))
    v = (h * 60 + m + 60) % 1440
    return f"{v // 60:02d}:{v % 60:02d}"

def parse(text):
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    items = []
    i = 0
    while i < len(lines):
        if re.match(r"^\d{1,2}:\d{2}$", lines[i]):
            t = lines[i]
            if len(t) == 4:
                t = "0" + t
            if i + 1 >= len(lines):
                break
            pl = lines[i + 1].strip()
            if pl.lower() in ("niedziela", "poniedziałek", "wtorek", "środa",
                              "czwartek", "piątek", "sobota", "program tv",
                              "filmy", "seriale", "sport", "kino", "aktualności"):
                i += 1
                continue
            en = pl
            year = ""
            if i + 2 < len(lines):
                nxt = lines[i + 2].strip()
                if not re.match(r"^\d{1,2}:\d{2}$", nxt):
                    m = re.match(r"^(.+?)\s*\((\d{4})\)\s*$", nxt)
                    if m:
                        en = m.group(1).strip()
                        year = m.group(2)
                        i += 1
            if len(pl) >= 2 and "TOP " not in pl and "TvProfil" not in pl \
                    and "Zobacz" not in pl and "Załaduj" not in pl:
                items.append((t, pl, en, year))
            i += 2
        else:
            i += 1
    seen = set()
    uniq = []
    for x in items:
        if (x[0], x[1]) not in seen:
            seen.add((x[0], x[1]))
            uniq.append(x)
    return uniq

def main():
    from playwright.sync_api import sync_playwright
    all_data = {}
    with sync_playwright() as p:
        b = p.chromium.launch(headless=True)
        pg = b.new_page(user_agent="Mozilla/5.0")
        for ch, kanal in CHANNELS.items():
            # PL correct schedules; fallback generic tvprogram has same EN titles
            for base in (f"https://tvprofil.com/pl/program/#!kanal={kanal}",
                         f"https://tvprofil.com/tvprogram/#!kanal={kanal.replace('-pl','')}"):
                try:
                    print(f"loading {ch} -> {base}")
                    pg.goto(base, timeout=60000)
                    pg.wait_for_timeout(8000)
                    txt = pg.inner_text("body")
                    items = parse(txt)
                    print(f"  found {len(items)}")
                    if len(items) >= 5:
                        all_data[ch] = items
                        break
                except Exception as e:
                    print(f"  FAIL {ch}: {e}")
        b.close()

    today = str(datetime.date.today())
    header = (f"HOTBIRD 13E (13.0E) - POLISH PREMIUM BOUQUET - ENGLISH ONLY GUIDE\n"
              f"Sat: Hotbird 13F/13G 13.0E | Source: tvprofil.com/tvprogram daily via github.com/morafbi/poland-guide | Updated: {today} auto daily\n"
              f"All titles in ENGLISH. Times = Cairo local (Poland +1h). For subtitle search use EN title.\n")
    out = [header]
    pairs = []
    for ch in ORDER:
        items = all_data.get(ch, [])
        name, sat = SID_MAP[ch]
        out.append(f"--- {name} ---")
        out.append(sat)
        for t, pl, en, year in items:
            tc = cairo_plus1(t)
            if en and year:
                out.append(f"{tc} {en} ({year})")
            elif en:
                out.append(f"{tc} {en}")
            else:
                out.append(f"{tc} {pl}")
            pairs.append({"pl": pl, "en": en if en != pl else pl,
                          "year": year, "imdb": "", "ch": ch})
        out.append("")
    open("guide_pl.txt", "w", encoding="utf-8").write("\n".join(out))
    # merge pl_en.json (keep old, add new)
    try:
        old = json.load(open("pl_en.json", encoding="utf-8"))
        mp = {x.get("pl"): x for x in old.get("pairs", [])}
    except Exception:
        mp = {}
    for pr in pairs:
        if pr["pl"] not in mp:
            mp[pr["pl"]] = pr
        else:
            if pr["en"] != pr["pl"] and mp[pr["pl"]].get("en") == mp[pr["pl"]].get("pl"):
                mp[pr["pl"]]["en"] = pr["en"]
            if pr["year"] and not mp[pr["pl"]].get("year"):
                mp[pr["pl"]]["year"] = pr["year"]
    json.dump({"updated": today, "source": "tvprofil.com/tvprogram",
               "count": len(mp), "pairs": list(mp.values())},
              open("pl_en.json", "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    print(f"wrote guide_pl.txt + pl_en.json count={len(mp)}")

if __name__ == "__main__":
    main()
