# Footage Finder 1.0.0 (Windows) - Billet Audio Works

Search every clip on your drives with pictures, play any camera format, tag people and pets, and pick clips for
your books and films. Everything runs on your own PC: nothing is uploaded.

## Install
1. Unzip, run **Footage-Finder-Setup.exe** (no admin needed). Setup first cleans up leftovers from earlier installs.
2. Open **Footage Finder** from the Start Menu or desktop.
3. It reads the scan folder `E:\Rap Tyght\Book Footage Scan` (change it with "Choose the scan folder" if the
   catalogue isn't found there).

## What it does
- Search names, folders, years, notes, people and pets; filter by drive, folder, length, year.
- Plays any clip. Camera formats a browser can't play (.MTS, .MXF, .AVI, ProRes .MOV) are converted as they play
  by the bundled FFmpeg.
- **Show in folder** opens Explorer on the clip. **Copy path** for DaVinci Resolve.
- **Picks, notes and people names** are saved to a real file:
  `%APPDATA%\Billet Audio Works\Footage Finder\saved.json`
- **👤 Name people**: name each face group once; every clip with that person is tagged.
  **Pets & rides**: dogs, cats, birds, horses, motorcycles, bikes, skateboards, cars, trucks, boats, planes.
  (Faces and pets come from the Footage Faces scan on the tower.)
- **⟳ Rebuild** re-reads the scan, leaves out proxy copies whose original exists, and hides the folders listed in
  `%APPDATA%\Billet Audio Works\Footage Finder\hidden folders.txt`.
- **Save for sharing** writes `my_picks.js` into the scan folder so a zipped copy shows your picks, notes and names.

## Remove
- **Clean Up Footage Finder** (Start Menu): removes the app and every leftover, keeps your saved picks.
- **Uninstall Footage Finder** (Start Menu or Settings > Apps): asks whether to delete your saved picks too.
Your footage and the scan folder are never touched.

## Privacy
The app's server listens on 127.0.0.1 only and will only play files that are in your catalogue.
