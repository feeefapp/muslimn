#!/usr/bin/env python3
"""Builds the static site into site/public from the strings below and the store images.

Run: python3 site/build.py   (needs Pillow; reads docs/store, docs/screenshots, design/fonts/dist)
"""
import html
import shutil
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PUB = HERE / "public"
DOMAIN = "https://muslimn.apps.feeef.dev"
REPO = "https://github.com/feeefapp/muslimn"
import re
VERSION = re.search(r"(?m)^version:\s*([0-9.]+)", (ROOT / "app/pubspec.yaml").read_text()).group(1)
REL = f"{REPO}/releases/download/v{VERSION}"
PLAY = "https://play.google.com/store/apps/details?id=org.feeef.muslimn"
# What can be downloaded today. Flip a flag to "ready" and rebuild when a store listing or installer goes live
# (add the file to the GitHub release first). A "soon" platform shows a disabled button, never a dead link.
STATUS = {"macos": "ready", "windows": "soon", "play": "soon", "apk": "ready", "ios": "soon"}
TESTFLIGHT = None  # set to the public TestFlight or App Store URL, then flip STATUS["ios"]

UPDATED = {"en": "3 December 2026", "ar": "٣ ديسمبر ٢٠٢٦", "fr": "3 décembre 2026"}

L = {
    "en": dict(
        dir="ltr", name="Muslimn", title="Muslimn — Quran, prayer times and qibla, offline",
        desc="An open-source, offline-first Quran, prayer times and qibla app in Arabic, French and English. Free, no account, no tracking.",
        tag="The Quran, prayer times and qibla. Offline.", lead="Open source, no account, no tracking. Everything but recitation audio works with no network at all.",
        mac="Download for Mac", mac_note="macOS 12 or later · Apple silicon and Intel · signed and notarized",
        mob="Also for Windows, Android and iOS.", view="View on GitHub",
        feats_h="What it does", feats=[
            ("Prayer times", "12 calculation methods including the Algerian Ministry of Religious Affairs, Standard or Hanafi asr, the Hijri date, and reminders that fire on the minute, even when the app is closed."),
            ("The Quran", "114 surahs and 6,236 ayat in the Uthmani script, verbatim, with juz, hizb, page and sajdah data. Read by page or by surah, bookmark, change the text size."),
            ("Search", "Arabic full-text search that finds results in well under 50 ms, with the matches highlighted."),
            ("Qibla", "A live compass using the magnetic declination from WMM2025, with the distance to the Kaaba."),
            ("A look of its own", "A photograph that follows the prayer phase, thin type, light and dark, in Arabic, French and English."),
            ("On the Mac", "The next prayer and the time left sit in the menu bar; a click opens the day's times. It can open at login."),
        ],
        mac_h="In your menu bar", mac_p="The next prayer and the time left sit beside the icon. A click opens the day, drawn by the same code as the app.",
        pr_h="Principles", prs=[
            ("Offline first", "Reading, translations, tafsir, search, prayer times, qibla and reminders run from files on your device. Recitation streams only when you press play, or plays offline once you download a surah."),
            ("Content you can trust", "The text is shipped verbatim from sources whose license allows it, pinned by hash and signed with a release key the app checks."),
            ("Private by design", "No analytics, no ads, no account needed. Your place never leaves your device."),
            ("Honest about uncertainty", "Where a calculation or a source is unverified we say so. Nothing here is a fatwa."),
        ],
        dev_h="Open source, and an MCP server", dev_p="The code is MIT or Apache-2.0. The same Rust core powers the app and a local MCP server, so an assistant such as Claude can look up verses, prayer times and the qibla from the signed pack, with citations.",
        dev_links=[("Source", REPO), ("MCP server", REPO + "/blob/main/docs/mcp.md"), ("Releases", REPO + "/releases")],
        foot_priv="Privacy policy", foot_src="Source", foot_note="Nothing here is a fatwa. The Quran text is distributed verbatim under the Tanzil terms.",
        shots_alt="Screenshot",
    ),
    "ar": dict(
        dir="rtl", name="مسلمٌ", title="مسلمٌ — القرآن ومواقيت الصلاة والقبلة بلا إنترنت",
        desc="تطبيق مفتوح المصدر للقرآن ومواقيت الصلاة والقبلة يعمل دون إنترنت، بالعربية والفرنسية والإنجليزية. مجاني، بلا حساب وبلا تتبّع.",
        tag="القرآن ومواقيت الصلاة والقبلة. بلا إنترنت.", lead="مفتوح المصدر، بلا حساب وبلا تتبّع. متى صار على جهازك لم يحتج إلى شبكة أبدًا.",
        mac="تنزيل لنظام ماك", mac_note="macOS 12 أو أحدث · أبل سيليكون وإنتل · موقَّع وموثَّق من أبل",
        mob="ويتوفر أيضًا لويندوز وأندرويد وiOS.", view="عرض على GitHub",
        feats_h="ماذا يقدّم", feats=[
            ("مواقيت الصلاة", "١٢ طريقة حساب منها طريقة وزارة الشؤون الدينية الجزائرية، وعصر شافعي أو حنفي، والتاريخ الهجري، وتنبيهات تعمل في الدقيقة حتى والتطبيق مغلق."),
            ("القرآن الكريم", "١١٤ سورة و٦٬٢٣٦ آية بالرسم العثماني كما هي، مع الجزء والحزب والصفحة وسجدات التلاوة. اقرأ بالصفحة أو بالسورة، وضع علامة، وغيّر حجم الخط."),
            ("البحث", "بحث نصي كامل بالعربية يجيب في أقل بكثير من ٥٠ ملّي ثانية مع إبراز الكلمات المطابقة."),
            ("القبلة", "بوصلة حيّة تستعمل الانحراف المغناطيسي من نموذج WMM2025 مع المسافة إلى الكعبة."),
            ("هوية خاصة", "صورة تتبع وقت الصلاة، وخط رفيع، ووضعان فاتح وداكن، بالعربية والفرنسية والإنجليزية."),
            ("على الماك", "الصلاة القادمة والوقت المتبقي في شريط القوائم، ونقرة تفتح مواقيت اليوم. ويمكن أن يفتح عند الدخول."),
        ],
        mac_h="في شريط القوائم", mac_p="الصلاة القادمة والوقت المتبقي بجانب الأيقونة. ونقرة تفتح اليوم، بالشيفرة نفسها التي يعمل بها التطبيق.",
        pr_h="مبادئنا", prs=[
            ("يعمل دون إنترنت", "القراءة والبحث والمواقيت والقبلة والتنبيهات تعمل من ملفات على جهازك."),
            ("محتوى موثوق", "النص كما هو من مصادر ترخيصها يسمح بذلك، مثبّت بالبصمة وموقَّع بمفتاح إصدار يتحقق منه التطبيق."),
            ("خصوصية بالتصميم", "لا تحليلات ولا إعلانات ولا حاجة إلى حساب. موقعك لا يغادر جهازك."),
            ("صدق في ما لا نتيقنه", "حيث لا يُتحقَّق من حساب أو مصدر نقول ذلك. ليس في هذا التطبيق فتوى."),
        ],
        dev_h="مفتوح المصدر، وخادم MCP", dev_p="الشيفرة بترخيص MIT أو Apache-2.0. النواة نفسها بلغة Rust تشغّل التطبيق وخادم MCP محليًا، فيستطيع مساعد مثل Claude أن يبحث عن الآيات والمواقيت والقبلة من الحزمة الموقَّعة مع ذكر المصدر.",
        dev_links=[("المصدر", REPO), ("خادم MCP", REPO + "/blob/main/docs/mcp.md"), ("الإصدارات", REPO + "/releases")],
        foot_priv="سياسة الخصوصية", foot_src="المصدر", foot_note="ليس في هذا التطبيق فتوى. نص القرآن موزَّع كما هو وفق شروط تنزيل.",
        shots_alt="لقطة شاشة",
    ),
    "fr": dict(
        dir="ltr", name="Muslimn", title="Muslimn — Coran, horaires de prière et qibla, hors ligne",
        desc="Une application libre pour le Coran, les horaires de prière et la qibla, hors ligne, en arabe, français et anglais. Gratuite, sans compte, sans pistage.",
        tag="Le Coran, les horaires de prière et la qibla. Hors ligne.", lead="Libre, sans compte, sans pistage. Tout, sauf l'audio des récitations, fonctionne sans réseau.",
        mac="Télécharger pour Mac", mac_note="macOS 12 ou plus · Apple silicon et Intel · signée et notariée",
        mob="Aussi pour Windows, Android et iOS.", view="Voir sur GitHub",
        feats_h="Ce qu'elle fait", feats=[
            ("Horaires de prière", "12 méthodes de calcul dont celle du ministère algérien des Affaires religieuses, asr standard ou hanafite, date hégirienne, et rappels à la minute, même application fermée."),
            ("Le Coran", "114 sourates et 6 236 versets en écriture ottomane, tels quels, avec juz, hizb, page et sajda. Lecture par page ou par sourate, marque-pages, taille du texte."),
            ("Recherche", "Recherche plein texte en arabe, bien en dessous de 50 ms, avec les occurrences surlignées."),
            ("Qibla", "Une boussole en direct avec la déclinaison magnétique du WMM2025 et la distance jusqu'à la Kaaba."),
            ("Un style propre", "Une photo qui suit le moment de la prière, une typographie fine, clair et sombre, en arabe, français et anglais."),
            ("Sur Mac", "La prochaine prière et le temps restant dans la barre des menus ; un clic ouvre la journée. Elle peut s'ouvrir à la connexion."),
        ],
        mac_h="Dans votre barre des menus", mac_p="La prochaine prière et le temps restant à côté de l'icône. Un clic ouvre la journée, dessinée par le même code que l'application.",
        pr_h="Principes", prs=[
            ("Hors ligne d'abord", "Lecture, traductions, tafsir, recherche, horaires, qibla et rappels fonctionnent depuis des fichiers sur votre appareil. La récitation est diffusée seulement quand vous appuyez sur lecture, ou jouée hors ligne une fois la sourate téléchargée."),
            ("Un contenu fiable", "Le texte est livré tel quel, de sources dont la licence le permet, épinglé par empreinte et signé d'une clé de publication que l'application vérifie."),
            ("Privé par conception", "Aucune analyse, aucune publicité, aucun compte requis. Votre lieu ne quitte pas votre appareil."),
            ("Honnête sur l'incertain", "Quand un calcul ou une source n'est pas vérifié, nous le disons. Rien ici n'est une fatwa."),
        ],
        dev_h="Libre, et un serveur MCP", dev_p="Le code est sous MIT ou Apache-2.0. Le même cœur Rust fait tourner l'application et un serveur MCP local : un assistant comme Claude peut chercher versets, horaires et qibla dans le pack signé, avec citations.",
        dev_links=[("Source", REPO), ("Serveur MCP", REPO + "/blob/main/docs/mcp.md"), ("Versions", REPO + "/releases")],
        foot_priv="Politique de confidentialité", foot_src="Source", foot_note="Rien ici n'est une fatwa. Le texte du Coran est distribué tel quel selon les conditions de Tanzil.",
        shots_alt="Capture d'écran",
    ),
}

PRIV = {
    "en": dict(title="Privacy policy — Muslimn", h="Privacy policy", updated="Last updated", intro="Muslimn is built to work without collecting anything about you. This page says exactly what the app and this website do with data.",
        secs=[
            ("The short version", ["We do not collect, sell or share personal data. The app has no analytics, no advertising, no crash reporting and no tracking of any kind. It works with no account. Reading, prayer times and qibla need no network. Recitation audio is the one exception: when you press play or download, the app fetches the audio from EveryAyah.com, which sees your IP address like any website you visit; Muslimn sends it nothing else."]),
            ("The app", [
                "<b>Your place.</b> You choose your city from a list bundled with the app. It is stored only on your device and is used to compute prayer times and the qibla on your device. The app does not read your GPS location and never sends your place anywhere.",
                "<b>Settings, bookmarks and reading position</b> are stored on your device only.",
                "<b>Notifications.</b> Prayer reminders are scheduled locally on your device. If you allow them, the app asks the system for notification and, on Android, exact-alarm permission. Nothing is sent to a server.",
                "<b>Motion sensors.</b> The qibla compass reads the compass and motion sensors on your device, only while that screen is open. Readings are not stored or sent.",
                "<b>Content.</b> The Quran text is bundled in the app and verified against a signed manifest. The app does not download anything in normal use.",
                "<b>Optional Feeef account.</b> You can sign in with a Feeef account; it is never required and gates no feature. Sign-in opens your system browser at Feeef's own page, so the app never sees your password. The app keeps a sign-in token in the system's secure storage (Keychain or Keystore) and a local copy of your display name and picture. Signing out deletes both. Feeef's own privacy terms apply to your account on feeef.org.",
            ]),
            ("This website", ["The website is static. It sets no cookies, runs no analytics and loads no third-party scripts, fonts or trackers. Like any web server, ours may keep ordinary access logs (IP address, time, page) for a short period for security and reliability; we do not use them to profile anyone."]),
            ("Downloads from GitHub", ["The app's installers are hosted on GitHub Releases. When you download from there, GitHub receives your request under its own privacy statement."]),
            ("Children", ["The app collects no personal data from anyone, including children."]),
            ("Your rights", ["Because we hold no personal data about you, there is nothing to access, correct or delete. If you signed in with Feeef, you can manage that account from Feeef."]),
            ("Changes", ["If this ever changes, the date above changes and the app's release notes say so first. The history is public in the repository."]),
            ("Contact", [f'Questions or requests: open an issue at <a href="{REPO}/issues">github.com/feeefapp/muslimn/issues</a>. For security problems use the private reporting described in <a href="{REPO}/security">SECURITY.md</a>. The app is published by feeefapp.']),
        ]),
    "ar": dict(title="سياسة الخصوصية — مسلمٌ", h="سياسة الخصوصية", updated="آخر تحديث", intro="صُمّم «مسلمٌ» ليعمل دون جمع أي شيء عنك. تبيّن هذه الصفحة بدقة ما يفعله التطبيق وهذا الموقع بالبيانات.",
        secs=[
            ("باختصار", ["لا نجمع بيانات شخصية ولا نبيعها ولا نشاركها. لا يحتوي التطبيق على تحليلات ولا إعلانات ولا تقارير أعطال ولا أي نوع من التتبّع. ويعمل كاملًا دون حساب ودون شبكة."]),
            ("التطبيق", [
                "<b>مكانك.</b> تختار مدينتك من قائمة مضمّنة في التطبيق. تُحفظ على جهازك فقط وتُستعمل لحساب المواقيت والقبلة على جهازك. لا يقرأ التطبيق موقع GPS ولا يرسل مكانك إلى أي جهة.",
                "<b>الإعدادات والعلامات وموضع القراءة</b> تُحفظ على جهازك فقط.",
                "<b>التنبيهات.</b> تُجدوَل تنبيهات الصلاة محليًا على جهازك. إذا سمحت بها يطلب التطبيق من النظام إذن الإشعارات، وفي أندرويد إذن المنبّهات الدقيقة. لا يُرسل شيء إلى خادم.",
                "<b>مستشعرات الحركة.</b> تقرأ بوصلة القبلة مستشعرات البوصلة والحركة في جهازك أثناء فتح تلك الشاشة فقط. لا تُحفظ القراءات ولا تُرسل.",
                "<b>المحتوى.</b> نص القرآن مضمّن في التطبيق ويُتحقَّق منه بملف موقَّع. لا ينزّل التطبيق شيئًا في الاستعمال العادي.",
                "<b>حساب فيف الاختياري.</b> يمكنك الدخول بحساب فيف (Feeef)؛ وهو غير مطلوب ولا يحجب أي ميزة. يفتح الدخول متصفح النظام على صفحة فيف نفسها فلا يرى التطبيق كلمة مرورك. يحتفظ التطبيق برمز الدخول في التخزين الآمن للنظام (Keychain أو Keystore) وبنسخة محلية من اسمك وصورتك، ويحذفهما الخروج. وتسري شروط خصوصية فيف على حسابك في feeef.org.",
            ]),
            ("هذا الموقع", ["الموقع ثابت. لا يضع ملفات تعريف ارتباط ولا يشغّل تحليلات ولا يحمّل نصوصًا أو خطوطًا أو متتبّعات من أطراف ثالثة. وككل خادم ويب قد نحتفظ بسجلات وصول عادية (عنوان IP والوقت والصفحة) مدة قصيرة لأغراض الأمان والاستقرار، ولا نستعملها لبناء ملفات عن أحد."]),
            ("التنزيل من GitHub", ["مثبّتات التطبيق مستضافة على GitHub Releases. عند التنزيل منها يتلقى GitHub طلبك وفق بيان الخصوصية الخاص به."]),
            ("الأطفال", ["لا يجمع التطبيق بيانات شخصية من أحد، ومنهم الأطفال."]),
            ("حقوقك", ["لأننا لا نحتفظ بأي بيانات شخصية عنك فليس هناك ما يُطلَع عليه أو يُصحَّح أو يُحذف. وإن دخلت بحساب فيف فيمكنك إدارته من فيف."]),
            ("التغييرات", ["إن تغيّر هذا يومًا تغيّر التاريخ أعلاه وذكرت ملاحظات الإصدار ذلك أولًا. والسجل علني في المستودع."]),
            ("التواصل", [f'للأسئلة والطلبات افتح بلاغًا في <a href="{REPO}/issues">github.com/feeefapp/muslimn/issues</a>. وللمشكلات الأمنية استعمل الإبلاغ الخاص المبيّن في <a href="{REPO}/security">SECURITY.md</a>. ينشر التطبيق feeefapp.']),
        ]),
    "fr": dict(title="Politique de confidentialité — Muslimn", h="Politique de confidentialité", updated="Dernière mise à jour", intro="Muslimn est conçue pour fonctionner sans rien collecter sur vous. Cette page dit exactement ce que l'application et ce site font des données.",
        secs=[
            ("En bref", ["Nous ne collectons, ne vendons ni ne partageons aucune donnée personnelle. L'application n'a ni analyse, ni publicité, ni rapport de plantage, ni pistage d'aucune sorte. Elle fonctionne sans compte. Lecture, horaires et qibla n'ont pas besoin de réseau. L'audio des récitations est la seule exception : quand vous lancez la lecture ou un téléchargement, l'application récupère l'audio sur EveryAyah.com, qui voit votre adresse IP comme tout site visité ; Muslimn ne lui envoie rien d'autre."]),
            ("L'application", [
                "<b>Votre lieu.</b> Vous choisissez votre ville dans une liste fournie avec l'application. Elle reste sur votre appareil et sert à calculer les horaires et la qibla sur votre appareil. L'application ne lit pas votre position GPS et n'envoie jamais votre lieu nulle part.",
                "<b>Réglages, marque-pages et position de lecture</b> restent sur votre appareil.",
                "<b>Notifications.</b> Les rappels de prière sont programmés localement. Si vous les autorisez, l'application demande au système la permission de notifier et, sous Android, celle des alarmes exactes. Rien n'est envoyé à un serveur.",
                "<b>Capteurs de mouvement.</b> La boussole de la qibla lit les capteurs de l'appareil seulement quand cet écran est ouvert. Les mesures ne sont ni conservées ni envoyées.",
                "<b>Contenu.</b> Le texte du Coran est inclus dans l'application et vérifié par un manifeste signé. L'application ne télécharge rien en usage normal.",
                "<b>Compte Feeef facultatif.</b> Vous pouvez vous connecter avec un compte Feeef ; ce n'est jamais obligatoire et aucune fonction n'en dépend. La connexion ouvre votre navigateur sur la page de Feeef : l'application ne voit jamais votre mot de passe. Elle garde un jeton dans le stockage sécurisé du système (Keychain ou Keystore) et une copie locale de votre nom et de votre photo ; se déconnecter supprime les deux. Les règles de confidentialité de Feeef s'appliquent à votre compte sur feeef.org.",
            ]),
            ("Ce site", ["Le site est statique. Il ne dépose aucun cookie, n'exécute aucune analyse et ne charge ni script, ni police, ni traceur tiers. Comme tout serveur web, le nôtre peut conserver brièvement des journaux d'accès ordinaires (adresse IP, heure, page) pour la sécurité et la fiabilité ; nous ne les utilisons pour profiler personne."]),
            ("Téléchargements depuis GitHub", ["Les installateurs sont hébergés sur GitHub Releases. En les téléchargeant, GitHub reçoit votre requête selon sa propre politique de confidentialité."]),
            ("Enfants", ["L'application ne collecte de donnée personnelle de personne, enfants compris."]),
            ("Vos droits", ["Nous ne détenons aucune donnée personnelle vous concernant : il n'y a rien à consulter, corriger ou supprimer. Si vous vous êtes connecté avec Feeef, vous gérez ce compte depuis Feeef."]),
            ("Modifications", ["Si cela change, la date ci-dessus change et les notes de version l'annoncent d'abord. L'historique est public dans le dépôt."]),
            ("Contact", [f'Questions ou demandes : ouvrez un ticket sur <a href="{REPO}/issues">github.com/feeefapp/muslimn/issues</a>. Pour la sécurité, utilisez le signalement privé décrit dans <a href="{REPO}/security">SECURITY.md</a>. L\'application est publiée par feeefapp.']),
        ]),
}

SHOTS = {"en": ["09-today-en-light", "06-reader-verses-en-light", "10-qibla-turning-en-dark", "17-reminders-on-en-dark", "12-settings-en-dark"],
         "ar": ["09-today-ar-light", "06-reader-flow-ar-light", "08-search-results-ar-light", "10-qibla-aligned-ar-light", "17-reminders-lead-ar-light"],
         "fr": ["09-today-fr-dark", "06-reader-flow-fatiha-fr-dark", "08-search-results-fr-dark", "11-prayer-settings-fr-dark"]}

DL = {
    "en": dict(title="Download Muslimn — Mac, Windows, Android, iOS", h="Download Muslimn", lead="Free, open source, no account. Pick your device.",
        nav="Download", soon="Coming soon", ready="Download", ver="Version", sums="Every file's SHA-256 is in SHA256SUMS.txt on the release page.",
        mac=("macOS", "macOS 12 or later · Apple silicon and Intel · signed and notarized", "Download the DMG", "Open the DMG and drag Muslimn to Applications."),
        win=("Windows", "Windows 10 or later · 64-bit", "Download the installer", "Run the installer; it installs for your user and needs no administrator rights. Windows may show a SmartScreen notice until the app builds reputation: choose More info, then Run anyway."),
        play=("Google Play", "Android 7 or later", "Get it on Google Play", "In review at Google; this button turns on when it is published."),
        apk=("Android APK", "Android 7 or later · direct install", "Download the APK", "Allow installing from this source when Android asks. Updates are manual."),
        ios=("iPhone and iPad", "iOS 15 or later", "Join the TestFlight beta", "On TestFlight now; the App Store listing follows. Write to us for an invitation."),
        other="Other downloads", all="All releases and source"),
    "ar": dict(title="تنزيل مسلمٌ — ماك وويندوز وأندرويد وiOS", h="تنزيل مسلمٌ", lead="مجاني، مفتوح المصدر، بلا حساب. اختر جهازك.",
        nav="تنزيل", soon="قريبًا", ready="تنزيل", ver="الإصدار", sums="بصمة SHA-256 لكل ملف في SHA256SUMS.txt بصفحة الإصدار.",
        mac=("macOS", "macOS 12 أو أحدث · أبل سيليكون وإنتل · موقَّع وموثَّق", "تنزيل ملف DMG", "افتح الملف واسحب مسلمٌ إلى مجلد التطبيقات."),
        win=("ويندوز", "ويندوز 10 أو أحدث · 64 بت", "تنزيل المثبّت", "شغّل المثبّت؛ يُثبَّت للمستخدم الحالي دون صلاحيات المدير. قد يعرض ويندوز تنبيه SmartScreen: اختر «مزيد من المعلومات» ثم «تشغيل على أي حال»."),
        play=("متجر Google Play", "أندرويد 7 أو أحدث", "احصل عليه من Google Play", "قيد المراجعة لدى Google؛ يعمل الزر حين يُنشر."),
        apk=("ملف APK لأندرويد", "أندرويد 7 أو أحدث · تثبيت مباشر", "تنزيل ملف APK", "اسمح بالتثبيت من هذا المصدر حين يطلب أندرويد. التحديثات يدوية."),
        ios=("آيفون وآيباد", "iOS 15 أو أحدث", "انضم إلى تجربة TestFlight", "على TestFlight الآن ثم يتبعه متجر التطبيقات. راسلنا لدعوتك."),
        other="تنزيلات أخرى", all="كل الإصدارات والمصدر"),
    "fr": dict(title="Télécharger Muslimn — Mac, Windows, Android, iOS", h="Télécharger Muslimn", lead="Gratuit, open source, sans compte. Choisissez votre appareil.",
        nav="Télécharger", soon="Bientôt", ready="Télécharger", ver="Version", sums="Le SHA-256 de chaque fichier est dans SHA256SUMS.txt sur la page de la version.",
        mac=("macOS", "macOS 12 ou plus · Apple silicon et Intel · signé et notarié", "Télécharger le DMG", "Ouvrez le DMG et glissez Muslimn dans Applications."),
        win=("Windows", "Windows 10 ou plus · 64 bits", "Télécharger l'installateur", "Lancez l'installateur : il s'installe pour votre utilisateur, sans droits administrateur. Windows peut afficher un avis SmartScreen : choisissez Informations complémentaires, puis Exécuter quand même."),
        play=("Google Play", "Android 7 ou plus", "Disponible sur Google Play", "En cours d'examen chez Google ; ce bouton s'active à la publication."),
        apk=("APK Android", "Android 7 ou plus · installation directe", "Télécharger l'APK", "Autorisez l'installation depuis cette source quand Android le demande. Mises à jour manuelles."),
        ios=("iPhone et iPad", "iOS 15 ou plus", "Rejoindre la bêta TestFlight", "Sur TestFlight pour l'instant, l'App Store suivra. Écrivez-nous pour une invitation."),
        other="Autres téléchargements", all="Toutes les versions et le code"),
}
PATH = {"en": "/", "ar": "/ar/", "fr": "/fr/"}
NAMES = {"en": "English", "ar": "العربية", "fr": "Français"}

CSS = """
@font-face{font-family:'Deen Sans';font-weight:200;src:url(/assets/DeenSans-ExtraLight.woff2) format('woff2');font-display:swap}
@font-face{font-family:'Deen Sans';font-weight:300;src:url(/assets/DeenSans-Light.woff2) format('woff2');font-display:swap}
@font-face{font-family:'Deen Sans';font-weight:500;src:url(/assets/DeenSans-Medium.woff2) format('woff2');font-display:swap}
:root{--blue:#2255d3;--deep:#0a2470;--sky:#609bfe;--ink:#0d1b3d;--muted:#52607f;--bg:#fff;--soft:#f3f6fd;--line:#dbe3f5;--card:#fff}
@media (prefers-color-scheme:dark){:root{--ink:#e8eefc;--muted:#9fb0d6;--bg:#0b1226;--soft:#111a36;--line:#1e2b52;--card:#121c3a}}
*{box-sizing:border-box}html{scroll-behavior:smooth}
body{margin:0;font:300 17px/1.65 'Deen Sans',system-ui,'Segoe UI',Roboto,'Noto Sans Arabic',sans-serif;color:var(--ink);background:var(--bg)}
[dir=rtl] body{line-height:1.9}
a{color:var(--blue)}@media (prefers-color-scheme:dark){a{color:var(--sky)}}
.wrap{max-width:1080px;margin:0 auto;padding:0 20px}
header.top{display:flex;justify-content:space-between;align-items:center;padding:18px 0}
header.top a.brand{color:inherit;text-decoration:none;font-weight:500;font-size:20px;display:flex;align-items:center;gap:10px}
header.top img{width:34px;height:34px;border-radius:9px}
nav.lang a{margin-inline-start:14px;text-decoration:none;color:var(--muted);font-size:15px}nav.lang a[aria-current]{color:var(--ink);font-weight:500}
.hero{background:linear-gradient(180deg,var(--blue),var(--deep));color:#fff;text-align:center;padding:0 0 0}
.hero header.top a.brand,.hero nav.lang a[aria-current]{color:#fff}.hero nav.lang a{color:#cfe0ff}
.hero h1{font-weight:200;font-size:clamp(40px,7vw,72px);line-height:1.15;margin:40px 0 12px}
.hero p.lead{max-width:640px;margin:0 auto 28px;color:#dbe7ff;font-size:19px}
.btns{display:flex;gap:12px;justify-content:center;flex-wrap:wrap}
.btn{display:inline-block;padding:13px 26px;border-radius:999px;background:#fff;color:var(--deep);text-decoration:none;font-weight:500}
.btn.ghost{background:transparent;color:#fff;border:1px solid #ffffff80}
.note{font-size:14px;color:#bcd0f7;margin:14px 0 0}
.strip{display:flex;gap:18px;overflow-x:auto;padding:46px 20px 0;scroll-snap-type:x mandatory;justify-content:safe center}
.strip img{height:520px;width:auto;border-radius:34px;scroll-snap-align:center;box-shadow:0 20px 50px #0006;flex:none;background:#0004}
.hero .strip{margin-bottom:-1px}
section{padding:64px 0}
section h2{font-weight:200;font-size:clamp(28px,4vw,40px);margin:0 0 28px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:18px}
.card{background:var(--soft);border:1px solid var(--line);border-radius:22px;padding:22px 24px}
.card h3{margin:0 0 6px;font-weight:500;font-size:19px}.card p{margin:0;color:var(--muted)}
.mac{display:grid;grid-template-columns:1fr 1fr;gap:36px;align-items:center}
.mac img{width:100%;height:auto;border-radius:20px;box-shadow:0 18px 44px #0003}
@media(max-width:760px){.mac{grid-template-columns:1fr}.strip img{height:420px}}
.links{display:flex;gap:14px;flex-wrap:wrap;margin-top:18px}
footer{border-top:1px solid var(--line);padding:30px 0 50px;color:var(--muted);font-size:15px}
footer a{margin-inline-end:18px}
article.doc{max-width:760px;margin:0 auto;padding:30px 20px 70px}
article.doc h1{font-weight:200;font-size:44px;margin:10px 0 6px}article.doc h2{font-size:22px;font-weight:500;margin:34px 0 8px}
article.doc .meta{color:var(--muted)}article.doc p{margin:0 0 12px}
header.plain{border-bottom:1px solid var(--line)}
.dl{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:18px}
.dl .card{display:flex;flex-direction:column;gap:6px}.dl .card .req{font-size:14px;color:var(--muted)}
.dl .card p.how{margin:6px 0 14px;flex:1}
.btn.solid{background:var(--blue);color:#fff;text-align:center}.btn.off{background:var(--line);color:var(--muted);text-align:center;cursor:not-allowed}
.dl .sub{color:var(--muted);margin:-14px 0 28px}
nav.lang a.dlnav{font-weight:500;color:var(--ink);margin-inline-end:10px}.hero nav.lang a.dlnav{color:#fff}
"""


def head(lang, title, desc, path, extra=""):
    alts = "".join(f'<link rel="alternate" hreflang="{k}" href="{DOMAIN}{PATH[k]}{path}">' for k in L)
    return (f'<!doctype html><html lang="{lang}" dir="{L[lang]["dir"]}"><head><meta charset="utf-8">'
            f'<meta name="viewport" content="width=device-width,initial-scale=1"><title>{html.escape(title)}</title>'
            f'<meta name="description" content="{html.escape(desc)}"><link rel="canonical" href="{DOMAIN}{PATH[lang]}{path}">{alts}'
            f'<meta name="theme-color" content="#2255d3"><link rel="icon" href="/assets/icon-64.png">'
            f'<meta property="og:title" content="{html.escape(title)}"><meta property="og:description" content="{html.escape(desc)}">'
            f'<meta property="og:image" content="{DOMAIN}/assets/og.png"><meta property="og:type" content="website">'
            f'<meta name="twitter:card" content="summary_large_image"><link rel="stylesheet" href="/assets/site.css">{extra}</head><body>')


def top(lang, path):
    langs = "".join(f'<a href="{PATH[k]}{path}" hreflang="{k}"{" aria-current=page" if k == lang else ""}>{NAMES[k]}</a>' for k in L)
    return (f'<header class="top wrap"><a class="brand" href="{PATH[lang]}"><img src="/assets/icon-64.png" alt="" width="34" height="34">{L[lang]["name"]}</a>'
            f'<nav class="lang" aria-label="Language"><a class="dlnav" href="{PATH[lang]}download/">{DL[lang]["nav"]}</a>{langs}</nav></header>')


def footer(lang):
    t = L[lang]
    return (f'<footer><div class="wrap"><a href="{PATH[lang]}privacy/">{t["foot_priv"]}</a><a href="{REPO}">{t["foot_src"]}</a>'
            f'<p>{t["foot_note"]}</p></div></footer></body></html>')


def home(lang):
    t = L[lang]
    shots = "".join(f'<img src="/assets/shots/{lang}/{s}.webp" alt="{t["shots_alt"]} {i}" width="240" height="520" loading="{"eager" if i < 2 else "lazy"}">'
                    for i, s in enumerate(SHOTS_OUT[lang], 1))
    feats = "".join(f'<div class="card"><h3>{html.escape(a)}</h3><p>{html.escape(b)}</p></div>' for a, b in t["feats"])
    prs = "".join(f'<div class="card"><h3>{html.escape(a)}</h3><p>{html.escape(b)}</p></div>' for a, b in t["prs"])
    links = "".join(f'<a class="btn" style="background:var(--soft);color:var(--ink);border:1px solid var(--line)" href="{u}">{html.escape(n)}</a>' for n, u in t["dev_links"])
    macimg = "macos-menubar-ar.webp" if lang == "ar" else "macos-menubar-en.webp"
    return (head(lang, t["title"], t["desc"], "") + '<div class="hero">' + top(lang, "") + '<div class="wrap">'
            f'<h1>{html.escape(t["tag"])}</h1><p class="lead">{html.escape(t["lead"])}</p>'
            f'<div class="btns"><a class="btn" href="{PATH[lang]}download/">{html.escape(DL[lang]["nav"])}</a><a class="btn ghost" href="{REPO}">{html.escape(t["view"])}</a></div>'
            f'<p class="note">{html.escape(t["mac_note"])}<br>{html.escape(t["mob"])}</p></div><div class="strip">{shots}</div></div>'
            f'<main><section><div class="wrap"><h2>{html.escape(t["feats_h"])}</h2><div class="grid">{feats}</div></div></section>'
            f'<section style="background:var(--soft)"><div class="wrap mac"><div><h2>{html.escape(t["mac_h"])}</h2><p>{html.escape(t["mac_p"])}</p></div>'
            f'<img src="/assets/{macimg}" alt="{html.escape(t["mac_h"])}" width="1280" height="800" loading="lazy"></div></section>'
            f'<section><div class="wrap"><h2>{html.escape(t["pr_h"])}</h2><div class="grid">{prs}</div></div></section>'
            f'<section style="background:var(--soft)"><div class="wrap"><h2>{html.escape(t["dev_h"])}</h2><p style="max-width:720px">{html.escape(t["dev_p"])}</p><div class="links">{links}</div></div></section></main>'
            + footer(lang))



def download(lang):
    d = DL[lang]
    def button(key, label, href):
        if STATUS[key] == "ready" and href:
            return f'<a class="btn solid" href="{href}">{html.escape(label)}</a>'
        return f'<span class="btn off" aria-disabled="true">{html.escape(d["soon"])}</span>'
    cards = [
        ("macos", d["mac"], f"{REL}/Muslimn-{VERSION}-macos.dmg"),
        ("windows", d["win"], f"{REL}/Muslimn-{VERSION}-windows-x64.exe"),
        ("play", d["play"], PLAY),
        ("apk", d["apk"], f"{REL}/Muslimn-{VERSION}-android.apk"),
        ("ios", d["ios"], TESTFLIGHT),
    ]
    out = "".join(
        f'<div class="card"><h3>{html.escape(c[0])}</h3><div class="req">{html.escape(c[1])}</div>'
        f'<p class="how">{html.escape(c[3])}</p>{button(k, c[2], href)}</div>'
        for k, c, href in cards)
    return (head(lang, d["title"], d["lead"], "download/") + '<div class="plain">' + top(lang, "download/") + '</div>'
            f'<article class="doc dl" style="max-width:1080px"><h1>{html.escape(d["h"])}</h1><p class="meta">{d["ver"]} {VERSION}</p>'
            f'<p class="sub">{html.escape(d["lead"])}</p><div class="dl">{out}</div>'
            f'<p class="meta" style="margin-top:28px">{html.escape(d["sums"])} <a href="{REPO}/releases">{html.escape(d["all"])}</a></p></article>' + footer(lang))


def privacy(lang):
    p, t = PRIV[lang], L[lang]
    body = "".join(f'<h2>{html.escape(h)}</h2>' + "".join(f"<p>{x}</p>" for x in ps) for h, ps in p["secs"])
    return (head(lang, p["title"], p["intro"], "privacy/") + '<div class="plain">' + top(lang, "privacy/").replace('class="top wrap"', 'class="top wrap"') + '</div>'
            f'<article class="doc"><h1>{html.escape(p["h"])}</h1><p class="meta">{p["updated"]}: {UPDATED[lang]}</p><p>{html.escape(p["intro"])}</p>{body}</article>' + footer(lang))


def write(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


SHOTS_OUT = {}


def assets():
    a = PUB / "assets"
    a.mkdir(parents=True, exist_ok=True)
    for f in ("DeenSans-ExtraLight", "DeenSans-Light", "DeenSans-Medium"):
        shutil.copy(ROOT / f"design/fonts/dist/{f}.woff2", a / f"{f}.woff2")
    icon = Image.open(ROOT / "design/app-icon/icon.png").convert("RGBA")
    icon.resize((64, 64), Image.LANCZOS).save(a / "icon-64.png", optimize=True)
    icon.resize((180, 180), Image.LANCZOS).save(a / "apple-touch-icon.png", optimize=True)
    og = Image.open(ROOT / "docs/screenshots/hero-phones.png").convert("RGB")
    og.thumbnail((1200, 630))
    og.save(a / "og.png", optimize=True)
    for lang in L:
        SHOTS_OUT[lang] = []
        src = sorted((ROOT / "docs/store" / lang).glob("0*.png"))
        for i, f in enumerate(src):
            name = f.stem
            im = Image.open(f)
            out = a / "shots" / lang
            out.mkdir(parents=True, exist_ok=True)
            im.resize((480, round(im.height * 480 / im.width)), Image.LANCZOS).save(out / f"{name}.webp", quality=82, method=6)
            SHOTS_OUT[lang].append(name)
    for lang, out in (("en", "macos-menubar-en.webp"), ("ar", "macos-menubar-ar.webp")):
        im = Image.open(ROOT / "docs/store" / lang / "macos-menubar.png")
        im.resize((1280, 800), Image.LANCZOS).save(a / out, quality=82, method=6)
    write(a / "site.css", CSS)


def main():
    if PUB.exists():
        shutil.rmtree(PUB)
    assets()
    for lang in L:
        base = PUB / PATH[lang].strip("/")
        write(base / "index.html", home(lang))
        write(base / "privacy" / "index.html", privacy(lang))
        write(base / "download" / "index.html", download(lang))
    write(PUB / "robots.txt", f"User-agent: *\nAllow: /\nSitemap: {DOMAIN}/sitemap.xml\n")
    urls = "".join(f"<url><loc>{DOMAIN}{PATH[k]}{p}</loc></url>" for k in L for p in ("", "download/", "privacy/"))
    write(PUB / "sitemap.xml", f'<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">{urls}</urlset>')
    write(PUB / "404.html", head("en", "Not found — Muslimn", "Page not found", "") + '<article class="doc"><h1>404</h1><p><a href="/">Muslimn</a></p></article></body></html>')
    print("built", sum(1 for _ in PUB.rglob("*") if _.is_file()), "files")


if __name__ == "__main__":
    main()
