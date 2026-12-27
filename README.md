# biblioteca

<img src="documents/icon.png" width="128" align="right" alt="biblioteca's icon: a white letter β with a red book leaning on it, on green.">

A native macOS app that converts books between **PDF, EPUB, MOBI, DjVu,
FB2** and more. Everything it needs is inside the app: nothing to install. Drop books on the window, choose what they should become, and
press Convert.

**Version 0.4.2.** SwiftUI. Free and open source under the [MIT License](LICENSE). See [CHANGELOG.md](CHANGELOG.md).
The interface is in English, Greek, Italian, German, French, Spanish, Portuguese,
Dutch and Ukrainian: English at first, the others from Settings.

**[Download biblioteca 0.4.2](https://github.com/tsevis/biblioteca/releases/latest)**, signed and notarized, for
Macs with Apple silicon and macOS 27.2 or later.

![Books on shelves with their covers facing out. One is chosen and open beside the shelves, with its route from PDF to EPUB.](documents/screenshot-shelves.png)

<table>
  <tr>
    <td width="33%"><img src="documents/screenshot-converting.png" alt="A run of conversions: a green mark on the books that are done, an orange one on a picture-only book that failed, a ring on the one being converted, and the progress in the bar below."></td>
    <td width="33%"><img src="documents/screenshot-first.png" alt="The empty Convert page: a shelf of books, iPads, e-readers and Mac minis along the top and a large area for dropping books."></td>
    <td width="33%"><img src="documents/screenshot-language.png" alt="The language page of Settings, in Greek, with the nine languages of the interface."></td>
  </tr>
</table>

---

## What it does

- **Two lists, side by side in the sidebar.** *Convert* is for everyday conversions: drop books or folders
  on the window or the Dock icon, click the empty page to choose them, use
  *Open With* in Finder, or press ⌘O. *Batch* is for whole libraries: add
  books and folders, and every book in them and their subfolders is
  converted into one output folder that keeps the same folder structure.
  Books already converted by an earlier run, and books already in the target
  format, are skipped. Searching narrows a list by name and folder, and
  Convert then takes only the books found.
- **Books on shelves.** Every book stands with its first page, or a cover you
  choose, facing out; a plain list is one click away. A chosen book opens
  beside the others with its route
  (e.g. `DjVu → EPUB · DjVuLibre → built in`), its progress and its result.
- **Never touches the originals.** Results go beside each original or into a
  folder you choose. An existing file is never overwritten: the new one becomes
  `Book 2.pdf`. A conversion that fails or is stopped leaves nothing behind.
- **Stands alone.** MuPDF, DjVuLibre and Tesseract (with its English, Greek
  and polytonic Greek models) are copied into the app when it is built, so it
  runs on a Mac with nothing installed. Each book is routed through them and
  biblioteca's own converters, going through PDF when no single tool can do
  the whole job. If one tool fails on a step, the next one that can do the same
  step is tried.
- **Reads PDFs itself.** PDF → EPUB and PDF → TXT work with nothing installed:
  PDFKit extracts the text and paragraphs are rebuilt from where each line sits
  on the page, with words hyphenated across lines joined again.
- **Makes searchable DjVu.** PDF → DjVu encodes pages in black and white (small
  files, right for text) or in colour, and copies the PDF's text into the DjVu.
- **Reads scans (OCR).** With *OCR scans* on, scanned PDF and DjVu pages are
  recognised on this Mac: Apple Vision for the languages it reads, Tesseract
  for Greek, which Vision does not. A scanned PDF becomes a searchable PDF
  that looks the same, a scanned DjVu gains a text layer, and either can
  become EPUB, DjVu or TXT, built from the recognised text rather
  than page pictures. Pages that already have text are left alone.
- **Stays on this Mac.** Nothing is uploaded anywhere. The bundled tools run in
  a sandbox (`sandbox-exec`): no network, no other programs, no reading beyond
  the book they are given, or its folder for HTML.

## Engines

Reads PDF, EPUB, MOBI, DjVu, FB2, CBZ, XPS, HTML, TXT, DOCX and RTF; writes
PDF, EPUB, DjVu and TXT. AZW3 is not supported. Settings → Converters lists the
tools; all of them come inside the app. When several engines can do a job,
the one higher in this table wins.

| Engine | Licence | Conversions |
|---|---|---|
| DjVuLibre (`ddjvu`, `cjb2`, `c44`, `djvm`, `djvused`, `djvutxt`) | GPL 2 | DjVu → PDF/TXT; PDF → DjVu; DjVu title and author |
| MuPDF (`mutool`) | AGPL 3 | EPUB, MOBI, FB2, CBZ, XPS, HTML, TXT → PDF; → TXT |
| built in (PDFKit, TextKit) | — | PDF → EPUB, PDF → TXT; DOCX, RTF → PDF; EPUB and PDF title, author, cover |
| Apple Vision | — | OCR in English, French, German, Italian, Spanish, Portuguese |
| Tesseract (`tesseract`) | Apache 2 | OCR in Greek, monotonic and polytonic |

Because MuPDF is AGPL and DjVuLibre GPL, a copy of biblioteca given to anyone
else must come with an offer of those tools' source code. Settings → Licences
makes it: every tool and library inside, with its version, the text of its
licence and a link to the source code of that version. The build writes the
list, and stops at a library whose licence it does not know.

## Settings

- **Page size** (A4, A5, US Letter) for books that have no pages of their own,
  such as EPUB or MOBI, when they become PDF.
- **DjVu pages**: *Black & white* (default, for text) or *Color* (keeps
  pictures). On a page of plain text at 300 dpi, black and white came to about
  9 KB and colour to about 1.4 MB.
- **DjVu resolution**: 150 to 600 dpi.
- **Language of scans** for OCR, which picks the recogniser. Greek is read
  together with English, since Greek books often quote it. *OCR scans* itself
  is switched on for each list, beside Convert.
- **Language** of the interface, seen after biblioteca opens again.
- **Licences** of biblioteca and of everything inside it.

## Limits

- PDF → EPUB needs a text layer. With *OCR scans* off, a scanned PDF fails
  with a message saying so instead of producing an empty book.
- DjVu → PDF, and therefore DjVu → EPUB, gives page images unless
  *OCR scans* is on: `ddjvu` does not carry a DjVu's text into the PDF, so
  with OCR the pages are recognised again.
- OCR rebuilds paragraphs, not layout: tables, columns and footnotes come out
  as running text. Tesseract's Greek model sometimes puts polytonic accents
  into monotonic text ("φῶς" for "φως").
- A page's first line is dropped as a running head when it carries a page
  number and nearly the same words head a page up to two pages away. A
  numbered chapter heading on a chapter shorter than three pages is dropped
  with it.
- The first Apple Vision recognition can be slow: a one-page book took 109 s
  the first time on the development Mac, and under 3 s afterwards.
- Without a UTF-8 locale, as in any app launched from Finder, DjVuLibre's
  `djvm` mangles non-ASCII file names. The DjVu engine therefore runs its tools
  on ASCII-named copies, and the result keeps its real name.

## Building

Needs Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and, on the
build Mac only, the tools that get bundled:

```bash
brew install xcodegen mupdf-tools djvulibre tesseract tesseract-lang
```

The Xcode project is generated from `project.yml` and is not checked in. A
build phase (`Scripts/bundle-tools.py`) copies the tools, the libraries they
load and the OCR models into the app, rewrites their load paths and signs
them; the Debug app came to 60 MB.

```bash
xcodegen generate
xcodebuild -project Biblioteca.xcodeproj -scheme Biblioteca -configuration Release -derivedDataPath build/DerivedData build
```

The app is at `build/DerivedData/Build/Products/Release/biblioteca.app`.

To hand it to another Mac, sign it with the Developer ID, notarize it and
staple the ticket. `Scripts/sign-and-notarize.sh` signs every binary inside,
the bundled tools too, with the hardened runtime, then builds a DMG, sends it
to Apple and staples it. It needs the Developer ID certificate in the
keychain and a notarytool profile (`crewlistr-notary`):

```bash
APPLE_TEAM_ID=TN899J6HRF Scripts/sign-and-notarize.sh build/DerivedData/Build/Products/Release/biblioteca.app
```

The signed app and `biblioteca-<version>.dmg` land in
`build/DerivedData/Build/Products/Release/signed/`.

Tests are hostless: the core sources are compiled into the test bundle, so a
test run never launches the app or opens a window.

```bash
xcodebuild test -project Biblioteca.xcodeproj -scheme Biblioteca -destination 'platform=macOS' -derivedDataPath build/DerivedData
```

The icon, the shelf of the splash screen, and the longer one along the first page and Settings are made in Blender by
`Scripts/art` (Python 3 with Pillow draws the spines, and puts the icon on its tile): books, and iPads, Kindles and Mac minis in
their real sizes. The letters on the spines need the PF Centro Pro fonts.

```bash
python3 Scripts/art/textures.py build/textures
blender -b --factory-startup -P Scripts/art/scene.py -- icon build/textures "$PWD/build/icon.png" 1648 1648 256
python3 Scripts/make-icon.py build/icon.png
blender -b --factory-startup -P Scripts/art/scene.py -- splash build/textures "$PWD/Biblioteca/Resources/SplashArt.jpg" 1520 520 256
blender -b --factory-startup -P Scripts/art/scene.py -- shelf build/textures "$PWD/Biblioteca/Resources/ShelfArt.jpg" 4000 500 256
```

## Layout

| Folder | Contents |
|---|---|
| `Biblioteca/Model` | Formats, jobs, paper sizes |
| `Biblioteca/Engines` | The converters, the route planner, process running |
| `Biblioteca/Engines/OCR` | Recognisers, searchable PDF, DjVu text from scans |
| `Biblioteca/Services` | The conversion queue and saved preferences |
| `Biblioteca/Views` | Sidebar, shelves, list, splash screen, settings, the TVD mark |
| `Biblioteca/Resources` | Icon, splash art, logo, Info.plist |
| `BibliotecaTests` | Swift Testing suites |
| `Scripts` | Icon and shelf artwork, tool bundling, signing and notarizing |

## Licence

The code is released under the [MIT License](LICENSE). The name biblioteca and its icon are not covered by it: a
modified version should go by another name and icon. MuPDF, DjVuLibre and Tesseract, which come inside the app, keep
their own licences, listed under [Engines](#engines).

---

Created by Charis Tsevis, with the help of Claude Code.
[tsevis.com](https://tsevis.com) · [github.com/tsevis](https://github.com/tsevis)
