BILLET SUITE ON A MAC - TEST KIT

What works on a Mac in this kit
  - The Billet Suite browser app: Control, Quick Editor (edit plans), Bridge board.
  - The bridge and the gateway's core, as tested by the self-test.

What is NOT in this kit yet
  - Remote Control (clicking and screenshots) for Mac.
  - A Mac installer. This kit runs from its folder and installs nothing.
  - Video rendering. The Quick Editor builds an edit plan, not a finished video.

You need Python 3.9 or newer. Most Macs with Xcode tools have it. If not:
https://www.python.org/downloads/

STEP 1 - TEST IT
  Double-click:  mac/Billet Self-Test.command
  The first time, macOS may say it "cannot be opened because it is from an
  unidentified developer". If so: right-click the file, choose Open, then Open.
  It runs for a few minutes and saves this file to the Desktop:
      billet-selftest-report.txt
  Send that file to Fast.

STEP 2 - LOOK AT IT
  Double-click:  mac/Start Billet Suite.command
  Your browser opens http://127.0.0.1:8010
  Move the mouse around: the light follows it. Try the three screens.
  Tell Fast how it looks and whether anything is slow or broken.
  Close the Terminal window to stop it.

If double-click will not work at all, open Terminal, drag the kit folder in
after typing "cd " and press Return, then type:
      sh "mac/Billet Self-Test.command"

Nothing in this kit changes settings, installs software or sends anything
off the Mac.
