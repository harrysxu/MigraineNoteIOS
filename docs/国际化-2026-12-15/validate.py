"""Validate the four-language resources. Only --generate updates app resources."""
import argparse
import csv
import json
import plistlib
from html.parser import HTMLParser
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BASE = ROOT / "DerivedData" / "InternationalizationPlan"
LANGS = ("zh-Hans", "en", "zh-Hant", "ja")


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def read_table(name, columns):
    with (HERE / name).open(encoding="utf-8", newline="") as handle:
        table = csv.DictReader(handle, delimiter="\t")
        require(table.fieldnames == columns, name + " column names")
        rows = list(table)
    keys = set()
    for row in rows:
        require(None not in row and all(v and v == v.strip() for v in row.values()), row)
        key = row[columns[0]]
        require(key not in keys, "duplicate " + key)
        keys.add(key)
    return rows


def verify_terms(terms):
    token = re.compile(r"%%|%lld|%@")
    keys = {r["key"] for r in terms}
    required = {"app.name", "home.start", "record.save", "sample.badge", "report.attacks",
                "report.days", "report.medicationDays", "report.intensity", "premium.restore",
                "premium.buyMonth", "premium.buyYear", "premium.buyOnce", "symptom.neckStiffness"}
    require(required <= keys, sorted(required - keys))
    permissions = {"info.NSLocationWhenInUseUsageDescription", "info.NSHealthShareUsageDescription",
                   "info.NSHealthUpdateUsageDescription"}
    require({k for k in keys if k.startswith("info.NS")} == permissions, "permission keys")
    formats = {"a11y.score": ["%lld"], "a11y.remove": ["%@"], "premium.buyMonth": ["%@"],
               "premium.buyYear": ["%@"], "premium.buyOnce": ["%@"], "record.symptomsCount": ["%lld"],
               "record.triggersCount": ["%lld"], "record.medicationsCount": ["%lld"],
               "record.interventionsCount": ["%lld"], "headmap.selectedCount": ["%lld"],
               "headmap.remove": ["%@"], "home.durationMinutes": ["%lld"],
               "home.daysSinceAttack": ["%lld"]}
    require(formats.keys() <= keys, "missing parameterized terms")
    for row in terms:
        for language in LANGS:
            value = row[language]
            require("%" not in token.sub("", value), row["key"])
            require(token.findall(value) == formats.get(row["key"], token.findall(row["zh-Hans"])), (row["key"], language))
        require(not re.search(r"[\u4e00-\u9fff]", row["en"]), row["key"])
    print("Terms", len(keys), "values", len(keys)*len(LANGS),
          "parameterized", sum("%" in row["zh-Hans"] for row in terms))


def verify_store():
    limits = dict(name=30, subtitle=30, keywords=100, promo=170, monthly=30, annual=30,
                  lifetime=30, benefits=45)
    rows = read_table("store.tsv", ["locale", *limits])
    require({r["locale"] for r in rows} == {"en-US", "zh-Hans", "zh-Hant", "ja"}, "store locales")
    for row in rows:
        for key, limit in limits.items():
            size = len(row[key].encode("utf-8")) if key == "keywords" else len(row[key])
            require(size <= limit, (row["locale"], key, size, limit))
        print("Store", row["locale"], "title/subtitle/keyword bytes/promo/benefits",
              len(row["name"]), len(row["subtitle"]), len(row["keywords"].encode("utf-8")),
              len(row["promo"]), len(row["benefits"]))


def inventory(terms, run, export, strict=False):
    xml = export / "en.xcloc/Localized Contents/en.xliff"
    if not xml.is_file():
        raise FileNotFoundError("Run xcodebuild -exportLocalizations first: " + str(xml))
    values = set()
    rows = []
    for f in ET.parse(xml).getroot().findall("{*}file"):
        require(f.get("source-language") == "zh-Hans" and f.get("target-language") == "en", f.attrib)
        units = f.findall(".//{*}trans-unit")
        sources = [u.findtext("{*}source", "") for u in units]
        print(f.get("original"), len(units), "Han", sum(bool(re.search(r"[\u4e00-\u9fff]", s)) for s in sources),
              "percent", sum("%" in s for s in sources), "empty", sources.count(""),
              "target", sum(bool(u.findtext("{*}target")) for u in units))
        for u, source in zip(units, sources):
            if strict and not u.findtext("{*}target") and re.search(r"[\u4e00-\u9fff]", source):
                require(False, f"Untranslated Chinese XLIFF source {source}")
            values.add(source)
            matches = [t["key"] for t in terms if t["zh-Hans"] == source]
            rows.append([f.get("original"), u.get("id"), source, " / ".join(matches)])
    require(rows, "no XLIFF units")
    with (run / "inventory.tsv").open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle, delimiter="\t")
        writer.writerow(["table", "id", "source", "candidate_context_only"])
        writer.writerows(rows)
    print("Source units", len(rows), "exact source matches", sum(bool(r[3]) for r in rows))
    print("Missing exact sources", [s for s in ("快速开始", "快速结束", "保存记录", "颈部僵硬", "年度订阅", "平均疼痛强度") if s not in values])


def make_catalog(terms):
    catalog = {"sourceLanguage": "zh-Hans", "strings": {}, "version": "1.0"}
    for row in terms:
        catalog["strings"][row["key"]] = {
            "extractionState": "manual", "comment": row["context"],
            "localizations": {lang: {"stringUnit": {"state": "translated", "value": row[lang]}}
                              for lang in LANGS}}
    return catalog


def check_resources(terms, generate):
    app = ROOT / "migraine_note/migraine_note"
    catalog = app / "Localizable.xcstrings"
    strings = make_catalog([r for r in terms if not r["key"].startswith("info.")])
    if generate:
        catalog.write_text(json.dumps(strings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    require(json.loads(catalog.read_text(encoding="utf-8")) == strings, "Catalog differs. Run --generate")
    for lang in LANGS:
        info = app / (lang + ".lproj") / "InfoPlist.strings"
        values = {("CFBundleDisplayName" if r["key"] == "app.name" else r["key"][5:]): r[lang]
                  for r in terms if r["key"].startswith("info.") or r["key"] == "app.name"}
        if generate:
            info.write_text("".join(f'"{key}" = {json.dumps(value, ensure_ascii=False)};\n'
                                    for key, value in values.items()), encoding="utf-8")
        actual = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", info]))
        require(actual == values, f"Incorrect permissions or display name in {lang}")
    print("App Catalog", len(strings["strings"]), "and 4 InfoPlist tables verified")


class PageLinks(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.path = path
        self.alternates = set()
        self.lang = None
        self.active = []
        self.links = set()

    def handle_starttag(self, tag, attrs):
        attr = dict(attrs)
        if tag == "html":
            self.lang = attr.get("lang")
        if tag not in ("a", "link"):
            return
        href = attr.get("href", "")
        require(href, self.path)
        if href.startswith(("https://", "mailto:")):
            self.links.add(href)
            return
        resolved = (self.path.parent / href).resolve()
        require(resolved.is_relative_to(ROOT / "pages") and resolved.is_file(), (self.path, href))
        if "hreflang" in attr:
            code = attr["hreflang"]
            folder = ROOT / "pages" / ("" if code == "zh-Hans" else code)
            require(resolved == folder / self.path.name, (code, href))
            self.alternates.add(code)
            if attr.get("aria-current") == "page":
                self.active.append(code)


def check_pages():
    for language in LANGS:
        base = ROOT / "pages" / ("" if language == "zh-Hans" else language)
        for name in ("index", "support", "privacy-policy", "terms-of-service"):
            page = PageLinks(base / (name + ".html"))
            page.feed(page.path.read_text(encoding="utf-8"))
            page.close()
            require(page.lang == language and page.active == [language], page.path)
            require(page.alternates == set(LANGS), page.path)
            if name == "terms-of-service":
                require("https://www.apple.com/legal/internet-services/itunes/dev/stdeula/" in page.links, page.path)
            if name != "index":
                require(any(link.startswith("mailto:") for link in page.links), page.path)
    print("16 local pages: navigation, language, contact and EULA targets verified offline")


def verify_app(path, terms):
    info = plistlib.loads((path / "Info.plist").read_bytes())
    require(info["CFBundleDevelopmentRegion"] == "zh-Hans", "development language")
    require(info["CFBundleIdentifier"] == "com.xxl.migraine-note", "bundle ID")
    require(set(info["CFBundleLocalizations"]) == set(LANGS), "language declaration")
    require({d.stem for d in path.glob("*.lproj")} == set(LANGS), "language folders")
    export = json.loads((ROOT / "migraine_note/migraine_note/Export.xcstrings").read_text())
    for lang in LANGS:
        expected = {
            "Localizable": {r["key"]: r[lang] for r in terms if not r["key"].startswith("info.")},
            "InfoPlist": {("CFBundleDisplayName" if r["key"] == "app.name" else r["key"][5:]): r[lang]
                          for r in terms if r["key"].startswith("info.") or r["key"] == "app.name"},
            "Export": {k: v["localizations"][lang]["stringUnit"]["value"] for k, v in export["strings"].items()}
        }
        for table, values in expected.items():
            compiled = path / f"{lang}.lproj" / f"{table}.strings"
            actual = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", compiled]))
            require(actual == values, (lang, table, "compiled values differ", actual.keys() ^ values.keys()))
        print("Bundle", lang, {k: len(v) for k, v in expected.items()})
    print("Build", info["CFBundleShortVersionString"], info["CFBundleVersion"], "minimum", info["MinimumOSVersion"])


def build(terms, run):
    catalog = make_catalog(terms)
    source = run / "Preview.xcstrings"
    source.write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    subprocess.run(["xcrun", "xcstringstool", "compile", source, "--output-directory", run],
                   cwd=ROOT, check=True)
    models = ROOT / "migraine_note/migraine_note/Models"
    names = "AttackRecord HealthEvent Medication MedicationLog PainLocation Symptom Trigger WeatherSnapshot ReportSummary SampleReport".split()
    cache = run / "Modules"
    cache.mkdir(exist_ok=True)
    exe = run / "check"
    subprocess.run(["xcrun", "swiftc", "-swift-version", "5", "-j", "2", "-module-cache-path", cache,
                    *[models / (name + ".swift") for name in names],
                    ROOT / "migraine_note/migraine_note/Localization/DoseText.swift",
                    ROOT / "migraine_note/migraine_note/Localization/AppLanguage.swift",
                    HERE / "Probe.swift", "-o", exe],
                   cwd=ROOT, check=True)
    subprocess.run([exe, run, HERE / "terms.tsv"], cwd=ROOT, check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--sheets-only", action="store_true", help="Check TSV files without Xcode")
    mode.add_argument("--refresh", action="store_true", help="Re-export in a fresh project-local directory")
    parser.add_argument("--generate", action="store_true", help="Write the app Catalog and InfoPlist tables from terms.tsv")
    parser.add_argument("--app", type=Path, help="Check actual compiled .app resources and identity")
    args = parser.parse_args()
    terms = read_table("terms.tsv", ["key", *LANGS, "context"])
    verify_terms(terms)
    verify_store()
    check_resources(terms, args.generate)
    check_pages()
    if args.app:
        verify_app(args.app, terms)
    if args.sheets_only or (args.generate and not args.refresh):
        raise SystemExit(0)
    BASE.mkdir(exist_ok=True, parents=True)
    folder = Path(tempfile.mkdtemp(prefix="probe-", dir=BASE))
    print("Output", folder, flush=True)
    export = BASE / "Export"
    if args.refresh or not (export / "en.xcloc/Localized Contents/en.xliff").is_file():
        export = folder / "Export"
        # Xcode may merge extracted strings into the source catalog during export.
        # Run on a copy so the checked-in tables remain identical on consecutive runs.
        project = folder / "migraine_note"
        shutil.copytree(ROOT / "migraine_note", project,
                        ignore=shutil.ignore_patterns("xcuserdata", "DerivedData", ".DS_Store"))
        log = folder / "export.log"
        print("Xcode export log", log, flush=True)
        with log.open("w", encoding="utf-8") as stream:
            subprocess.run(["xcodebuild", "-exportLocalizations", "-localizationPath", export,
                            "-project", project / "migraine_note.xcodeproj", "-scheme", "migraine_note",
                            "-derivedDataPath", folder / "Build", "-jobs", "2", "-exportLanguage", "en",
                            "CODE_SIGNING_ALLOWED=NO"], cwd=ROOT, check=True, stdout=stream,
                           stderr=subprocess.STDOUT)
    print("XLIFF source", export, flush=True)
    inventory(terms, folder, export, strict=args.refresh)
    build(terms, folder)
