# Footage Finder changelog

## 1.1.4 - 2026-12-14
- Phone scrolling: the page no longer waits on the app for every finger move, no video loads when you just tap/scroll,
  the top bar scrolls away and the filters fold behind ☰ Filters, lighter clip tiles, cheaper date bubble.

## 1.1.3 - 2026-12-14
- ~ (tilde) = full screen; Ctrl+~ (or ⧉) = full screen on your second monitor while the main window keeps working
  (Esc or ~ there closes it; Space and ← → work there too; anamorphic and camera formats play there as well).

## 1.1.2 - 2026-12-14
- Plays every camera format: each file is checked first; FX30 XAVC HS / S-I (10-bit 4:2:2 HEVC/H.264), MTS, MXF, ProRes, AVI
  are converted as they play (on the NVIDIA video chip when there), with a full-length bar and seeking.
- Anamorphic: ↔ button steps 1.33× / 1.5× / 1.6× / 1.8× / 2× / off; automatic for the rest of the folder once you set one clip
  (and for file names with "anamorphic"); blue ANA badge on clips (A = automatic); exports and stills are desqueezed.
- Hover: move the mouse across a clip to scrub through it; ⛶ on the clip opens it full screen.
- Full screen fills the whole screen (F key, Esc to leave); player size slider ⤢ and drag-the-corner resizing.
- 👤 People button always there: everyone named so far, and the faces once the face scan has run.

## 1.1.1 - 2026-12-14
- Phone: player has a ← Back bar that stays on top, the phone's Back button closes the player (and leaves full screen),
  the player scrolls, controls wrap to fit (full-screen button always visible), ✕ Exit full screen button,
  one-finger swipes on the video scroll the page (pinch still zooms).

## 1.1.0 - 2026-12-14 (test build: face scan not run yet)
- Player: starts by itself, full-length bar (works while converting), zoom + pinch, in/out points (I/O), Space/J/L.
- Name people in the player (synced name list), places (GPS + typed, whole folder), 9 flag types (keys 1-9), story boards.
- Remove from library + Removed view, full undo/redo History, mark adult + Hidden view (PIN) + move files to Hidden Footage with undo.
- Export clip / 9:16 with producer tag, grab sharpest still, proxy button, Send to Resolve (timeline with markers), choosable export folder.
- Views: timeline, life calendar (relive a day), map, story boards, duplicates, health & backups. Year/folder on-off chips, hover to play,
  sort by year/person/place/folder/flag/size with headings, date bubble + year rail, memory lane, share packs.
- Separate 🔮 AI search box (what's in the picture), find similar, talk search + subtitles, best part (from the tower's Footage AI scans).
- 📱 Phone access over Tailscale only (private link), PC and phone stay in sync (changes merged), Android app.

## 1.0.0 - 2026-12-14
- First Windows app: the Footage Finder page in its own window (Edge WebView2), per-user installer with
  Clean Up and uninstall built in, FFmpeg included.
- Plays every clip; camera formats are converted on the fly.
- Picks, notes and people names saved to saved.json (not browser storage).
- People filter + "Name people" view; Pets & rides filter; Show in folder; Rebuild; Save for sharing.
- Proxy copies whose original exists are left out of the catalogue (33.7 hours were counted twice).
