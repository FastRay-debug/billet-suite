# Virtual display driver - Billet MCP Suite

## Why this exists

Billet MCP Suite Remote Control takes screenshots of the tower's screen.
When the user's monitor is off (or there is no monitor at all), Windows
has no active display, so there is nothing to capture - screenshots go
black, and Muse cannot see or click anything. A virtual display driver
gives Windows a display that is always there, monitor on or off.

Fast's tower already has one installed (he forgot which one), which is
why his monitor-off screenshots kept working. This folder packages the
same thing for every user, as an OPTIONAL installer component.

## How to confirm which driver Fast's tower has

On the tower, run (admin PowerShell):

```powershell
Get-PnpDevice -Class Display | Format-Table Status, FriendlyName, InstanceId -Auto
Get-PnpDevice -PresentOnly -Class Monitor | Format-Table Status, FriendlyName -Auto
pnputil /enum-drivers
Test-Path C:\VirtualDisplayDriver\vdd_settings.xml
Test-Path C:\IddSampleDriver\option.txt
```

Or open Device Manager > Display adapters and look for the name:

| Device Manager name | What it is |
|---|---|
| Virtual Display Driver / VDD by MTT | VirtualDrivers Virtual Display Driver (the recommended default) |
| IddSampleDriver | ge9 / roshkins IddSampleDriver |
| Parsec Virtual Display | Parsec VDD |
| USB Mobile Monitor Virtual Display | Amyuni USBMMIdd |
| NVIDIA / AMD / Intel only | No virtual display driver - the tower has a real GPU only |

Also check: `C:\VirtualDisplayDriver\` (VDD settings live there),
`C:\IddSampleDriver\` (ge9 option.txt lives there).

## The free options, compared

All of these are free. No paid driver is the default, ever.

| Option | Free / license | Win 10 / 11 | Signing | Install difficulty | Resolution | Stability, monitor off | Uninstall |
|---|---|---|---|---|---|---|---|
| **VirtualDrivers Virtual Display Driver (DEFAULT)** | Free, MIT, open source | Win 10 + 11, x64 + ARM64 | SignPath-signed (not WHQL). No test-signing on x64. ARM64 Win11 24H2+ may need test signing. | Medium: download driver-only ZIP, pnputil + create Root\MttVDD device (this script does it). Control app has a one-click Install. | 640x480 to 8K, up to 500 Hz, HDR Win11 23H2+, custom EDID | Always-on display, survives monitor off. Known: can conflict with major GPU driver updates - uninstall before updating GPU drivers, reinstall after. | Clean: remove device + pnputil /delete-driver (this script + uninstaller). |
| ge9 IddSampleDriver (roshkins fork) | Free, MIT / CC0 | Win 10 + 11 | Test certificate - needs test-signing mode (`bcdedit /set testsigning on`) + reboot. Secure Boot can block it. | Hard: cert install + Device Manager legacy hardware. | Limited modes, set in option.txt | Always-on, but old sample code, no longer maintained. | Device Manager uninstall. |
| Amyuni USBMMIdd v2 | Free (proprietary freeware, read License.txt) | Win 10 + 11 | WHQL / Microsoft-signed (Amyuni Technologies Inc.) - installs cleanly. | Easy: `deviceinstaller64 install usbmmidd.inf usbmmidd`, then `enableidd 1` (up to 4 displays). | 1920x1080 default, custom via registry/instructions | Always-on. Needs a service / Run key to re-enable after reboot. | `deviceinstaller64 stop/remove`, or Device Manager. |
| Parsec VDD (parsec-vdd / ParsecVDisplay) | Free driver; multi-display in the Parsec app is Teams / Warp (paid) | Win 10 + 11 | Signed | Easy with the Parsec app (free users get Fallback to Virtual Display: one display when none detected). Standalone parsec-vdd needs its tray app. | Up to 4K, 240 Hz | Tied to Parsec sessions by design; as a standalone it works, but it is built for game streaming, not always-on remote control. | Remove device + driver. |
| Sunshine ZakoDisplay / Apollo SudoVDA | Free, open source (Sunshine GPL, SudoVDA project cert) | Win 10 / 11 x64 | Test certificate (ZakoDisplay) / project certificate (SudoVDA) - not cleanly signed. | Hard: tied to a Sunshine/Apollo stream session; display is created when a stream starts and removed when it ends. | Client resolution / FPS / HDR, follows the stream | Wrong shape for Billet: the display disappears when the stream ends, so Remote Control would lose its screen between sessions. | Remove device + driver + cert. |
| Windows built-in | Free (built in) | - | - | - | - | **Does not exist.** The old "Try to connect anyway on VGA" phantom monitor was removed after Windows 10 version 1607. There is no built-in virtual monitor on Win 10/11. | - |
| HDMI / DisplayPort dummy plug (hardware fallback) | $4-7 one-off, no software | Any Windows, any driver | No driver at all | Easiest: plug it into a spare GPU port. | Fixed by the plug (common: 4K @ 60, or 1920x1080 @ 60/120). | Most reliable of all: works before Windows boots (BIOS/POST visible), survives Windows + GPU driver updates, no signing, no maintenance. | Unplug it. |

## Recommendation

**Default in the installer: VirtualDrivers Virtual Display Driver.**
It is the most general and easy free option that fits Billet: free,
open source, properly signed for x64 without test-signing mode,
Win 10 + 11, x64 + ARM64, custom resolutions up to 8K, always-on
(does not vanish when a stream ends), and clean uninstall.

**Fallbacks, in order, if VDD does not work on a machine:**
1. Amyuni USBMMIdd - if VDD fails (e.g. ARM64 test-signing wall):
   WHQL-signed, simplest install, 1080p is enough for Remote
   Control screenshots. Download: https://www.amyuni.com/downloads/usbmmidd_v2.zip
2. HDMI / DisplayPort dummy plug - if the user wants zero software
   maintenance, or needs BIOS/POST access, or Windows updates keep
   breaking the driver: about $4-7, search "HDMI dummy plug 4K"
   or "DisplayPort dummy plug". Uses a real GPU port.
3. ge9 IddSampleDriver - last resort only: test-signing mode is a
   security downgrade and the code is unmaintained.
   https://github.com/ge9/IddSampleDriver/releases

Do NOT use Parsec VDD or Sunshine/Apollo drivers as the Billet
default: they are built for game streaming sessions, and their
multi-display / session-tied behaviour is the wrong shape for an
always-on Remote Control screen.

## Install (what the installer does)

Installer component: "Virtual display driver - keep a screen alive
when the monitor is off (free, Virtual Display Driver)". OFF by
default - it is a driver, it needs admin, and the user should choose
it knowingly. Ticking it runs Install-Billet-Virtual-Display.ps1:

1. Checks admin + whether any virtual display driver is already
   there (VDD, ge9, Parsec, USBMMIdd) - if one is, it stops, already
   installed, never installs over a working driver.
2. Downloads the latest driver-only ZIP from the official GitHub
   Releases API. No driver binary is bundled in Billet.
3. Verifies the MttVDD.cat Authenticode signature (Valid, signer
   SignPath) and logs the ZIP SHA-256. Bad signature = nothing
   installed.
4. Stages to C:\VirtualDisplayDriver, writes a default
   vdd_settings.xml only if none exists (1 display, 1920x1080 @ 60).
5. pnputil /add-driver, imports the SignPath cert into
   TrustedPublisher if Windows refuses it as untrusted, then creates
   the Root\MttVDD device (vdd_device.exe, compiled on the spot with
   in-box csc.exe; devcon fallback; Device Manager manual steps as
   the last fallback).
6. Verifies the device reports OK and a monitor is listed.
   Exit 0 only when verified. Any failure is a WARNING in the
   installer (Retry / Continue / Abort) - it never fails the whole
   install. Offline? The official download link goes in
   manual-downloads.txt.

One-click fix later: tray > "Install virtual display driver", or
gateway tool `virtual_display_fix`. Status: gateway tool
`virtual_display_status`, or tray status window line
"Virtual display: ...".

## Uninstall

Billet MCP Suite uninstaller > "Virtual display driver" section, or
run Uninstall-Billet-Virtual-Display.ps1 (admin). Removes the device
node + driver package. Your real monitor, GPU driver and projects
are never touched. The SignPath cert is left in TrustedPublisher on
purpose (removing it can break other SignPath-signed software).

## Gotchas

- Uninstall VDD before a major GPU / chipset driver update, then
  reinstall it - the project's own advice.
- If the physical monitor goes black after a VDD update: Safe Mode,
  remove Virtual Display Driver under Display adapters, restart.
- ARM64 Windows 11 24H2+ may need test signing for VDD - if the
  installer hits that, it says so plainly; use USBMMIdd or a dummy
  plug on that machine instead.
- A reboot is not normally needed, but if the device reports an
  error after install, reboot once and re-run the installer script.

## Pinned release (verified 2026-12-10)

The installer pins **26.12.3** ("Virtual Display Driver IddCx 1.11
Update", published 2026-12-03, not a pre-release) and verifies the
download SHA-256 before installing. Upstream publishes no hash file,
so these were computed from the official release assets:

- x64: `VirtualDisplayDriver-x64.Driver.Only.zip` (189,381 bytes)
  SHA-256 `9238068C6288E05445381E7BFB111D71E1A554D44F5F9293D5156D181C83C066`
- ARM64: `VirtualDisplayDriver-ARM64.Driver.Only.zip`
  SHA-256 `7CAB01391C58219FD37D04D01114A1F9B55241C321B3B0B074FFBAA3868C2274`

Never build against the older 25.7.23.

## Official links (also in manual-downloads.txt)

- Virtual Display Driver (default): https://github.com/VirtualDrivers/Virtual-Display-Driver/releases
- WinGet (Control app only - does NOT install the driver): `winget install --id=VirtualDrivers.Virtual-Display-Driver -e`
- USBMMIdd (fallback 1): https://www.amyuni.com/downloads/usbmmidd_v2.zip
- ge9 IddSampleDriver (last resort): https://github.com/ge9/IddSampleDriver/releases
- Microsoft IddSample (the sample all of these derive from): https://learn.microsoft.com/en-us/samples/microsoft/windows-driver-samples/indirect-display-driver-sample
