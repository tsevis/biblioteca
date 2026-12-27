# Changelog

## 0.4.2 — 2026-12-27

- A new icon, one of a family with Zetesis and AnaZetesis: a β with a book
  leaning on it, on green.

## 0.4.1 — 2026-12-27

- biblioteca is open source under the MIT License. The licence travels inside
  the app; the name and the icon are not covered by it.
- A new shelf on the splash screen, the first page and Settings, made in
  Blender: iPads, Kindles and Mac minis stand among the books, as books.
- A scanned PDF keeps its table of contents after OCR. It used to be lost.
- A HEIC or TIFF cover goes into an EPUB as a JPEG, which every reader shows.
- An EPUB made from a PDF with a blank author or a nameless bookmark is valid.
- PDF → DjVu draws poster-sized pages at a lower resolution, so that they do
  not fill the memory.
- Settings → Licences lists every tool and library inside the app, with its
  version, its licence and a link to its source code.
- The app says that it needs macOS 27.2, as its tools do. It used to open on
  older versions, where conversions could then fail.
- MuPDF 1.28.7, libarchive 3.8.12 and libjpeg-turbo 3.2.2.
- The names of books that fail are kept private in the Mac's log.

## 0.4.0 — 2026-12-25

- A new look, in the manner of Zetesis and AnaZetesis. The books stand on
  shelves with their covers facing out: the first page of a PDF, EPUB, MOBI,
  DjVu, FB2, CBZ or XPS, a chosen cover, or a cloth binding with the title.
  The list is still there, one click away in the toolbar.
- A sidebar holds Convert and Batch, each with its books to convert, done
  and not converted. A chosen book opens beside the shelves with its route,
  its state and, when it failed, the reason.
- The interface speaks English, Greek, Italian, German, French, Spanish,
  Portuguese, Dutch and Ukrainian: English at first, the others from
  Settings → Language.
- Settings open in the main window. Search works in Convert too, and the
  Convert button says how many books it will take on.
- OCR reads several pages at once, and PDF → DjVu encodes several at once.
  Pages that claim to be poster-sized, as scans saved at one point per pixel
  do, are no longer rendered larger than an A2 page at 300 dpi for OCR.
- A PDF protected with a password is refused with a message. It used to
  become a DjVu or PDF of blank pages.
- An EPUB can no longer reach outside itself when its title and author are
  read or written: names that look like `zip` options, package paths and
  links that lead elsewhere, and XML entities that load other files.
- Batch: two books with the same name in one run are both converted; the
  second used to be skipped as already converted. A folder dropped together
  with a book inside it lists the book once.
  This also holds after a run stopped between the two: each converted book
  notes, in an extended attribute, the name of the file it came from.
- The converters run in a sandbox. They can read only the book they are
  given (for HTML, its folder, which holds the pictures) and write only to
  scratch folders, with no network and no way to start other programs.
- Folders are searched for books in the background, and the Batch search
  stays quick with thousands of books.
- Bookmarks that share a page no longer repeat its text in the EPUB, and the
  text layer of turned pages lands in the right place in a DjVu.
- Stop also works in the moment before a tool starts, and while a PDF is
  being read. Quitting stops running conversions first.
- A book going to another disk gets its name only when it is whole.
- The build warns when a bundled tool needs a newer macOS than the app.

## 0.3.2 — 2026-10-25

- A Clear All button in the toolbar of both the Convert and Batch tabs
  (Shift-Command-Delete). It asks first, empties the list without touching
  any file, and is off while a conversion runs.

## 0.3.1 — 2026-10-25

- Fixed a crash when a PDF became EPUB, TXT or DjVu: on some pages PDFKit
  hands out a line whose text has a negative length (page 18 of arXiv
  2608.03575v1), and reading it killed the app. Each line's text is now cut
  from the page's text, and a broken range is skipped.

## 0.3.0 — 2026-10-25

- biblioteca stands alone: MuPDF, DjVuLibre and Tesseract with its English,
  Greek and polytonic Greek models are built into the app, which no longer
  looks for anything installed on the Mac.
- Calibre is gone, and with it AZW3. Output formats are PDF, EPUB, DjVu and
  TXT; MOBI and FB2 are still read.
- EPUB title, author and cover are written natively. DOCX and RTF become PDF
  natively, laid out on the chosen page size.

## 0.2.0 — 2026-10-25

- A progress bar for the whole run sits beside "N of M" while converting,
  and each book's bar shows its percentage.
- OCR text from a real scanned book (Karkavitsas, 1899) keeps its
  paragraphs: each page is measured on its own margins, since left and right
  pages of a scan sit at different offsets, and running heads such as
  "Θάλασσα 19" are left out. Against Project Gutenberg's transcription of
  ten pages, the polytonic setting matched 96.1% of the letters, accents
  aside.
- Batch: a search field above the list narrows a long library by book name
  and folder, ignoring case and accents. While a search is active, Convert
  takes only the books it shows.
- Title, author and cover can be set for each book before converting (the
  tag button on a row, or its context menu). PDF is written natively, the
  cover becoming the first page; EPUB, MOBI, AZW3 and FB2 need Calibre's
  `ebook-meta`, DjVu titles need DjVuLibre. A row warns when the target
  format cannot hold a field.
- OCR: an *OCR scans* switch in each tab recognises scanned PDF and DjVu
  pages, with Apple Vision where it reads the language and Tesseract for
  Greek. Scans become searchable PDFs, DjVu files gain a text layer, and EPUB,
  MOBI or TXT are built from the recognised text. The language is chosen in
  Settings → General.
- A conversion step now runs on the engine the route planned, falling back to
  the others only if it fails; before, the first capable engine always ran.
- The splash screen's banner is a photograph of a real bookshelf
  (`documents/bookshelf.jpg`), with a deeper scrim so the type stays legible.
- Folders can be dropped or chosen; every book inside them and their
  subfolders is added. Hidden files and unknown formats are ignored.
- New Batch tab: converts books and whole folders into one output folder,
  recreating the folder structure, and skips books already converted.
- The whole empty drop area is a button that opens the book picker; it
  highlights on hover.
- VoiceOver names the splash screen's links and Continue button again,
  instead of reading every one as "About biblioteca".

## 0.1.0 — 2026-10-25

First version.

- Converts between PDF, EPUB, MOBI, AZW3, DjVu, FB2, CBZ, XPS, DOCX, RTF,
  HTML and TXT, in batches, with Calibre, DjVuLibre, MuPDF and a built-in
  PDF reader.
- Routes through PDF when no single tool converts directly; falls back to the
  next engine when one fails.
- PDF → DjVu in black and white or colour, with a searchable text layer.
- PDF → EPUB and PDF → TXT with no external tools.
- Splash screen at launch and from About biblioteca; TVD mark in the main
  window; application icon.
