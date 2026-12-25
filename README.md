# koreader-mac

Unofficial add-ons and display settings that make [KOReader](https://github.com/koreader/koreader) on a Mac feel more like Apple Books.

**These are our own optimizations. They are not made, reviewed or endorsed by the KOReader project.** KOReader itself, and all the hard work in it, is by the [KOReader contributors](https://github.com/koreader/koreader/graphs/contributors). Please report problems with these add-ons here, not to them.

This is not a fork. The add-ons are small files that the official app loads when it starts ([KOReader calls them user patches](https://github.com/koreader/koreader/wiki/User-patches)). You keep using the official app and keep getting its updates. The catch: an update can change something an add-on relies on and break it. The tests below are there to catch that.

The sample book at night, in KOReader alone and then with these add-ons:

![Night mode before: tinted table rows and code are unreadable](docs/night-before.png)
![Night mode after: everything is readable](docs/night.png)

The same page in light mode keeps the author's colours:

![Light mode](docs/light.png)

## What each add-on does

| File | What it does |
|---|---|
| `2-page-slide.lua` | Slides pages sideways when you turn them, and turns exactly one page per trackpad swipe. Works in EPUBs and in PDFs shown one page at a time. |
| `2-night-colors.lua` | In night mode only, keeps coloured parts readable: tinted table rows, callouts and code boxes turn dark, and dark coloured text turns light. Links are light blue and headings white. Images are left alone, and so is light mode. |
| `2-local-book-style.lua` | For books in a folder you sync between devices: font, size, margins and other styling stay separate on this Mac, while reading position, highlights and notes still sync. Close a book here before opening it elsewhere. |
| `2-apple-book-fonts.lua` | Lets KOReader use Iowan Old Style and Charter, which come with macOS. The installer links to them; no fonts are included here. |

`settings.lua` holds the display settings: Iowan Old Style at size 18, two pages side by side, sharper images, and only a page number at the bottom. It does not turn night mode on or off.

## Install

You need KOReader in your Applications folder, opened at least once. Quit KOReader, then:

```sh
git clone https://github.com/mohsinyousufi/koreader-mac.git
cd koreader-mac
./install.sh
```

Open KOReader again. Books in your synced folder start with the new font, size and margins. Elsewhere, a book you have already opened keeps its own.

The synced folder is `~/Books`. If your synced books are somewhere else, use `./install.sh --books "/path/to/folder"`.

The installer first copies your settings to `koreader-mac-backup` in KOReader's data folder, `~/Library/Application Support/koreader`. It won't run while KOReader is open, because KOReader would overwrite the changes when it quits. To update, run `git pull` and `./install.sh` again. That replaces the add-ons and keeps any display settings you have changed since.

If KOReader is somewhere else, put `KOREADER_APP=/path/to/KOReader.app` before the command.

## Turn one off

In KOReader's tools menu, open **More tools**, **Patch management**, **After setup**, and untick the add-on. Then restart KOReader. Updating won't turn it back on. For page slides only, you can untick **Page turn animations** under **Taps and gestures**, **Page turns**.

## Uninstall

Quit KOReader and run `./uninstall.sh`. It removes the add-ons and font links, and puts back the display settings you had before, except any you have changed since. Books, reading positions and backups stay where they are.

## Tests

```sh
./prove                              # the KOReader in /Applications
./prove ~/Downloads/KOReader.app     # a newer version, before you install it
```

This opens the real KOReader in a temporary folder, without showing a window or touching your books and settings. It takes about 20 seconds. It checks the actual pixels in night and light mode, page slides, swipes, styling sync, fonts, and the installer. The sample book and PDF were written for these tests.

Last tested with KOReader nightly `v2026.07.2-444` on macOS 27, Apple silicon. GitHub also runs the tests on every change, and every week against the newest KOReader nightly. Not covered: Intel Macs, a real trackpad, and how smooth the slide looks on a real screen.

## Licence

[AGPL-3.0](LICENSE), the same as KOReader.
