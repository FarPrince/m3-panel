#!/usr/bin/env python3
"""Parses every QML file given (or every one in plasmoids/ and common/) and
reports syntax errors. plasmawindowed only compiles the files a widget loads
at start, so a typo in a file behind a Loader (the phone panel, say) would
otherwise reach the panel unnoticed. Import errors are ignored: this engine
may not have Plasma's modules; plasmawindowed checks those."""
import glob, os, re, sys
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
files = sys.argv[1:] or sorted(f for f in glob.glob(os.path.join(root, "plasmoids/*/contents/**/*.qml"), recursive=True)
                               if "/ui/common/" not in f) + sorted(glob.glob(os.path.join(root, "common/*.qml")))
app = QGuiApplication([])
engine = QQmlEngine()
syntax = re.compile(r"Expected token|Syntax error|Unexpected token|Unterminated|Invalid property assignment|Expected type name")
bad = 0
for f in files:
    c = QQmlComponent(engine, QUrl.fromLocalFile(os.path.abspath(f)), QQmlComponent.PreferSynchronous)
    for e in c.errors():
        if syntax.search(e.description()):
            bad += 1
            print(f"{os.path.relpath(f, root)}:{e.line()}:{e.column()}: {e.description()}")
print(f"qml syntax: {len(files)} files, {bad} errors")
sys.exit(1 if bad else 0)
