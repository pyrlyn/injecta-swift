#!/usr/bin/env python3
"""Regenerate the Injecta benchmark charts with the pyrlyn-charts library.

    python3 Benchmarks/charts/injecta_charts.py [RESULTS.md] [--no-png]

RESULTS.md defaults to the newest Benchmarks/results/<date>.md (written by Benchmarks/measure.sh).
Writes, next to this script:

    resolve-time   median resolve time per benchmark case, one bar per library
    binary-size    stripped size of the size-* executables, one bar per library

Every number is read from the results file; nothing is re-measured or typed by hand. The look comes
from the shared pyrlyn-charts library (https://github.com/pyrlyn/benchcharts, Python standard library
only); install it with `python3 -m pip install -r Benchmarks/charts/requirements.txt`. PNG export
needs Chrome/Chromium, rsvg-convert, resvg or cairosvg; without one only the SVG is written.
"""
import os
import re
import sys

try:
    from pyrlyn_charts import BASE, OURS, Bar, Chart, Group, Panel, fmt_value, save_png
except ImportError:  # pragma: no cover
    sys.exit("pyrlyn-charts is not installed: python3 -m pip install -r Benchmarks/charts/requirements.txt")

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS_DIR = os.path.join(os.path.dirname(HERE), "results")
KICKER = "Injecta \u00b7 benchmarks"
OURS_KEY = "injecta"
LABELS = {"manual": "manual", "injecta": "Injecta", "swift-dependencies": "swift-dependencies",
          "factory": "Factory", "swinject": "Swinject", "resolver": "Resolver", "needle": "Needle",
          "dependencies": "swift-dependencies"}


def newest_results():
    names = sorted(n for n in os.listdir(RESULTS_DIR) if re.fullmatch(r"\d{4}-\d{2}-\d{2}\.md", n))
    if not names:
        sys.exit(f"no results file in {RESULTS_DIR}")
    return os.path.join(RESULTS_DIR, names[-1])


def cells(line):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def tables(text):
    """Map each '## ' section heading to the rows of its first Markdown table (header first)."""
    found, section, rows = {}, None, None
    for line in text.splitlines():
        if line.startswith("## "):
            section, rows = line[3:].strip(), None
        elif line.startswith("|") and section is not None:
            row = cells(line)
            if all(re.fullmatch(r":?-+:?", c) for c in row):
                continue
            if rows is None:
                rows = []
                found.setdefault(section, rows)
            rows.append(row)
    return found


def number(cell):
    """'4.1 ns' -> 4.1, '95,376' -> 95376, 'n/a' or '' -> None."""
    cell = cell.replace(",", "").replace("ns", "").strip()
    if cell in ("", "n/a", "-"):
        return None
    return float(cell)


def section(found, prefix):
    for name, rows in found.items():
        if name.lower().startswith(prefix):
            return name, rows
    sys.exit(f"results file has no section starting with {prefix!r}")


def label(key):
    return LABELS.get(key.lower(), key)


def role(key):
    return OURS if key.lower() == OURS_KEY else BASE


def run_info(text, path):
    head = text.splitlines()[0]
    m = re.search(r"Benchmark run (\S+ \S+ \S+)", head)
    when = m.group(1) if m else os.path.basename(path)
    machine = re.search(r"^- Machine: (.+)$", text, re.M)
    toolchain = re.search(r"Apple Swift version ([\d.]+)", text)
    parts = [f"Run {when}"]
    if machine:
        parts.append(machine.group(1))
    if toolchain:
        parts.append(f"Swift {toolchain.group(1)}")
    parts.append(f"data: Benchmarks/results/{os.path.basename(path)}")
    return " \u00b7 ".join(parts)


def timing_chart(found, info):
    _, rows = section(found, "resolution")
    libs = rows[0][1:]
    items_by_case = [(row[0], [number(c) for c in row[1:]]) for row in rows[1:]]
    chart = Chart("Resolve time per operation", info + " \u00b7 median of 15 runs, release build", columns=2,
                  kicker=KICKER, legend=[(label(k), role(k)) for k in libs],
                  footnote=["One panel per case, linear scale; lower is better. Badge: Injecta relative to manual (\u00d7), or to the first "
                            "other library with a value when manual is n/a.",
                            "n/a: the library has no equivalent operation in its documented API.",
                            "The machine was busy during the run; absolute numbers vary between runs."],
                  aria="Resolve time of Injecta and other Swift DI libraries per benchmark case")
    for case, values in items_by_case:
        bars = [Bar(v, role(k), name=label(k)) for k, v in zip(libs, values)]
        chart.add(Panel(case, "Lower is better", [Group(None, bars)], unit="nanoseconds per operation",
                        bar_h=14))
    return chart


def size_chart(found, info):
    _, rows = section(found, "binary size")
    libs = []
    for row in rows[1:]:
        if row[1] and not row[0].startswith("("):
            libs.append((row[0], number(row[1])))
    kib = lambda v: fmt_value(v, 1)
    bars = [Bar(None if v is None else v / 1024, role(k), name=label(k)) for k, v in libs]
    chart = Chart("Stripped binary size", info + " \u00b7 release build of the size-* executables, stripped",
                  columns=1, kicker=KICKER, legend=[("Injecta", OURS), ("other libraries", BASE)],
                  footnote=["Size of the executable that wires the benchmark graph with each library; lower is better."],
                  aria="Stripped binary size of Injecta and other Swift DI libraries")
    chart.add(Panel("Executable size", "Lower is better", [Group(None, bars)], unit="KiB", fmt=kib, bar_h=22))
    return chart


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    path = args[0] if args else newest_results()
    text = open(path, encoding="utf-8").read()
    found = tables(text)
    info = run_info(text, path)
    for stem, chart in (("resolve-time", timing_chart(found, info)), ("binary-size", size_chart(found, info))):
        svg = os.path.join(HERE, stem + ".svg")
        chart.save(svg)
        if "--no-png" not in argv:
            save_png(svg, os.path.join(HERE, stem + ".png"))
        print("wrote", os.path.relpath(svg))


if __name__ == "__main__":
    main(sys.argv[1:])
