import argparse
import json
import re
import sys
from collections import Counter
from html import escape
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
SOURCE = DOCS / "index.html"
CATALOG = DOCS / "Localizable.xcstrings"
MINIMUM_TRANSLATED = 0.8

VOID = {"area", "br", "col", "hr", "img", "input", "link", "meta", "source", "wbr"}
SKIPPED = {"script", "style", "svg"}
PATHS = {"href", "src", "srcset"}
SPOKEN = {"alt", "aria-label", "title"}
META = {"description", "og:title", "og:description"}
LETTER = re.compile(r"[^\W\d_]|€")
ATTRIBUTE = re.compile(r'(\s)([\w:-]+)="([^"]*)"')
TAG = re.compile(r"<(/?)([a-z][a-z0-9]*)[^>]*>")


class Element:
    def __init__(self, tag, attributes, parent, start, inner):
        self.tag = tag
        self.attributes = attributes
        self.parent = parent
        self.start = start
        self.inner = inner
        self.end = inner
        self.children = []
        self.has_text = False


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__(convert_charrefs=False)
        self.text = text
        self.lines = [0]
        for line in text.splitlines(keepends=True):
            self.lines.append(self.lines[-1] + len(line))
        self.root = self.current = Element("", {}, None, 0, 0)
        self.feed(text)
        self.close()

    def position(self):
        line, column = self.getpos()
        return self.lines[line - 1] + column

    def handle_starttag(self, tag, attributes):
        start = self.position()
        inner = start + len(self.get_starttag_text())
        element = Element(tag, dict(attributes), self.current, start, inner)
        self.current.children.append(element)
        if tag not in VOID:
            self.current = element

    def handle_startendtag(self, tag, attributes):
        self.handle_starttag(tag, attributes)
        if tag not in VOID:
            self.current = self.current.parent

    def handle_endtag(self, tag):
        if tag != self.current.tag:
            sys.exit(f"</{tag}> closes <{self.current.tag}> in line {self.getpos()[0]}")
        self.current.end = self.position()
        self.current = self.current.parent

    def handle_data(self, data):
        if LETTER.search(data):
            self.current.has_text = True

    def languages(self):
        links = re.findall(r'<link rel="alternate" hreflang="([^"]+)"', self.text)
        return [language for language in links if language not in ("en", "x-default")]


def tags(text):
    return [closing + name for closing, name in TAG.findall(text)]


def is_nested(text):
    open_tags = []
    for closing, name in TAG.findall(text):
        if name in VOID:
            continue
        if not closing:
            open_tags.append(name)
        elif not open_tags or open_tags.pop() != name:
            return False
    return not open_tags


def key_of(inner):
    return " ".join(TAG.sub(r"<\1\2>", inner).split())


class Localizer:
    def __init__(self, page, language, translations):
        self.page = page
        self.language = language
        self.translations = translations
        self.keys = []
        self.rejected = []

    def translate(self, key):
        self.keys.append(key)
        return self.translations.get(key) or key

    def attribute(self, element, name, value):
        if element.tag == "html" and name == "lang":
            return self.language
        if element.tag == "link" and element.attributes.get("rel") == "canonical":
            return f"{value}{self.language}/" if name == "href" else value
        if name in PATHS and not re.match(r"[a-z]+:|#|/", value):
            return "../" + value.removeprefix("./")
        if element.attributes.get("translate") == "no" or not LETTER.search(value):
            return value
        described = element.attributes.get("name") or element.attributes.get("property")
        if name in SPOKEN or name.startswith("data-text-") or (name == "content" and described in META):
            return escape(self.translate(value))
        return value

    def start_tag(self, element):
        text = self.page.text[element.start:element.inner]
        text = ATTRIBUTE.sub(
            lambda match: f'{match[1]}{match[2]}="{self.attribute(element, match[2], match[3])}"', text
        )
        if element.tag == "a" and "hreflang" in element.attributes:
            text = text.replace(' aria-current="page"', "")
            if element.attributes["hreflang"] == self.language:
                text = f'{text[:-1]} aria-current="page">'
        return text

    def sentence(self, element):
        inner = self.page.text[element.inner:element.end]
        key = key_of(inner)
        if "&" in key:
            sys.exit(f"Write the character instead of the entity: {key}")
        translation = self.translate(key)
        plain = TAG.sub("", translation)
        if Counter(tags(translation)) != Counter(tags(key)) or not is_nested(translation) or re.search("[<>]", plain):
            self.rejected.append(key)
            translation = key
        starts = {}

        def collect(parent):
            for child in parent.children:
                starts.setdefault(child.tag, []).append(self.start_tag(child))
                collect(child)

        collect(element)
        translation = translation.replace("&", "&amp;")
        translation = TAG.sub(lambda tag: tag[0] if tag[1] else starts[tag[2]].pop(0), translation)
        before = inner[: len(inner) - len(inner.lstrip())]
        after = inner[len(inner.rstrip()) :]
        return before + translation + after

    def render(self, element):
        text = self.page.text
        if element.tag in SKIPPED:
            return text[element.inner:element.end]
        if element.has_text and element.attributes.get("translate") != "no":
            return self.sentence(element)
        parts = []
        position = element.inner
        for child in element.children:
            if element.attributes.get("translate") == "no":
                child.attributes["translate"] = "no"
            parts += [text[position:child.start], self.start_tag(child), self.render(child)]
            position = child.end
        return "".join([*parts, text[position:element.end]])

    def document(self):
        root = self.page.root
        root.end = len(self.page.text)
        return self.render(root)


def translations(catalog, language):
    found = {}
    for key, entry in catalog["strings"].items():
        unit = entry.get("localizations", {}).get(language, {}).get("stringUnit", {})
        if unit.get("state") == "translated" and unit.get("value"):
            found[key] = unit["value"]
    return found


def catalog_text(catalog):
    return json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n"


def main():
    parser = argparse.ArgumentParser(description="Write the translated pages of the website from docs/index.html.")
    parser.add_argument("--check", action="store_true", help="only compare, write nothing")
    check = parser.parse_args().check

    source = SOURCE.read_text(encoding="utf-8")
    languages = Page(source).languages()
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))

    english = Localizer(Page(source), "en", {})
    english.document()
    keys = sorted(set(english.keys))

    problems = []
    if set(catalog["strings"]) != set(keys):
        problems.append(CATALOG)
        if not check:
            catalog["strings"] = {key: catalog["strings"].get(key, {}) for key in keys}
            CATALOG.write_text(catalog_text(catalog), encoding="utf-8")

    for language in languages:
        known = translations(catalog, language)
        share = sum(key in known for key in keys) / len(keys)
        if share < MINIMUM_TRANSLATED:
            sys.exit(f"{language} is only {share:.0%} translated, {MINIMUM_TRANSLATED:.0%} are needed to publish it")
        localizer = Localizer(Page(source), language, known)
        text = localizer.document()
        for key in localizer.rejected:
            print(f"{language}: the tags differ from the English text, which stays: {key}")
        target = DOCS / language / "index.html"
        if not target.exists() or target.read_text(encoding="utf-8") != text:
            problems.append(target)
            if not check:
                target.parent.mkdir(exist_ok=True)
                target.write_text(text, encoding="utf-8")

    for path in problems:
        print(f"{path.relative_to(ROOT)} {'is out of date' if check else 'written'}")
    if check and problems:
        sys.exit("Run python3 scripts/website.py")


if __name__ == "__main__":
    main()
