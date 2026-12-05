#!/usr/bin/env python3
"""Builds data/adhkar/adhkar.json: the curated adhkar, with every Arabic text taken from the cleared
Quran and hadith sources, never typed by hand (except a few one-line phrases that are checked against
the hadith they cite).

  python3 data/scripts/build_adhkar.py          # writes data/adhkar/adhkar.json, prints a report

Quran items only carry a reference: the app reads the text from the base pack. Hadith items carry the
supplication cut out of the cited hadith (vowel marks kept) and the hadith's pack and number. Each cut is
located by anchors on the normalized text, so a wrong anchor fails loudly instead of cutting wrong words.
"""
import csv, json, re, sys, unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "data/raw/hadith-open-hadith-data-ar/repo"
OUT = ROOT / "data/adhkar/adhkar.json"
csv.field_size_limit(10**9)

COLLECTIONS = {  # key -> (folder, pack id)
    "bukhari": ("Sahih_Al-Bukhari", "hadith-bukhari"),
    "muslim": ("Sahih_Muslim", "hadith-muslim"),
    "abudawud": ("Sunan_Abu-Dawud", "hadith-abudawud"),
    "tirmidhi": ("Sunan_Al-Tirmidhi", "hadith-tirmidhi"),
    "nasai": ("Sunan_Al-Nasai", "hadith-nasai"),
    "ibnmajah": ("Sunan_Ibn-Maja", "hadith-ibnmajah"),
}

def clean(t):  # same as packer/src/hadith.rs `clean`
    return " ".join(w for w in re.split(r"[\s‏‎]+", t) if w)

def norm(t):
    out = []
    for c in t:
        if unicodedata.category(c) == "Mn" or c == "ـ":
            continue
        c = {"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ة": "ه"}.get(c, c)
        out.append(c if c.isalnum() else " ")
    return " ".join("".join(out).split())

_cache = {}
def load(key):
    if key not in _cache:
        folder, _ = COLLECTIONS[key]
        f = next(p for p in (RAW / folder).iterdir() if "mushakkala" in p.name)
        rows = list(csv.reader(open(f, encoding="utf-8")))
        _cache[key] = [(int(r[0]), clean(r[1])) for r in rows]
    return _cache[key]

def cut(text, start, end, begin_at=None):
    """The slice of `text` (vowelled) from the first normalized `start` to the end of the first
    normalized `end` after it. Works on an index map from normalized to original characters."""
    keep, idx = [], []
    prev_space = True
    for i, c in enumerate(text):
        if unicodedata.category(c) == "Mn" or c == "ـ":
            continue
        c = {"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ة": "ه"}.get(c, c)
        c = c if c.isalnum() else " "
        if c == " ":
            if prev_space:
                continue
            prev_space = True
        else:
            prev_space = False
        keep.append(c); idx.append(i)
    n = "".join(keep)
    begin = max(0, n.find(norm(begin_at))) if begin_at else 0
    s = n.find(norm(start), begin)
    if s < 0: return None
    e = n.find(norm(end), s)
    if e < 0: return None
    e += len(norm(end))
    stop = idx[e - 1] + 1
    while stop < len(text) and (unicodedata.category(text[stop]) == "Mn" or text[stop] == "\u0640"):
        stop += 1  # the last letter keeps its vowel marks
    return text[idx[s]: stop].strip()

def find(key, anchor, nth=0):
    a = norm(anchor)
    hits = [(num, t) for num, t in load(key) if a in norm(t)]
    return hits[nth] if len(hits) > nth else None

# --- the curation (our own work: selection, order, counts, titles) ------------------------------------
def Q(id, section, count, title, surah, a, b=None): return dict(id=id, section=section, count=count, title=title, quran=[surah, a, b or a])
def H(id, section, count, title, key, find_, start, end, nth=0, literal=None, note=None): return dict(id=id, section=section, count=count, title=title, hadith=key, find=find_, start=start, end=end, nth=nth, literal=literal, note=note)

SECTIONS = [
    ("morning-evening", {"ar": "أذكار الصباح والمساء", "en": "Morning and evening", "fr": "Matin et soir"}),
    ("after-prayer", {"ar": "أذكار بعد الصلاة", "en": "After the prayer", "fr": "Après la prière"}),
    ("sleep-waking", {"ar": "النوم والاستيقاظ", "en": "Sleep and waking", "fr": "Sommeil et réveil"}),
    ("home", {"ar": "المنزل", "en": "Home", "fr": "Maison"}),
    ("food", {"ar": "الطعام", "en": "Food", "fr": "Repas"}),
    ("purity", {"ar": "الخلاء والوضوء", "en": "Toilet and wudu", "fr": "Toilettes et ablutions"}),
    ("travel", {"ar": "السفر", "en": "Travel", "fr": "Voyage"}),
    ("distress", {"ar": "الكرب", "en": "Distress", "fr": "Détresse"}),
    ("quran-duas", {"ar": "أدعية من القرآن", "en": "Duas from the Quran", "fr": "Invocations du Coran"}),
]

T = lambda ar, en, fr: {"ar": ar, "en": en, "fr": fr}
ITEMS = [
    Q("kursi-morning", "morning-evening", 1, T("آية الكرسي", "Ayat al-Kursi", "Ayat al-Kursi"), 2, 255),
    Q("ikhlas-morning", "morning-evening", 3, T("سورة الإخلاص", "Surat al-Ikhlas", "Sourate al-Ikhlas"), 112, 1, 4),
    Q("falaq-morning", "morning-evening", 3, T("سورة الفلق", "Surat al-Falaq", "Sourate al-Falaq"), 113, 1, 5),
    Q("nas-morning", "morning-evening", 3, T("سورة الناس", "Surat an-Nas", "Sourate an-Nas"), 114, 1, 6),
    H("amsayna", "morning-evening", 1, T("أمسينا وأمسى الملك لله", "We have reached the evening", "Nous voici au soir"), "muslim", "أمسينا وأمسى الملك لله", "أمسينا وأمسى الملك لله", "وحده لا شريك له", note=T("في الصباح يقول: «أصبحنا وأصبح الملك لله» ويقول الباقي كما هو.", "In the morning say «aṣbaḥnā wa aṣbaḥa l-mulku lillāh» and the rest the same.", "Le matin, dire « aṣbaḥnā wa aṣbaḥa l-mulku lillāh » et le reste de même.")),
    H("sayyid-istighfar", "morning-evening", 1, T("سيد الاستغفار", "The master of seeking forgiveness", "Le maître de l'istighfar"), "bukhari", "سيد الاستغفار", "اللهم أنت ربي لا إله إلا أنت", "لا يغفر الذنوب إلا أنت"),
    H("bismillah-la-yadurr", "morning-evening", 3, T("بسم الله الذي لا يضر مع اسمه شيء", "In the name of Allah, with whose name nothing harms", "Au nom d'Allah, avec le nom duquel rien ne nuit"), "abudawud", "بسم الله الذي لا يضر مع اسمه شيء", "بسم الله الذي لا يضر", "السميع العليم"),
    H("radiytu", "morning-evening", 3, T("رضيت بالله ربا", "I am pleased with Allah as Lord", "Je suis satisfait d'Allah comme Seigneur"), "abudawud", "رضيت بالله ربا وبالإسلام دينا وبمحمد رسولا", "رضيت بالله ربا", "رسولا"),
    H("subhanallah-100", "morning-evening", 100, T("سبحان الله وبحمده", "Glory and praise to Allah", "Gloire et louange à Allah"), "muslim", "سبحان الله وبحمده مائة مرة", "سبحان الله وبحمده", "وبحمده"),
    H("afini", "morning-evening", 3, T("اللهم عافني في بدني", "O Allah, grant me health in my body", "Ô Allah, accorde-moi la santé dans mon corps"), "abudawud", "اللهم عافني في بدني", "اللهم عافني في بدني", "لا إله إلا أنت"),
    H("istighfar-3", "after-prayer", 3, T("أستغفر الله", "I seek Allah's forgiveness", "Je demande pardon à Allah"), "muslim", "اللهم أنت السلام ومنك السلام", "أستغفر الله", "أستغفر الله"),
    H("antas-salam", "after-prayer", 1, T("اللهم أنت السلام", "O Allah, You are Peace", "Ô Allah, Tu es la Paix"), "muslim", "اللهم أنت السلام ومنك السلام", "اللهم أنت السلام", "ذا الجلال والإكرام"),
    H("subhanallah-33", "after-prayer", 33, T("سبحان الله", "Glory be to Allah", "Gloire à Allah"), "muslim", "ثلاثا وثلاثين وحمد الله ثلاثا وثلاثين", "سبحان الله", "سبحان الله", literal="سُبْحَانَ اللَّهِ"),
    H("alhamdulillah-33", "after-prayer", 33, T("الحمد لله", "Praise be to Allah", "Louange à Allah"), "muslim", "ثلاثا وثلاثين وحمد الله ثلاثا وثلاثين", "الحمد لله", "الحمد لله", literal="الْحَمْدُ لِلَّهِ"),
    H("allahu-akbar-33", "after-prayer", 33, T("الله أكبر", "Allah is the Greatest", "Allah est le Plus Grand"), "muslim", "ثلاثا وثلاثين وحمد الله ثلاثا وثلاثين", "الله أكبر", "الله أكبر", literal="اللَّهُ أَكْبَرُ"),
    H("tahlil-100", "after-prayer", 1, T("لا إله إلا الله وحده لا شريك له", "There is no god but Allah alone", "Il n'y a de dieu qu'Allah seul"), "muslim", "تمام المائة لا إله إلا الله وحده لا شريك له", "لا إله إلا الله وحده", "قدير"),
    Q("kursi-prayer", "after-prayer", 1, T("آية الكرسي", "Ayat al-Kursi", "Ayat al-Kursi"), 2, 255),
    H("bismika-amutu", "sleep-waking", 1, T("باسمك اللهم أموت وأحيا", "In Your name, O Allah, I die and live", "En Ton nom, ô Allah, je meurs et je vis"), "bukhari", "باسمك اللهم أموت وأحيا", "باسمك", "وأحيا"),
    Q("kursi-sleep", "sleep-waking", 1, T("آية الكرسي", "Ayat al-Kursi", "Ayat al-Kursi"), 2, 255),
    Q("baqara-last", "sleep-waking", 1, T("آخر آيتين من البقرة", "The last two ayat of al-Baqara", "Les deux derniers versets d'al-Baqara"), 2, 285, 286),
    H("alhamdu-ahyana", "sleep-waking", 1, T("الحمد لله الذي أحيانا", "Praise be to Allah who gave us life", "Louange à Allah qui nous a redonné vie"), "bukhari", "الحمد لله الذي أحيانا بعد ما أماتنا", "الحمد لله الذي أحيانا", "النشور"),
    H("home-enter", "home", 1, T("دخول المنزل", "Entering the home", "Entrer à la maison"), "abudawud", "بسم الله ولجنا وبسم الله خرجنا", "بسم الله ولجنا", "توكلنا"),
    H("home-leave", "home", 1, T("الخروج من المنزل", "Leaving the home", "Sortir de la maison"), "abudawud", "بسم الله توكلت على الله لا حول ولا قوة إلا بالله", "بسم الله توكلت على الله", "إلا بالله"),
    H("food-before", "food", 1, T("قبل الطعام", "Before eating", "Avant de manger"), "abudawud", "فليذكر اسم الله تعالى", "بسم الله", "بسم الله", literal="بِسْمِ اللَّهِ"),
    H("food-after", "food", 1, T("بعد الطعام", "After eating", "Après avoir mangé"), "tirmidhi", "الحمد لله الذي أطعمني هذا ورزقنيه من غير حول مني ولا قوة", "الحمد لله الذي أطعمني", "ولا قوة"),
    H("toilet-enter", "purity", 1, T("دخول الخلاء", "Entering the toilet", "Entrer aux toilettes"), "bukhari", "اللهم إني أعوذ بك من الخبث والخبائث", "اللهم إني أعوذ بك", "الخبائث"),
    H("wudu-after", "purity", 1, T("بعد الوضوء", "After wudu", "Après les ablutions"), "muslim", "أشهد أن لا إله إلا الله وحده لا شريك له وأشهد أن محمدا عبده ورسوله", "أشهد أن لا إله إلا الله", "ورسوله"),
    H("travel", "travel", 1, T("دعاء السفر", "Dua of travel", "Invocation du voyage"), "muslim", "سبحان الذي سخر لنا هذا", "سبحان الذي سخر لنا هذا", "لمنقلبون"),
    H("distress", "distress", 1, T("دعاء الكرب", "Dua in distress", "Invocation dans la détresse"), "bukhari", "يدعو عند الكرب يقول لا إله إلا الله العظيم الحليم", "لا إله إلا الله العظيم الحليم", "ورب العرش العظيم"),
    Q("dua-hasana", "quran-duas", 1, T("ربنا آتنا في الدنيا حسنة", "Our Lord, give us good in this world", "Seigneur, accorde-nous une belle part ici-bas"), 2, 201),
    Q("dua-tuakhidhna", "quran-duas", 1, T("ربنا لا تؤاخذنا", "Our Lord, do not hold us to account", "Seigneur, ne nous châtie pas"), 2, 286),
    Q("dua-zalamna", "quran-duas", 1, T("ربنا ظلمنا أنفسنا", "Our Lord, we have wronged ourselves", "Seigneur, nous nous sommes fait du tort"), 7, 23),
    Q("dua-sharh", "quran-duas", 1, T("رب اشرح لي صدري", "My Lord, expand my chest", "Seigneur, ouvre-moi la poitrine"), 20, 25, 28),
    Q("dua-ilm", "quran-duas", 1, T("رب زدني علما", "My Lord, increase me in knowledge", "Seigneur, augmente ma science"), 20, 114),
    Q("dua-yunus", "quran-duas", 1, T("لا إله إلا أنت سبحانك", "There is no god but You, glory be to You", "Pas de dieu que Toi, gloire à Toi"), 21, 87),
    Q("dua-qurrata", "quran-duas", 1, T("ربنا هب لنا من أزواجنا", "Our Lord, grant us comfort in our spouses and offspring", "Seigneur, fais de nos épouses et descendants la joie de nos yeux"), 25, 74),
]

def main():
    out_items, bad = [], 0
    for order, it in enumerate(ITEMS, 1):
        row = dict(id=it["id"], section=it["section"], order=order, count=it["count"], title=it["title"])
        if "quran" in it:
            row["quran"] = it["quran"]
        else:
            hit = find(it["hadith"], it["find"], it["nth"])
            if not hit:
                print(f"NOT FOUND  {it['id']}: {it['find']!r} in {it['hadith']}"); bad += 1; continue
            number, text = hit
            sliced = it["literal"] or cut(text, it["start"], it["end"], it["find"])
            if sliced is None:
                print(f"NO CUT     {it['id']}: {it['start']!r}..{it['end']!r} in {it['hadith']} {number}"); bad += 1; continue
            row["text"] = sliced
            if it["note"]: row["note"] = it["note"]
            if it["literal"]: row["literal"] = True
            row["source"] = dict(pack=COLLECTIONS[it["hadith"]][1], number=number)
        out_items.append(row)
        print(f"ok  {it['id']:22} {row.get('source',{}).get('pack','quran')}:{row.get('source',{}).get('number','')}  {row.get('text','')[:90]}")
    doc = dict(version="2026.12.0", sections=[dict(id=i, title=t) for i, t in SECTIONS], items=out_items)
    if bad:
        sys.exit(f"{bad} item(s) failed")
    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(out_items)} items")

if __name__ == "__main__":
    main()
