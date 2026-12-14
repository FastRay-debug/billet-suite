# Footage Finder changelog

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
