# PyInstaller spec: one folder build, no console window
a = Analysis(["footage_finder.py"], datas=[("page.html", "."), ("Footage Finder.html", "."), ("build_finder.py", "."),
             ("read_picks.py", "."), ("hidden folders.txt", ".")], hiddenimports=["webview.platforms.edgechromium", "clr", "numpy", "onnxruntime", "tokenizers", "PIL.Image", "PIL.ImageFilter", "PIL.ImageStat", "ipaddress", "secrets"])
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name="Footage Finder", console=False, icon="../../installer/billet.ico")
coll = COLLECT(exe, a.binaries, a.datas, name="Footage Finder")
