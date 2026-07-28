#!/usr/bin/env python3
"""Static generator for the Prompt Mint site (EN + AR).

No framework: emits plain HTML so the whole site is a handful of files
that any CDN serves instantly. Every page carries canonical + hreflang +
Open Graph + JSON-LD so search and answer engines can parse it.

Run:  python3 website/build.py
"""

import os, re, json, datetime, shutil

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
# Must match the deployed domain — canonical, hreflang, OG and sitemap URLs
# are all derived from it. Override with SITE_URL when moving to a custom domain.
SITE = os.environ.get("SITE_URL", "https://promptmint-990.netlify.app").rstrip("/")

APP        = "Prompt Mint"
COUNT      = "5,581"
COUNT_AR   = "٥٬٥٨١"
CATEGORIES = "36"
EMAIL      = "a.m.khder.91@gmail.com"
TODAY      = datetime.date(2026, 7, 28).isoformat()

pages = []          # (path, changefreq, priority)


# --------------------------------------------------------------------------
# markdown → html (only what our legal docs use)
# --------------------------------------------------------------------------

def md_to_html(md: str) -> str:
    md = md.replace("Prompts Pro", APP)
    # the source docs cross-link as sibling .md files; the site serves .html
    md = md.replace("privacy-policy.md", "privacy.html").replace("terms-of-use.md", "terms.html")
    out, lines, in_ul = [], md.splitlines(), False

    def inline(t):
        t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
        t = re.sub(r"\[(.+?)\]\((.+?)\)", r'<a href="\2">\1</a>', t)
        return t

    for ln in lines:
        s = ln.strip()
        if not s:
            if in_ul: out.append("</ul>"); in_ul = False
            continue
        if s.startswith("- "):
            if not in_ul: out.append("<ul>"); in_ul = True
            out.append(f"<li>{inline(s[2:])}</li>"); continue
        if in_ul: out.append("</ul>"); in_ul = False
        if s.startswith("## "):  out.append(f"<h2>{inline(s[3:])}</h2>")
        elif s.startswith("# "): continue          # page <h1> comes from the template
        else:                    out.append(f"<p>{inline(s)}</p>")
    if in_ul: out.append("</ul>")
    return "\n".join(out)


# --------------------------------------------------------------------------
# shell
# --------------------------------------------------------------------------

def head(lang, title, desc, path, jsonld=None, og_type="website"):
    rtl   = lang == "ar"
    other = path[3:] if rtl else "ar/" + path
    other = other.lstrip("/")
    canon = f"{SITE}/{path}".rstrip("/")
    alt_en = f"{SITE}/{path[3:] if rtl else path}".rstrip("/")
    alt_ar = f"{SITE}/{path if rtl else 'ar/' + path}".rstrip("/")
    depth  = path.count("/")
    up     = "../" * depth
    blocks = ""
    if jsonld:
        for b in (jsonld if isinstance(jsonld, list) else [jsonld]):
            blocks += f'\n<script type="application/ld+json">{json.dumps(b, ensure_ascii=False)}</script>'
    navbase = "../" * (path.count("/") - (1 if rtl else 0))
    return f"""<!doctype html>
<html lang="{lang}"{' dir="rtl"' if rtl else ''}>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{canon}">
<link rel="alternate" hreflang="en" href="{alt_en}">
<link rel="alternate" hreflang="ar" href="{alt_ar}">
<link rel="alternate" hreflang="x-default" href="{alt_en}">
<meta property="og:type" content="{og_type}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="{canon}">
<meta property="og:image" content="{SITE}/assets/img/og-card.png">
<meta property="og:locale" content="{'ar_SA' if rtl else 'en_US'}">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#121110">
<link rel="icon" href="{up}assets/img/favicon-32.png" sizes="32x32">
<link rel="apple-touch-icon" href="{up}assets/img/icon-180.png">
<link rel="stylesheet" href="{up}assets/site.css">{blocks}
</head>
<body>
<a class="skip" href="#main">{'تخطٍّ إلى المحتوى' if rtl else 'Skip to content'}</a>
{header(lang, path, navbase, up)}
<main id="main">
"""


def header(lang, path, navbase, assetbase):
    rtl = lang == "ar"
    nav = ([("الرئيسية", "index.html"), ("حول", "about.html"),
            ("المدوّنة", "blog/"), ("الخصوصية", "privacy.html"), ("الشروط", "terms.html")]
           if rtl else
           [("Home", "index.html"), ("About", "about.html"),
            ("Blog", "blog/"), ("Privacy", "privacy.html"), ("Terms", "terms.html")])
    base = navbase
    cur = path.split("/")[-1] or "index.html"
    if path.rstrip("/").endswith("blog"): cur = "blog/"
    items = ""
    for label, href in nav:
        mark = ' aria-current="page"' if href == cur else ""
        items += f'<a href="{base}{href}"{mark}>{label}</a>'
    swap_href = (f"{SITE}/{path[3:]}" if rtl else f"{SITE}/ar/{path}").rstrip("/")
    label = "English" if rtl else "العربية"
    return f"""<header class="site">
<div class="wrap">
  <a class="brand" href="{base}index.html">
    <img src="{assetbase}assets/img/icon-180.png" alt="" width="28" height="28">
    <span>{APP}</span>
  </a>
  <nav class="main" aria-label="{'التنقل' if rtl else 'Main'}">{items}
    <a class="lang" href="{swap_href}" hreflang="{'en' if rtl else 'ar'}">{label}</a>
  </nav>
</div>
</header>"""


def footer(lang, navbase):
    rtl = lang == "ar"
    if rtl:
        links = [("حول", "about.html"), ("المدوّنة", "blog/"),
                 ("الخصوصية", "privacy.html"), ("الشروط", "terms.html")]
        fine = (f"© 2026 أنس خضر. جميع الحقوق محفوظة. {APP} تطبيق مستقل، "
                "وغير تابع لشركة Anthropic PBC أو معتمد منها. "
                '"Claude" علامة تجارية مسجّلة لشركة Anthropic PBC.')
        contact = "تواصل معنا"
    else:
        links = [("About", "about.html"), ("Blog", "blog/"),
                 ("Privacy", "privacy.html"), ("Terms", "terms.html")]
        fine = (f"© 2026 Anas Khedr. All rights reserved. {APP} is an independent app "
                "and is not affiliated with, endorsed by, or sponsored by Anthropic PBC. "
                '"Claude" is a trademark of Anthropic PBC.')
        contact = "Contact"
    ls = "".join(f'<a href="{navbase}{h}">{t}</a>' for t, h in links)
    return f"""</main>
<footer class="site">
<div class="wrap">
  <div class="cols">
    <div class="links">{ls}<a href="mailto:{EMAIL}">{contact}</a></div>
  </div>
  <p class="fine">{fine}</p>
</div>
</footer>
</body>
</html>"""


def write(path, html, freq="monthly", prio="0.6"):
    full = os.path.join(HERE, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8") as f:
        f.write(html)
    pages.append((path, freq, prio))
    print(f"  ✓ {path}")


# --------------------------------------------------------------------------
# structured data
# --------------------------------------------------------------------------

def ld_app(lang):
    return {
        "@context": "https://schema.org", "@type": "SoftwareApplication",
        "name": APP,
        "operatingSystem": "iOS 18.0 or later, macOS 14.0 or later",
        "applicationCategory": "ProductivityApplication",
        "description": ("مكتبة تضم أكثر من 5,500 برومبت جاهز للذكاء الاصطناعي، تعمل دون اتصال بالإنترنت."
                        if lang == "ar" else
                        f"An offline library of {COUNT} ready-to-use AI prompts for iPhone, iPad and Mac."),
        "offers": [
            {"@type": "Offer", "price": "0",    "priceCurrency": "USD", "name": "Free"},
            {"@type": "Offer", "price": "1.99", "priceCurrency": "USD", "name": "Lifetime"},
            {"@type": "Offer", "price": "0.99", "priceCurrency": "USD", "name": "Weekly"},
        ],
        "author": {"@type": "Person", "name": "Anas Khedr"},
        "inLanguage": ["en", "ar"],
    }


def ld_faq(qa):
    return {"@context": "https://schema.org", "@type": "FAQPage",
            "mainEntity": [{"@type": "Question", "name": q,
                            "acceptedAnswer": {"@type": "Answer", "text": a}} for q, a in qa]}


def ld_article(lang, title, desc, url, published):
    return {"@context": "https://schema.org", "@type": "Article",
            "headline": title, "description": desc,
            "inLanguage": lang, "datePublished": published, "dateModified": published,
            "mainEntityOfPage": {"@type": "WebPage", "@id": url},
            "author": {"@type": "Person", "name": "Anas Khedr"},
            "publisher": {"@type": "Organization", "name": APP,
                          "logo": {"@type": "ImageObject", "url": f"{SITE}/assets/img/icon-512.png"}},
            "image": f"{SITE}/assets/img/og-card.png"}


def faq_html(qa, heading):
    items = "".join(
        f"<details><summary>{q}</summary><p>{a}</p></details>" for q, a in qa)
    return f'<section class="faq"><div class="wrap"><h2>{heading}</h2>{items}</div></section>'


# --------------------------------------------------------------------------
# content
# --------------------------------------------------------------------------

FAQ_EN = [
 ("Is Prompt Mint free?",
  f"Yes. You can browse all {CATEGORIES} categories and open three full prompts for free. "
  "A one-time $1.99 Lifetime unlock removes the limit forever; a $0.99/week subscription is also available."),
 ("Does Prompt Mint need an internet connection?",
  f"No. All {COUNT} prompts are bundled inside the app, so search and browsing work fully offline. "
  "The only network feature is optional iCloud sync for your favourites."),
 ("Do I need a Claude subscription to use it?",
  "No. Prompt Mint is a prompt library — you can copy any prompt and paste it into any AI assistant. "
  "The optional \"Open in Claude\" button hands the prompt to the Claude app if you have it installed."),
 ("Is Prompt Mint made by Anthropic?",
  "No. Prompt Mint is an independent app and is not affiliated with, endorsed by, or sponsored by Anthropic PBC. "
  "\"Claude\" is a trademark of Anthropic PBC."),
 ("What data does Prompt Mint collect?",
  "None. There is no analytics, no advertising identifier, and no third-party tracking SDK. "
  "Favourites stay on your device and, if you enable iCloud, in your own private CloudKit database."),
 ("Which devices are supported?",
  "iPhone and iPad running iOS 18 or later, and Mac running macOS 14 or later. One purchase covers all of them."),
]

FAQ_AR = [
 ("هل تطبيق Prompt Mint مجاني؟",
  f"نعم. يمكنك تصفّح جميع الفئات الـ{CATEGORIES} وفتح ثلاثة برومبتات كاملة مجاناً. "
  "وبشراء لمرة واحدة بقيمة 1.99 دولار تحصل على وصول مدى الحياة، أو باشتراك أسبوعي بقيمة 0.99 دولار."),
 ("هل يحتاج التطبيق إلى اتصال بالإنترنت؟",
  f"لا. جميع البرومبتات البالغ عددها {COUNT} مضمّنة داخل التطبيق، لذا يعمل البحث والتصفّح دون اتصال تماماً. "
  "الميزة الوحيدة التي تستخدم الشبكة هي مزامنة المفضلة عبر iCloud، وهي اختيارية."),
 ("هل أحتاج إلى اشتراك في Claude لاستخدامه؟",
  "لا. Prompt Mint مكتبة برومبتات — يمكنك نسخ أي برومبت ولصقه في أي مساعد ذكاء اصطناعي. "
  "زر «افتح في Claude» اختياري ويعمل إذا كان تطبيق Claude مثبّتاً لديك."),
 ("هل التطبيق من إنتاج شركة Anthropic؟",
  "لا. Prompt Mint تطبيق مستقل وغير تابع لشركة Anthropic PBC ولا معتمد أو مدعوم منها. "
  "و«Claude» علامة تجارية مسجّلة لشركة Anthropic PBC."),
 ("ما البيانات التي يجمعها التطبيق؟",
  "لا شيء. لا توجد تحليلات ولا معرّفات إعلانية ولا أي حزمة تتبّع من طرف ثالث. "
  "تبقى مفضلاتك على جهازك، وإن فعّلت iCloud فتُخزَّن في قاعدة بياناتك الخاصة على CloudKit."),
 ("ما الأجهزة المدعومة؟",
  "أجهزة iPhone وiPad التي تعمل بنظام iOS 18 أو أحدث، وأجهزة Mac بنظام macOS 14 أو أحدث. وشراء واحد يغطيها جميعاً."),
]


def devices(lang):
    s = "-ar" if lang == "ar" else "-en"
    alt = (["لقطة من تطبيق Prompt Mint على iPhone",
            "لقطة من التطبيق على iPad",
            "لقطة من التطبيق على Mac"] if lang == "ar" else
           [f"{APP} running on iPhone", f"{APP} on iPad", f"{APP} on Mac"])
    up = "../" if lang == "ar" else ""
    return f"""<div class="devices">
  <img src="{up}assets/img/iphone-home{s}.png" alt="{alt[0]}" width="900" height="1837" loading="lazy">
  <img src="{up}assets/img/ipad{s}.png" alt="{alt[1]}" width="1100" height="1435" loading="lazy">
  <img class="mac" src="{up}assets/img/mac{s}.png" alt="{alt[2]}" width="1600" height="1067" loading="lazy">
</div>"""


def home(lang):
    rtl = lang == "ar"
    path = "ar/index.html" if rtl else "index.html"
    up = "../" if rtl else ""
    if rtl:
        title = f"{APP} — أكثر من ٥٬٥٠٠ برومبت جاهز للذكاء الاصطناعي"
        desc  = ("مكتبة برومبتات احترافية تعمل دون إنترنت على iPhone وiPad وMac. "
                 "أكثر من 5,500 برومبت في 36 فئة. انسخ أي برومبت أو افتحه في Claude مباشرة.")
        h1    = "أكثر من ٥٬٥٠٠ برومبت جاهز"
        lede  = ("مكتبة منسّقة تعمل دون اتصال بالإنترنت على iPhone وiPad وMac. "
                 "ابحث، انسخ، وابدأ العمل فوراً.")
        body = f"""
<section><div class="wrap">
<h2>لماذا Prompt Mint؟</h2>
<div class="grid">
  <div class="card"><span class="stat">{COUNT_AR}</span><h3>برومبت جاهز</h3><p>مكتوبة بعناية وجاهزة للاستخدام في العمل الحقيقي.</p></div>
  <div class="card"><span class="stat">٣٦</span><h3>فئة</h3><p>من الكتابة والبرمجة إلى التسويق والقانون والصحة.</p></div>
  <div class="card"><span class="stat">٠</span><h3>تتبّع</h3><p>لا تحليلات، ولا إعلانات، ولا حزم تتبّع من أي طرف ثالث.</p></div>
</div>
</div></section>

<section><div class="wrap">
<h2>كيف يعمل</h2>
<div class="grid">
  <div class="card"><h3>١. تصفّح أو ابحث</h3><p>تنقّل بين ٣٦ فئة، أو ابحث في العناوين والنصوص والوسوم دفعة واحدة.</p></div>
  <div class="card"><h3>٢. انسخ البرومبت</h3><p>بضغطة واحدة يصبح البرومبت في الحافظة، جاهزاً لأي مساعد ذكاء اصطناعي.</p></div>
  <div class="card"><h3>٣. أو افتحه في Claude</h3><p>يمكنك إرسال البرومبت مباشرة إلى تطبيق Claude إن كان مثبّتاً لديك.</p></div>
</div>
</div></section>

<section><div class="wrap">
<h2>يعمل دون إنترنت — فعلياً</h2>
<p>جميع البرومبتات مضمّنة داخل التطبيق نفسه. لا يوجد خادم، ولا حساب إلزامي، ولا انتظار للتحميل.
تسجيل الدخول عبر Apple اختياري تماماً ويُستخدم فقط لمزامنة مفضلاتك بين أجهزتك عبر iCloud.</p>
<p class="muted">Prompt Mint تطبيق مستقل وغير تابع لشركة Anthropic PBC.</p>
</div></section>
"""
        faqs, faq_head = FAQ_AR, "الأسئلة الشائعة"
    else:
        title = f"{APP} — {COUNT}+ Ready-to-Use AI Prompts for iPhone, iPad & Mac"
        desc  = (f"An offline library of {COUNT} professional AI prompts across {CATEGORIES} categories. "
                 "Search, copy, or open any prompt directly in Claude. No account, no tracking.")
        h1    = f"{COUNT}+ ready-to-use AI prompts"
        lede  = ("A curated library that works completely offline on iPhone, iPad and Mac. "
                 "Search it, copy a prompt, get to work.")
        body = f"""
<section><div class="wrap">
<h2>Why Prompt Mint</h2>
<div class="grid">
  <div class="card"><span class="stat">{COUNT}</span><h3>Prompts</h3><p>Written and edited for real work, not filler.</p></div>
  <div class="card"><span class="stat">{CATEGORIES}</span><h3>Categories</h3><p>Writing and coding through marketing, legal, health and more.</p></div>
  <div class="card"><span class="stat">0</span><h3>Trackers</h3><p>No analytics, no ads, no third-party SDKs. None.</p></div>
</div>
</div></section>

<section><div class="wrap">
<h2>How it works</h2>
<div class="grid">
  <div class="card"><h3>1. Browse or search</h3><p>Move through {CATEGORIES} categories, or search titles, prompt text and tags at once.</p></div>
  <div class="card"><h3>2. Copy the prompt</h3><p>One tap puts the full prompt on your clipboard, ready for any AI assistant.</p></div>
  <div class="card"><h3>3. Or open in Claude</h3><p>Hand the prompt straight to the Claude app if you have it installed.</p></div>
</div>
</div></section>

<section><div class="wrap">
<h2>Genuinely offline</h2>
<p>Every prompt ships inside the app binary. There is no server, no required account, and nothing to
download on first run. Sign in with Apple is entirely optional and is used only to sync your favourites
across your own devices through iCloud.</p>
<p class="muted">{APP} is an independent app and is not affiliated with Anthropic PBC.</p>
</div></section>
"""
        faqs, faq_head = FAQ_EN, "Frequently asked questions"

    html = head(lang, title, desc, path, jsonld=[ld_app(lang), ld_faq(faqs)])
    html += f"""<section class="hero"><div class="wrap">
<h1>{h1}</h1>
<p class="lede">{lede}</p>
<div class="cta">
  <a class="btn btn-primary" href="#get">{'حمّل التطبيق' if rtl else 'Get the app'}</a>
  <a class="btn btn-ghost" href="blog/">{'اقرأ المدوّنة' if rtl else 'Read the blog'}</a>
</div>
{devices(lang)}
</div></section>
{body}
{faq_html(faqs, faq_head)}
<section id="get"><div class="wrap" style="text-align:center">
<h2>{'جاهز للبدء؟' if rtl else 'Ready to start?'}</h2>
<p class="muted">{'متوفر لأجهزة iPhone وiPad وMac.' if rtl else 'Available for iPhone, iPad and Mac.'}</p>
</div></section>
"""
    html += footer(lang, "")
    write(path, html, "weekly", "1.0")


def about(lang):
    rtl = lang == "ar"
    path = "ar/about.html" if rtl else "about.html"
    up = "../" if rtl else ""
    if rtl:
        title = f"حول {APP} — من نحن وكيف بُني التطبيق"
        desc  = "تعرّف على Prompt Mint: مكتبة برومبتات مستقلة تعمل دون إنترنت، بلا تتبّع ولا إعلانات."
        inner = f"""<h1>حول {APP}</h1>
<p class="updated">تطبيق مستقل — غير تابع لشركة Anthropic PBC</p>
<h2>الفكرة</h2>
<p>معظم من يستخدم مساعدات الذكاء الاصطناعي يعيد كتابة البرومبت نفسه مراراً. Prompt Mint يحلّ هذه المشكلة
ببساطة: مكتبة منسّقة تضم {COUNT} برومبت مكتوباً ومراجعاً، مقسّمة على {CATEGORIES} فئة، متاحة على جهازك فوراً.</p>
<h2>المبادئ</h2>
<ul>
<li><strong>يعمل دون إنترنت.</strong> كل البرومبتات مضمّنة داخل التطبيق. لا خادم ولا انتظار.</li>
<li><strong>لا تتبّع.</strong> لا تحليلات، ولا معرّفات إعلانية، ولا أي حزمة طرف ثالث.</li>
<li><strong>لا حساب إلزامي.</strong> تسجيل الدخول عبر Apple اختياري، ويُستخدم لمزامنة المفضلة فقط.</li>
<li><strong>سعر واضح.</strong> ثلاثة برومبتات مجاناً، ثم شراء لمرة واحدة أو اشتراك أسبوعي. بلا إعلانات.</li>
</ul>
<h2>المطوّر</h2>
<p>طوّر التطبيق أنس خضر. للاستفسارات أو الملاحظات: <a href="mailto:{EMAIL}">{EMAIL}</a>.</p>
<h2>بيان الاستقلالية</h2>
<p>Prompt Mint تطبيق مستقل وغير تابع لشركة Anthropic PBC ولا معتمد أو مدعوم منها.
تُستخدم كلمة «Claude» للإشارة الوصفية إلى مساعد الذكاء الاصطناعي الذي كُتبت هذه البرومبتات من أجله،
وهي علامة تجارية مسجّلة لشركة Anthropic PBC.</p>"""
    else:
        title = f"About {APP} — who makes it and how it is built"
        desc  = ("Prompt Mint is an independent, offline-first AI prompt library for iPhone, iPad and Mac. "
                 "No tracking, no ads, no required account.")
        inner = f"""<h1>About {APP}</h1>
<p class="updated">An independent app — not affiliated with Anthropic PBC</p>
<h2>The idea</h2>
<p>Most people using an AI assistant end up rewriting the same prompt over and over. {APP} fixes that
plainly: a curated library of {COUNT} written and edited prompts across {CATEGORIES} categories, sitting
on your device and ready the moment you need it.</p>
<h2>Principles</h2>
<ul>
<li><strong>Offline first.</strong> Every prompt ships inside the app. No server, no waiting.</li>
<li><strong>No tracking.</strong> No analytics, no advertising identifier, no third-party SDKs.</li>
<li><strong>No required account.</strong> Sign in with Apple is optional and only syncs favourites.</li>
<li><strong>Honest pricing.</strong> Three prompts free, then a one-time unlock or a weekly pass. Never ads.</li>
</ul>
<h2>Who makes it</h2>
<p>{APP} is built by Anas Khedr. Questions or feedback: <a href="mailto:{EMAIL}">{EMAIL}</a>.</p>
<h2>Independence</h2>
<p>{APP} is an independent app and is not affiliated with, endorsed by, or sponsored by Anthropic PBC.
"Claude" is used nominatively to describe the AI assistant these prompts are written for, and is a
trademark of Anthropic PBC.</p>"""
    html = head(lang, title, desc, path)
    html += f'<section><div class="wrap prose">{inner}</div></section>'
    html += footer(lang, "")
    write(path, html, "monthly", "0.7")


def legal(lang, kind):
    rtl = lang == "ar"
    fname = f"{kind}.html"
    path = ("ar/" + fname) if rtl else fname
    up = "../" if rtl else ""
    src = os.path.join(ROOT, "docs",
                       "privacy-policy.md" if kind == "privacy" else "terms-of-use.md")
    body_en = md_to_html(open(src, encoding="utf-8").read()) if os.path.exists(src) else ""

    if kind == "privacy":
        t_en = f"Privacy Policy — {APP}"
        d_en = f"How {APP} handles your data: no analytics, no ads, no third-party tracking."
        h_en = "Privacy Policy"
        t_ar, h_ar = f"سياسة الخصوصية — {APP}", "سياسة الخصوصية"
        d_ar = "كيف يتعامل Prompt Mint مع بياناتك: لا تحليلات ولا إعلانات ولا تتبّع من أي طرف ثالث."
        body_ar = f"""<h2>١. ما الذي نجمعه</h2>
<p>صُمِّم {APP} ليجمع أقل قدر ممكن من المعلومات:</p>
<ul>
<li><strong>معرّف تسجيل الدخول عبر Apple.</strong> إن اخترت تسجيل الدخول، تزوّدنا Apple بمعرّف ثابت ومجهول. يُخزَّن في سلسلة المفاتيح على جهازك ولا يُرسل إلى أي خادم نملكه.</li>
<li><strong>المفضلة والبرومبتات المستخدمة مؤخراً.</strong> تُحفظ محلياً على جهازك، وإن فعّلت iCloud تُزامَن إلى قاعدة بياناتك الخاصة على CloudKit التي لا يطّلع عليها أحد سواك.</li>
<li><strong>تفضيلات التطبيق.</strong> مثل اختيار المظهر، وتُخزَّن محلياً فقط.</li>
</ul>
<h2>٢. ما الذي لا نجمعه</h2>
<ul>
<li>لا نجمع أي بيانات تحليلية.</li>
<li>لا نستخدم أي معرّف إعلاني.</li>
<li>لا ندرج أي حزمة طرف ثالث تتعقّبك عبر التطبيقات أو المواقع.</li>
<li>لا نبيع بياناتك — إذ لا توجد بيانات لبيعها أصلاً.</li>
</ul>
<h2>٣. أطراف ثالثة</h2>
<p>تعالج <strong>Apple</strong> تسجيل الدخول ومزامنة iCloud وفق سياسة الخصوصية الخاصة بها.
وعند الضغط على «افتح في Claude» يُسلَّم البرومبت إلى تطبيق Claude الرسمي، وتحكم سياسة خصوصية
Anthropic التعامل معه من تلك اللحظة.</p>
<h2>٤. حقوقك</h2>
<p>يمكنك حذف جميع بياناتك في أي وقت بحذف التطبيق، أو من خلال «الإعدادات ← حذف الحساب» داخل التطبيق.</p>
<h2>٥. التواصل</h2>
<p>لأي استفسار بخصوص الخصوصية: <a href="mailto:{EMAIL}">{EMAIL}</a></p>
<h2>٦. اللغة المُعتمدة</h2>
<p>هذه ترجمة عربية مقدَّمة للتيسير. في حال وجود أي اختلاف، تكون <a href="{SITE}/privacy.html">النسخة الإنجليزية</a> هي المرجع المُعتمد.</p>"""
    else:
        t_en = f"Terms of Use — {APP}"
        d_en = f"The terms that govern your use of {APP} on iPhone, iPad and Mac."
        h_en = "Terms of Use"
        t_ar, h_ar = f"شروط الاستخدام — {APP}", "شروط الاستخدام"
        d_ar = "الشروط التي تحكم استخدامك لتطبيق Prompt Mint على iPhone وiPad وMac."
        body_ar = f"""<h2>١. الترخيص</h2>
<p>نمنحك ترخيصاً شخصياً غير حصري وغير قابل للنقل لاستخدام {APP} على الأجهزة التي تملكها،
لأغراض شخصية أو تجارية. ويمكنك استخدام البرومبتات المضمّنة في أي عمل مشروع، بما في ذلك العمل المدفوع للعملاء.</p>
<p>ولا يجوز لك:</p>
<ul>
<li>إعادة توزيع مكتبة البرومبتات بوصفها منتجاً أو خدمة خاصة بك.</li>
<li>بيع التطبيق أو ترخيصه من الباطن أو تأجيره.</li>
<li>إجراء هندسة عكسية للتطبيق إلا في الحدود التي يسمح بها القانون صراحة.</li>
<li>إزالة إشعارات حقوق النشر أو تعديلها.</li>
</ul>
<h2>٢. تطبيق مستقل</h2>
<p>{APP} غير تابع لشركة Anthropic PBC ولا معتمد منها. و«Claude» علامة تجارية مسجّلة لشركة Anthropic PBC،
وتُستخدم هنا للإشارة الوصفية فقط.</p>
<h2>٣. المشتريات داخل التطبيق</h2>
<p>يتيح التطبيق فتح ثلاثة برومبتات مجاناً. ولإزالة هذا الحد يمكنك شراء «الوصول مدى الحياة» لمرة واحدة،
أو الاشتراك الأسبوعي الذي يتجدد تلقائياً ما لم يُلغَ قبل ٢٤ ساعة على الأقل من نهاية الفترة.
وتُدار جميع المدفوعات عبر Apple، ويمكنك إدارة اشتراكك أو إلغاؤه من إعدادات حساب Apple.</p>
<h2>٤. إخلاء المسؤولية</h2>
<p>يُقدَّم التطبيق «كما هو» دون أي ضمانات. والبرومبتات أدوات مساعدة، وتقع على عاتقك مسؤولية مراجعة
أي مخرجات ينتجها الذكاء الاصطناعي قبل الاعتماد عليها.</p>
<h2>٥. التواصل</h2>
<p><a href="mailto:{EMAIL}">{EMAIL}</a></p>
<h2>٦. اللغة المُعتمدة</h2>
<p>هذه ترجمة عربية مقدَّمة للتيسير. في حال وجود أي اختلاف، تكون <a href="{SITE}/terms.html">النسخة الإنجليزية</a> هي المرجع المُعتمد.</p>"""

    title, desc, h1, body = ((t_ar, d_ar, h_ar, body_ar) if rtl else (t_en, d_en, h_en, body_en))
    eff = "سارية اعتباراً من ٢٤ مايو ٢٠٢٦" if rtl else "Effective May 24, 2026"
    html = head(lang, title, desc, path)
    html += (f'<section><div class="wrap prose"><h1>{h1}</h1>'
             f'<p class="updated">{eff}</p>{body}</div></section>')
    html += footer(lang, "")
    write(path, html, "yearly", "0.4")


# --------------------------------------------------------------------------
# blog
# --------------------------------------------------------------------------
# Each post targets a real search intent, answers the question in the first
# paragraph (answer engines quote the opening), and carries a FAQ block so
# the Q&A is machine-extractable.

POSTS_EN = [
 dict(slug="how-to-write-better-ai-prompts",
      tag="Guide",
      title="How to Write Better AI Prompts: 7 Rules That Actually Work",
      desc="A practical guide to writing AI prompts that produce useful output: give role, context, format, constraints and examples.",
      lede="A good AI prompt does five things: it assigns a role, supplies context, states the output format, sets constraints, and shows an example. Prompts that miss these usually fail for the same reason — the model is guessing at what you meant.",
      body="""
<h2>1. Assign a role</h2>
<p>Open by telling the model who it should be. "You are a senior tax accountant reviewing a small business return" narrows vocabulary, assumptions and depth far more effectively than "help me with taxes".</p>
<h2>2. Give the context it cannot infer</h2>
<p>The model does not know your audience, your constraints, or what you already tried. Two sentences of context — who this is for, what it is competing with, what failed before — usually improves output more than any clever phrasing.</p>
<h2>3. State the output format explicitly</h2>
<p>Ask for exactly the shape you want: "return a markdown table with three columns", "under 150 words", "reply with JSON only". Unspecified format is the single most common cause of output you have to rewrite.</p>
<h2>4. Set constraints, including negative ones</h2>
<p>Tell it what to avoid. "No salesy language", "do not invent statistics", "avoid the word 'delve'". Constraints do more work than adjectives like "professional".</p>
<h2>5. Show one example</h2>
<p>A single worked example (one-shot prompting) teaches tone and structure faster than a paragraph describing them. Two or three examples is better still when the format is unusual.</p>
<h2>6. Ask for reasoning when accuracy matters</h2>
<p>For analysis, add "think through this step by step before answering". For creative work, skip it — it tends to flatten voice.</p>
<h2>7. Iterate on the prompt, not the output</h2>
<p>If you find yourself editing the same flaw twice, fix the prompt instead. A prompt you refine once and reuse a hundred times is worth ten minutes of work.</p>
<h2>Putting it together</h2>
<p>A weak prompt: <em>"Write a cold email."</em></p>
<p>A strong prompt: <em>"You are a B2B sales writer. Draft a cold outreach email to a Head of Ops at a 200-person logistics company. Explain mutual benefit clearly, avoid salesy language, include one specific call to action, and stay under 200 words."</em></p>
<p>The second one works because nothing is left to guess.</p>
""",
      faq=[("What makes an AI prompt effective?",
            "An effective prompt assigns a role, supplies context the model cannot infer, states the output format explicitly, sets constraints including what to avoid, and ideally shows one example."),
           ("How long should an AI prompt be?",
            "Long enough to remove ambiguity, which is usually two to six sentences. Length itself does not help — specificity does. Cut any word that does not change the output."),
           ("Should I tell the AI to think step by step?",
            "For analysis, maths and multi-step reasoning, yes — it measurably improves accuracy. For creative or voice-driven writing, it tends to flatten the result, so leave it out."),
           ("Why does the AI ignore part of my prompt?",
            "Usually because the instruction was implied rather than stated, or it conflicted with another instruction. Put the most important constraint last and state it as a rule, not a preference.")]),

 dict(slug="claude-prompts-for-marketing",
      tag="Marketing",
      title="AI Prompts for Marketing Teams: Campaigns, Copy and Positioning",
      desc="Ready-to-use AI prompt patterns for marketing work — positioning, landing page copy, ad variants, email sequences and campaign briefs.",
      lede="Marketing is where AI prompts pay off fastest, because most marketing output is structured: a positioning statement, a landing page, five ad variants, a nurture sequence. Give the model the structure and it fills it reliably.",
      body="""
<h2>Positioning</h2>
<p>Ask for a positioning statement in a fixed template — for a defined audience, the product is the category that benefit, unlike the alternative. Forcing the template surfaces the gaps in your own thinking.</p>
<h2>Landing page copy</h2>
<p>Request the page section by section: hero headline, subhead, three benefit blocks, objection handling, call to action. Asking for a whole page in one shot produces filler; asking section by section produces copy you can ship.</p>
<h2>Ad variants</h2>
<p>Ask for variants that differ on a stated axis — angle, not wording. "Five variants: one fear-of-missing-out, one social proof, one price, one speed, one status" beats "five variants" every time.</p>
<h2>Email sequences</h2>
<p>Specify the number of emails, the days between them, and the single job of each. The most common failure is every email in the sequence making the same argument.</p>
<h2>Campaign briefs</h2>
<p>Give the model objective, audience, channel, budget and constraint, and ask for a week-by-week plan with dependencies. Then argue with the result — the first draft is a thinking tool, not a plan.</p>
<h2>What to keep human</h2>
<p>Claims, numbers and customer quotes. Ask the model explicitly not to invent statistics, and verify anything that sounds authoritative before it ships.</p>
""",
      faq=[("Can AI write marketing copy that converts?",
            "It writes strong first drafts, especially for structured formats like landing pages and email sequences. Conversion still depends on your offer and your claims, which need a human to verify."),
           ("What is the best prompt for writing ad copy?",
            "Ask for variants that differ on a named angle rather than on wording — for example one FOMO, one social proof, one price, one speed. Also give the audience, the product and a word limit."),
           ("How do I stop AI from inventing statistics in marketing copy?",
            "State it as an explicit rule in the prompt: do not invent statistics, figures or customer quotes; leave a placeholder instead. Then check anything numeric before publishing.")]),

 dict(slug="claude-prompts-for-coding",
      tag="Coding",
      title="AI Prompts for Coding: Reviews, Refactors, Tests and Debugging",
      desc="Prompt patterns that make AI genuinely useful for software work — code review, refactoring, test generation and debugging.",
      lede="AI is most useful in coding when the task has a verifiable answer: does the test pass, does the type check, does the bug reproduce. Prompts that lean on verification produce far better results than prompts that ask for opinions.",
      body="""
<h2>Code review</h2>
<p>Ask for specific classes of problem rather than "review this". Naming the categories — race conditions, unhandled errors, N+1 queries, off-by-one — produces concrete findings instead of style commentary.</p>
<h2>Refactoring</h2>
<p>State the invariant that must hold: "refactor this to remove the nested callbacks; behaviour and public API must not change". Without a stated invariant the model will happily improve the code and break it.</p>
<h2>Test generation</h2>
<p>Ask for the edge cases first, then the tests. "List the edge cases for this function, then write a test for each" reliably beats "write tests", which tends to produce three happy-path cases.</p>
<h2>Debugging</h2>
<p>Give the model the error, the relevant code, and what you already ruled out. The last part matters most — without it you get the same three obvious suggestions every time.</p>
<h2>Explaining unfamiliar code</h2>
<p>Ask for the data flow rather than a line-by-line description: "trace what happens to the request object from entry to response". Line-by-line explanations restate the code; data flow explains it.</p>
<h2>The rule that matters</h2>
<p>Never ship generated code you have not read. The failure mode is not code that crashes — it is code that looks right, runs, and is subtly wrong.</p>
""",
      faq=[("Is AI good at writing code?",
            "It is strong at well-specified, verifiable tasks — writing tests, refactoring with a stated invariant, explaining unfamiliar code. It is weaker at architectural judgement and at anything where the requirements are ambiguous."),
           ("What is the best prompt for code review?",
            "Name the specific problem classes you want checked — race conditions, unhandled errors, N+1 queries, boundary conditions — rather than asking for a general review, which returns mostly style notes."),
           ("How do I get AI to write better tests?",
            "Ask it to enumerate the edge cases first and then write one test per case. Asking directly for tests usually produces only happy-path coverage."),
           ("Should I trust AI-generated code?",
            "Read every line before shipping it. The dangerous failure is not code that crashes — it is code that runs and is subtly wrong.")]),
]

POSTS_AR = [
 dict(slug="how-to-write-better-ai-prompts",
      tag="دليل",
      title="كيف تكتب برومبت أفضل للذكاء الاصطناعي: ٧ قواعد عملية",
      desc="دليل عملي لكتابة برومبتات تنتج مخرجات مفيدة: حدّد الدور، وامنح السياق، واذكر الصيغة والقيود والمثال.",
      lede="البرومبت الجيد يفعل خمسة أشياء: يحدّد الدور، ويمنح السياق، ويذكر صيغة المخرجات، ويضع القيود، ويعرض مثالاً. ومعظم البرومبتات التي تفشل تفشل للسبب نفسه — النموذج يخمّن ما الذي قصدته.",
      body="""
<h2>١. حدّد الدور</h2>
<p>ابدأ بإخبار النموذج بمن يجب أن يكون. «أنت محاسب ضرائب خبير يراجع إقراراً لشركة صغيرة» أدقّ بكثير من «ساعدني في الضرائب».</p>
<h2>٢. امنحه السياق الذي لا يستطيع استنتاجه</h2>
<p>النموذج لا يعرف جمهورك ولا قيودك ولا ما جرّبته من قبل. جملتان من السياق تحسّنان النتيجة أكثر من أي صياغة ذكية.</p>
<h2>٣. اذكر صيغة المخرجات صراحة</h2>
<p>اطلب الشكل الذي تريده بالضبط: «جدول من ثلاثة أعمدة»، «أقل من ١٥٠ كلمة»، «أجب بصيغة JSON فقط». إغفال الصيغة هو أكثر أسباب إعادة الكتابة شيوعاً.</p>
<h2>٤. ضع قيوداً، بما فيها السلبية</h2>
<p>قل له ما يجب تجنّبه: «بلا لغة تسويقية مبالغة»، «لا تختلق أرقاماً». القيود أنفع من الصفات العامة مثل «احترافي».</p>
<h2>٥. اعرض مثالاً واحداً</h2>
<p>مثال واحد مكتمل يعلّم النموذج النبرة والبنية أسرع من فقرة تصفهما.</p>
<h2>٦. اطلب التفكير خطوة بخطوة عند الحاجة للدقة</h2>
<p>في التحليل والحساب، أضف «فكّر خطوة بخطوة قبل الإجابة». أما في الكتابة الإبداعية فتجنّبها لأنها تُفقد النص روحه.</p>
<h2>٧. حسّن البرومبت لا المخرجات</h2>
<p>إن وجدت نفسك تصحّح العيب نفسه مرتين، فعدّل البرومبت. برومبت تضبطه مرة وتستخدمه مئة مرة يستحق عشر دقائق من وقتك.</p>
""",
      faq=[("ما الذي يجعل البرومبت فعّالاً؟",
            "البرومبت الفعّال يحدّد الدور، ويمنح السياق الذي لا يستطيع النموذج استنتاجه، ويذكر صيغة المخرجات صراحة، ويضع قيوداً تشمل ما يجب تجنّبه، ويعرض مثالاً واحداً على الأقل."),
           ("ما الطول المناسب للبرومبت؟",
            "الطول الكافي لإزالة الغموض، وغالباً من جملتين إلى ست جمل. الطول بحد ذاته لا ينفع، بل التحديد. احذف أي كلمة لا تغيّر المخرجات."),
           ("هل أطلب من النموذج التفكير خطوة بخطوة؟",
            "نعم في التحليل والرياضيات والمهام متعددة الخطوات، فذلك يحسّن الدقة فعلياً. أما في الكتابة الإبداعية فيُفضَّل تركها لأنها تُضعف الأسلوب.")]),

 dict(slug="claude-prompts-for-marketing",
      tag="تسويق",
      title="برومبتات الذكاء الاصطناعي للتسويق: الحملات والنصوص والتموضع",
      desc="أنماط برومبتات جاهزة للعمل التسويقي: التموضع، صفحات الهبوط، الإعلانات، تسلسل البريد، وخطط الحملات.",
      lede="التسويق هو المجال الذي تظهر فيه فائدة البرومبتات أسرع من غيره، لأن معظم مخرجاته منظّمة: بيان تموضع، صفحة هبوط، خمس نسخ إعلانية، تسلسل بريدي. امنح النموذج البنية وسيملؤها باتساق.",
      body="""
<h2>التموضع</h2>
<p>اطلب بيان تموضع بقالب ثابت: لجمهور محدّد، المنتج هو الفئة التي تحقّق الفائدة، بخلاف البديل. القالب نفسه يكشف الثغرات في تفكيرك.</p>
<h2>نصوص صفحات الهبوط</h2>
<p>اطلب الصفحة قسماً قسماً: العنوان الرئيسي، ثم العنوان الفرعي، ثم ثلاث فوائد، ثم معالجة الاعتراضات، ثم الدعوة للإجراء. طلب الصفحة كاملة دفعة واحدة ينتج حشواً.</p>
<h2>النسخ الإعلانية</h2>
<p>اطلب نسخاً تختلف في الزاوية لا في الصياغة: واحدة تعتمد الخوف من الفوات، وأخرى الدليل الاجتماعي، وثالثة السعر، ورابعة السرعة.</p>
<h2>تسلسل البريد</h2>
<p>حدّد عدد الرسائل والمدة بينها ومهمة كل رسالة. الخطأ الأشيع أن تكرّر كل رسالة الحجّة نفسها.</p>
<h2>ما يجب أن يبقى بشرياً</h2>
<p>الادّعاءات والأرقام واقتباسات العملاء. اطلب صراحة ألّا يختلق النموذج إحصاءات، وتحقّق من كل رقم قبل النشر.</p>
""",
      faq=[("هل يمكن للذكاء الاصطناعي كتابة نصوص تسويقية تحقّق تحويلاً؟",
            "ينتج مسودات أولى قوية، خاصة في الصيغ المنظّمة مثل صفحات الهبوط وتسلسلات البريد. لكن التحويل يظل معتمداً على عرضك وادّعاءاتك، وهي تحتاج مراجعة بشرية."),
           ("كيف أمنع النموذج من اختلاق الإحصاءات؟",
            "اجعلها قاعدة صريحة في البرومبت: لا تختلق أي إحصاءات أو أرقام أو اقتباسات، واترك مكاناً فارغاً بدلاً منها. ثم تحقّق من كل رقم قبل النشر.")]),

 dict(slug="claude-prompts-for-coding",
      tag="برمجة",
      title="برومبتات الذكاء الاصطناعي للبرمجة: المراجعة وإعادة الهيكلة والاختبارات",
      desc="أنماط برومبتات تجعل الذكاء الاصطناعي مفيداً فعلاً في العمل البرمجي: مراجعة الكود، إعادة الهيكلة، توليد الاختبارات، وتصحيح الأخطاء.",
      lede="يكون الذكاء الاصطناعي أنفع ما يكون في البرمجة حين تكون للمهمة إجابة قابلة للتحقّق: هل نجح الاختبار؟ هل مرّ فحص الأنواع؟ هل تكرّر الخطأ؟ البرومبتات التي تتكئ على التحقّق أفضل بكثير من تلك التي تطلب رأياً.",
      body="""
<h2>مراجعة الكود</h2>
<p>اطلب أصنافاً محدّدة من المشكلات بدل «راجع هذا الكود»: تعارض التزامن، الأخطاء غير المعالَجة، استعلامات N+1، أخطاء الحدود. التحديد ينتج ملاحظات ملموسة بدل تعليقات على الأسلوب.</p>
<h2>إعادة الهيكلة</h2>
<p>اذكر الثابت الذي يجب ألّا يتغيّر: «أعد هيكلة هذا لإزالة التداخل، على ألّا يتغيّر السلوك أو الواجهة العامة». بدون ذلك سيحسّن النموذج الكود ويكسره.</p>
<h2>توليد الاختبارات</h2>
<p>اطلب الحالات الحديّة أولاً ثم الاختبارات: «اذكر الحالات الحديّة لهذه الدالة، ثم اكتب اختباراً لكل حالة». الطلب المباشر للاختبارات ينتج غالباً ثلاث حالات ناجحة فقط.</p>
<h2>تصحيح الأخطاء</h2>
<p>امنح النموذج الخطأ والكود وما استبعدته بالفعل. الجزء الأخير هو الأهم، وبدونه ستحصل على الاقتراحات الثلاثة البديهية نفسها في كل مرة.</p>
<h2>القاعدة الأهم</h2>
<p>لا تشحن كوداً مولَّداً لم تقرأه. الخطر ليس في كود يتعطّل، بل في كود يبدو صحيحاً ويعمل، لكنه خاطئ بصمت.</p>
""",
      faq=[("هل الذكاء الاصطناعي جيد في كتابة الكود؟",
            "هو قوي في المهام المحدّدة القابلة للتحقّق مثل كتابة الاختبارات وإعادة الهيكلة بثابت معلن وشرح كود غير مألوف. وأضعف في القرارات المعمارية وفي أي مهمة متطلباتها غامضة."),
           ("هل أثق بالكود الذي يولّده الذكاء الاصطناعي؟",
            "اقرأ كل سطر قبل شحنه. الخطر الحقيقي ليس كوداً يتعطّل، بل كود يعمل ويكون خاطئاً بصمت.")]),
]


def blog_index(lang):
    rtl = lang == "ar"
    path = "ar/blog/index.html" if rtl else "blog/index.html"
    up = "../../" if rtl else "../"
    posts = POSTS_AR if rtl else POSTS_EN
    if rtl:
        title = f"المدوّنة — {APP}"
        desc  = "مقالات عملية عن كتابة برومبتات الذكاء الاصطناعي واستخدامها في التسويق والبرمجة والعمل اليومي."
        h1, lede = "المدوّنة", "أدلّة عملية لكتابة برومبتات أفضل واستخدامها في عمل حقيقي."
    else:
        title = f"Blog — {APP}"
        desc  = "Practical guides on writing AI prompts and using them for marketing, coding and everyday work."
        h1, lede = "Blog", "Practical guides to writing better AI prompts and putting them to work."
    cards = "".join(
        f'<a class="post-card" href="{p["slug"]}.html">'
        f'<span class="tag">{p["tag"]}</span><h3>{p["title"]}</h3><p>{p["desc"]}</p></a>'
        for p in posts)
    ld = {"@context": "https://schema.org", "@type": "Blog", "name": f"{APP} Blog",
          "inLanguage": lang, "url": f"{SITE}/{path}".replace("index.html", ""),
          "blogPost": [{"@type": "BlogPosting", "headline": p["title"], "description": p["desc"],
                        "url": f"{SITE}/{'ar/' if rtl else ''}blog/{p['slug']}.html"} for p in posts]}
    html = head(lang, title, desc, path, jsonld=ld)
    html += (f'<section><div class="wrap"><h1>{h1}</h1><p class="muted">{lede}</p>'
             f'<div class="posts" style="margin-top:28px">{cards}</div></div></section>')
    html += footer(lang, "../")
    write(path, html, "weekly", "0.8")


def blog_post(lang, p):
    rtl = lang == "ar"
    path = f"{'ar/' if rtl else ''}blog/{p['slug']}.html"
    up = "../../" if rtl else "../"
    url = f"{SITE}/{path}"
    title = f"{p['title']} — {APP}"
    lds = [ld_article(lang, p["title"], p["desc"], url, TODAY)]
    if p.get("faq"):
        lds.append(ld_faq(p["faq"]))
    html = head(lang, title, p["desc"], path, jsonld=lds, og_type="article")
    meta = (f"{TODAY} · {p['tag']}")
    html += f"""<section><div class="wrap prose">
<article class="post">
  <span class="tag">{p['tag']}</span>
  <h1>{p['title']}</h1>
  <p class="meta">{meta}</p>
  <p><strong>{p['lede']}</strong></p>
  {p['body']}
</article>
</div></section>"""
    if p.get("faq"):
        html += faq_html(p["faq"], "الأسئلة الشائعة" if rtl else "Frequently asked questions")
    back = "← كل المقالات" if rtl else "← All posts"
    html += f'<section><div class="wrap prose"><a href="index.html">{back}</a></div></section>'
    html += footer(lang, "../")
    write(path, html, "monthly", "0.7")


# --------------------------------------------------------------------------
# sitemap / robots / netlify config
# --------------------------------------------------------------------------

def extras():
    urls = ""
    for path, freq, prio in pages:
        loc = f"{SITE}/{path}".replace("/index.html", "/")
        urls += (f"  <url><loc>{loc}</loc><lastmod>{TODAY}</lastmod>"
                 f"<changefreq>{freq}</changefreq><priority>{prio}</priority></url>\n")
    sm = ('<?xml version="1.0" encoding="UTF-8"?>\n'
          '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' + urls + "</urlset>\n")
    open(os.path.join(HERE, "sitemap.xml"), "w", encoding="utf-8").write(sm)
    print("  ✓ sitemap.xml")

    open(os.path.join(HERE, "robots.txt"), "w", encoding="utf-8").write(
        f"User-agent: *\nAllow: /\n\nSitemap: {SITE}/sitemap.xml\n")
    print("  ✓ robots.txt")

    # long-cache the immutable assets, keep html fresh
    open(os.path.join(HERE, "_headers"), "w", encoding="utf-8").write(
        "/assets/*\n  Cache-Control: public, max-age=31536000, immutable\n"
        "/*.html\n  Cache-Control: public, max-age=0, must-revalidate\n"
        "/*\n  X-Content-Type-Options: nosniff\n  Referrer-Policy: strict-origin-when-cross-origin\n")
    print("  ✓ _headers")

    # keep the old GitHub Pages paths working
    open(os.path.join(HERE, "_redirects"), "w", encoding="utf-8").write(
        "/privacy-policy.html   /privacy.html   301\n"
        "/terms-of-use.html     /terms.html     301\n"
        "/ar                    /ar/index.html  301\n")
    print("  ✓ _redirects")


if __name__ == "__main__":
    print("building site …")
    for lang in ("en", "ar"):
        home(lang)
        about(lang)
        legal(lang, "privacy")
        legal(lang, "terms")
        blog_index(lang)
        for p in (POSTS_AR if lang == "ar" else POSTS_EN):
            blog_post(lang, p)
    extras()
    print(f"\n{len(pages)} pages generated → {SITE}")
