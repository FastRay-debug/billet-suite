# Billet-Test-Silent-Install.py
# Studio script - one click to run a Billet installer SILENTLY, so Muse
# can test it without anyone clicking through pop-ups.
#
# Why this exists: the Studio bridge can INSTALL a script (script_plugin
# install) but cannot execute caller code. So Muse installs this file,
# and Fast clicks it once in Studio:
#   Workspace > Scripts > Utility > Billet-Test-Silent-Install
# It launches Run-Billet-Silent-Install.ps1 detached (Setup.exe /S),
# then prints where the result is. It never touches the Studio project
# or timeline, and it never shows a pop-up.
#
# PRODUCT: 'Pro' runs Billet-MCP-Suite-Setup.exe, 'Editor' runs
# Billet-Editor-Setup.exe. Edit the line below to switch products.
# The result is written to silent-result.json in the product logs
# folder, next to the numbered install-NNN.log for that run.
# ASCII only. Standard library only (os, subprocess).
import os
import subprocess

PRODUCT = 'Pro'  # 'Pro' or 'Editor'

PRODUCTS = {
    'Pro': {
        'runner': os.path.join(os.environ.get('LOCALAPPDATA', ''),
                               'Billet Audio Works', 'Billet Pro',
                               'Run-Billet-Silent-Install.ps1'),
        'logs': os.path.join(os.environ.get('LOCALAPPDATA', ''),
                             'Billet Audio Works', 'Billet Pro', 'logs'),
    },
    'Editor': {
        'runner': os.path.join(os.environ.get('LOCALAPPDATA', ''),
                               'Billet Audio Works', 'Editor',
                               'Run-Billet-Silent-Install.ps1'),
        'logs': os.path.join(os.environ.get('LOCALAPPDATA', ''),
                             'Billet Audio Works', 'Editor', 'logs'),
    },
}


def main():
    info = PRODUCTS[PRODUCT]
    runner = info['runner']
    logs = info['logs']
    if not os.path.isfile(runner):
        print('Billet silent test: runner not found: ' + runner)
        print('Install Billet MCP Suite / Billet Quick Editor first (the runner ships '
              'in the installer), then click this script again.')
        return
    ps = os.path.join(os.environ.get('SystemRoot', r'C:\Windows'),
                      'System32', 'WindowsPowerShell', 'v1.0',
                      'powershell.exe')
    cmd = [ps, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
           runner, '-Product', PRODUCT]
    print('Billet silent test: launching ' + ' '.join(cmd))
    subprocess.Popen(cmd, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL)
    print('Billet silent test started for ' + PRODUCT + ' (Setup.exe /S).')
    print('Result will be in: ' + os.path.join(logs, 'silent-result.json'))
    print('Install log will be in: ' + logs + ' (install-latest.txt '
          'names the numbered install-NNN.log).')


main()
