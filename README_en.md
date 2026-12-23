# TK2000-MemTest

*[Português](README.md)*

RAM test for the TK2000 (Microdigital): the 64K base plus the 64K/128K expansion. It shows an error counter, the address, the region (base or expansion block), an animated map in 1K steps and the faulty bits. It comes on a bootable TKDOS 3.3 disk image.

**The program comes in two languages.** Files ending in `_en` are in English; the others are in Portuguese. The code is the same.

- `memtest_v1.04_en.dsk` and `memtest_v1.04_en.po` — the same TKDOS disk, which boots straight into the test, in both sector orders (DOS 3.3 and ProDOS)
- `MEMTEST_v1.04_en.bin` — the executable (load at $4000)
- `memtest_v1.04.s` — commented source (ca65; comments in Portuguese), shared by both languages
- `memtest_textos_en.txt` — the English texts; `traduz_v1.01.py` puts them into the source and `build_v1.04_en.sh` builds the program and the disk
- `MANUAL_MemTest_v1.04_en.md` / `.pdf` — detailed user manual

Tested on a real 64K TK2000 (December 21, 2026, Portuguese version): one full pass of the base with no errors. The English version was tested in a simulator running the real TK2000 ROM. The 64K/128K expansion part has only been validated in the emulator (https://github.com/TabajaraLabs/tk2000): see section 8 of the manual.

Older versions are in `arquivo/`.

## What's new

- **v1.04:** a "LOADING, PLEASE WAIT 15 SECONDS" notice while the disk loads.
- With a disk interface connected, $C100-$C1FF is no longer tested. The interface answers on that page even when RAM is selected, and v1.01 reported a false error there.
- The **Q** key stops the test and restarts the computer: the TK2000 has no ESC key.
- 6-digit counters in the menu, and the version, build date and time on screen.

## License

Original content under **CC BY‑NC 4.0**: free to use, including in other projects, **as long as you credit the source (Tabajara Labs)** and **for non-commercial purposes**. Details in [`LICENCA_en.md`](LICENCA_en.md); legal text in `LICENSE`. Third-party material keeps its original licenses.
