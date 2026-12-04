# Audio (recitation)

## Decision (D1)

Muslimn **hosts no audio**. Every ayah is one mp3 on EveryAyah (`https://everyayah.com/data/<folder>/SSSAAA.mp3`).
The app streams it, or downloads it straight to the person's own device (`<support>/audio/<reciter>/`), and the
player credits the reciter and EveryAyah.com. Why: the audio sources have no stated terms for redistribution
(`docs/data-licenses.md`), the reciters keep their rights, and "the app fetches from upstream on the user's
behalf" needs no permission. Quran Foundation audio stays out (no redistribution, one-week cache limit).

If EveryAyah's owner ever answers the open question (docs/data-licenses.md item 2) we can pack audio ourselves.

## Catalog (D2)

`app/lib/src/audio/reciters.dart`: 15 Hafs reciters (Alafasy, Husary murattal/mujawwad/muallim, Abdul Basit
murattal/mujawwad, Sudais, Shuraym, Maher, Hudhaify, Rifai, Dussary, Basfar, Qasim, Bukhatir) and three Warsh
(Ibrahim Al-Dosary, Yassin Al-Jazaery, Abdul Basit). The Warsh *text* is still not shipped (workstream C): the
screen shows Hafs while a Warsh recitation plays, and the reciter sheet says so.

## Engine (D3)

`just_audio` (+ `just_audio_windows`) behind `AudioBackend`; tests use a fake. One playlist per surah from the
chosen ayah; the current index is the highlighted ayah. Local files are preferred over URLs.
Network is needed only for playback and downloads: Android now declares `INTERNET` (the Play data-safety form
must say "no data collected", but the app is no longer network-free).

Not built yet: lock-screen and notification controls (`just_audio_background`), which need native setup per platform.

## Player and downloads (D4, D5)

Reader: play button in the toolbar, a floating bar (previous, play/pause, next, reciter, repeat off/ayah/surah,
speed 0.75-1.5), the reciting ayah highlighted and scrolled into view; "Play from here" in the ayah sheet.
Settings: reciter and "Recitations on this device" (download or delete per surah, size used).
