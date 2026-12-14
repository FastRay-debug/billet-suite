# Builds "Footage Finder vX.apk" for Android (a WebView app that opens Footage Finder on the tower over Tailscale)
# with the tower's Java 17 + Android SDK (already installed by the Umi and Kyo build), signs it with its own release
# key (password made here, never shown), then checks it the way a phone would. Writes apk_check.txt.
import glob, hashlib, json, os, re, shutil, subprocess, sys, zipfile
HERE = os.path.dirname(os.path.abspath(__file__))
VERSION_CODE, VERSION_NAME = 1, "1.0"
SDK = os.path.expandvars(r"%LOCALAPPDATA%\Android\Sdk"); JDK = os.path.expanduser(r"~\Tools\jdk17")
BT = os.path.join(SDK, "build-tools", "35.0.0"); JAR = os.path.join(SDK, "platforms", "android-35", "android.jar")
KEYDIR = os.path.expandvars(r"%APPDATA%\Billet Audio Works\keystores"); KS = os.path.join(KEYDIR, "footage_finder_release.keystore"); PW = os.path.join(KEYDIR, "footage_finder_release.pass")
OUT = os.path.join(HERE, f"Footage Finder v{VERSION_NAME}.apk"); B = os.path.join(HERE, "build"); CHECK = os.path.join(HERE, "apk_check.txt")
lines = []
def note(m): print(m, flush=True); lines.append(m)
def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode: raise SystemExit(f"FAILED: {os.path.basename(cmd[0])}: {(r.stdout + r.stderr)[-800:]}")
    return r.stdout + r.stderr
def main():
    for p in (os.path.join(JDK, "bin", "javac.exe"), JAR, os.path.join(BT, "aapt2.exe"), os.path.join(BT, "d8.bat"), os.path.join(BT, "apksigner.bat")):
        if not os.path.exists(p): raise SystemExit("FAILED: missing " + p)
    env = dict(os.environ, JAVA_HOME=JDK, PATH=os.path.join(JDK, "bin") + os.pathsep + os.environ["PATH"])
    shutil.rmtree(B, ignore_errors=True); os.makedirs(os.path.join(B, "classes")); os.makedirs(os.path.join(B, "gen"))
    # release key (once)
    os.makedirs(KEYDIR, exist_ok=True)
    if not os.path.exists(KS):
        import secrets; open(PW, "w").write(secrets.token_hex(24))
        run([os.path.join(JDK, "bin", "keytool.exe"), "-genkeypair", "-keystore", KS, "-storetype", "PKCS12", "-storepass:file", PW, "-keypass:file", PW,
             "-alias", "footagefinder", "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000", "-dname", "CN=Billet Audio Works,O=Billet Audio Works,C=US"], env=env)
        note("made the Footage Finder release key (kept in %APPDATA%\\Billet Audio Works\\keystores - back this folder up)")
    # resources + manifest
    run([os.path.join(BT, "aapt2.exe"), "compile", "--dir", os.path.join(HERE, "res"), "-o", os.path.join(B, "res.zip")])
    run([os.path.join(BT, "aapt2.exe"), "link", "-I", JAR, "--manifest", os.path.join(HERE, "AndroidManifest.xml"), "-o", os.path.join(B, "base.apk"),
         "--java", os.path.join(B, "gen"), "--min-sdk-version", "24", "--target-sdk-version", "35", "--version-code", str(VERSION_CODE),
         "--version-name", VERSION_NAME, "-A", os.path.join(HERE, "assets"), os.path.join(B, "res.zip")])
    srcs = glob.glob(os.path.join(HERE, "src", "**", "*.java"), recursive=True) + glob.glob(os.path.join(B, "gen", "**", "*.java"), recursive=True)
    run([os.path.join(JDK, "bin", "javac.exe"), "-source", "8", "-target", "8", "-bootclasspath", JAR, "-nowarn", "-d", os.path.join(B, "classes")] + srcs, env=env)
    cls = glob.glob(os.path.join(B, "classes", "**", "*.class"), recursive=True)
    run([os.path.join(BT, "d8.bat"), "--release", "--min-api", "24", "--lib", JAR, "--output", B] + cls, env=env, shell=False)
    with zipfile.ZipFile(os.path.join(B, "base.apk"), "a") as z: z.write(os.path.join(B, "classes.dex"), "classes.dex")
    run([os.path.join(BT, "zipalign.exe"), "-p", "-f", "4", os.path.join(B, "base.apk"), os.path.join(B, "aligned.apk")])
    run([os.path.join(BT, "apksigner.bat"), "sign", "--ks", KS, "--ks-pass", "file:" + PW, "--ks-key-alias", "footagefinder",
         "--out", OUT, os.path.join(B, "aligned.apk")], env=env)
    # ---- checks, like a phone would ----
    bad = []
    badging = run([os.path.join(BT, "aapt2.exe"), "dump", "badging", OUT])
    pkg = re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging)
    note(f"aapt2: package {pkg and pkg.group(1)} v{pkg and pkg.group(3)} ({pkg and pkg.group(2)}); " + " ".join(re.findall(r"(minSdkVersion:'\d+'|targetSdkVersion:'\d+')", badging)))
    if "application-debuggable" in badging: bad.append("debuggable")
    note("native code: none (pure Java app – installs on every phone ABI, 32 and 64-bit)" if "native-code" not in badging else re.search(r"native-code:.*", badging).group(0))
    ver = run([os.path.join(BT, "apksigner.bat"), "verify", "--verbose", "--print-certs", OUT], env=env)
    v2 = "Verified using v2 scheme (APK Signature Scheme v2): true" in ver; dn = re.search(r"certificate DN: (.*)", ver)
    note(f"apksigner: v2 {v2}; signer {dn and dn.group(1)}")
    if not v2: bad.append("no v2 signature")
    if dn and "Android Debug" in dn.group(1): bad.append("debug key")
    with zipfile.ZipFile(OUT) as z: t = z.testzip()
    size = os.path.getsize(OUT); note(f"zip test: {'OK' if t is None else 'BROKEN ' + t}; size {size / 1e6:.2f} MB; sha256 {hashlib.sha256(open(OUT, 'rb').read()).hexdigest()}")
    if t is not None: bad.append("zip broken")
    adb = os.path.join(SDK, "platform-tools", "adb.exe")
    devs = [l.split()[0] for l in run([adb, "devices"]).splitlines()[1:] if l.strip().endswith("device")] if os.path.exists(adb) else []
    if devs:
        run([adb, "install", "-r", OUT]); run([adb, "shell", "am", "start", "-n", "com.billetaudioworks.footagefinder/.MainActivity"])
        import time; time.sleep(10); pid = subprocess.run([adb, "shell", "pidof", "com.billetaudioworks.footagefinder"], capture_output=True, text=True).stdout.strip()
        note(f"phone test on {devs[0]}: {'running (pid ' + pid + ')' if pid else 'NOT running'}")
        if not pid: bad.append("crashed on phone")
    else: note("phone test: no phone plugged in over USB (adb), so no install test on a real device")
    note("RESULT: " + ("PASS" if not bad else "FAIL - " + ", ".join(bad)))
if __name__ == "__main__":
    try: main()
    except SystemExit as e: note(str(e))
    except Exception as e: note("FAILED: " + repr(e))
    open(CHECK, "w", encoding="utf-8").write("\n".join(lines) + "\n")
