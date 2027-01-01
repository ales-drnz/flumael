#!/usr/bin/env python3
"""Writes tool/store/privacy.html from PRIVACY.md, and privacy.it.html from
PRIVACY.it.md: one page each, with nothing
loaded from elsewhere, to put at the public address the stores ask for."""

import html
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]

PAGE = """<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
:root {{ color-scheme: light dark; --ink: #111; --soft: #55555a; --page: #fff; --card: #f3f3f4; }}
@media (prefers-color-scheme: dark) {{
  :root {{ --ink: #f4f4f5; --soft: #a9a9ae; --page: #111; --card: #1c1c1e; }}
}}
body {{ margin: 0; background: var(--page); color: var(--ink); font: 17px/1.6 system-ui, sans-serif; }}
main {{ max-width: 680px; margin: 0 auto; padding: 56px 24px 72px; }}
h1 {{ font-size: 40px; line-height: 1.1; margin: 0 0 8px; }}
h1 + p {{ color: var(--soft); margin-top: 0; }}
h2 {{ font-size: 22px; margin: 40px 0 8px; }}
ul {{ background: var(--card); border-radius: 24px; margin: 12px 0; padding: 16px 24px 16px 40px; }}
li {{ margin: 8px 0; }}
a {{ color: inherit; }}
</style>
</head>
<body>
<main>
{body}
</main>
</body>
</html>
"""


def inline(text):
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"\[(.+?)\]\(PRIVACY(.*?)\.md\)", r'<a href="privacy\2.html">\1</a>', text)
    return re.sub(r"&lt;(https://[^&]+)&gt;", r'<a href="\1">\1</a>', text)


def body(markdown):
    out = []
    for block in markdown.strip().split("\n\n"):
        if block.startswith("## "):
            out.append(f"<h2>{inline(block[3:])}</h2>")
        elif block.startswith("# "):
            out.append(f"<h1>{inline(block[2:])}</h1>")
        elif block.startswith("- "):
            items = "".join(f"<li>{inline(l[2:])}</li>\n" for l in block.splitlines())
            out.append(f"<ul>\n{items}</ul>")
        else:
            out.append(f"<p>{inline(block)}</p>")
    return "\n".join(out)


for lang, name, title in [
    ("en", "", "Flumael: privacy policy"),
    ("it", ".it", "Flumael: informativa sulla privacy"),
]:
    text = (ROOT / f"PRIVACY{name}.md").read_text()
    page = PAGE.format(lang=lang, title=title, body=body(text))
    (ROOT / f"tool/store/privacy{name}.html").write_text(page)
