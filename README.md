# Write-Book-Template

This repository is a ready-to-use GitHub template for writing, organizing, and publishing books with modern tooling. It
provides a structured directory layout, configuration files, and a Makefile, with all automation powered by
the [manuscripta](https://github.com/astrapi69/manuscripta) library.

Authors can create, format, and export books in multiple formats: PDF, EPUB, DOCX, HTML, and Markdown.

---

## Features

- Structured directory layout for chapters, front matter, back matter, and assets
- Markdown-based writing for clarity and compatibility
- Multi-format export via Pandoc (PDF, EPUB, DOCX, HTML, Markdown)
- Print for KDP: interior PDF and covers for paperback and hardcover
- Audiobook generation with pluggable TTS engines
- Translation support via DeepL and LMStudio
- Manuscript validation and sanitization via [manuscript-tools](https://pypi.org/project/manuscript-tools/)
- All CLI tools provided by [manuscripta](https://github.com/astrapi69/manuscripta), no local scripts needed
- Pipeline updates via `poetry update`

---

## Getting Started

### 1. Create Your Book Repository from this Template

- Click on the green **`Use this template`** button at the top of this repository page.
- Choose **`Create a new repository`** and name your book project.
- Clone it locally:

```bash
git clone https://github.com/YOUR_USERNAME/YOUR_BOOK_REPO.git
cd YOUR_BOOK_REPO
```

---

### 2. Initialize Project Structure

```bash
make setup
```

This will install all dependencies and run the interactive project initializer, which creates the complete folder
structure and all required files.

Alternatively, step by step:

```bash
make lock-install
make init-bp
```

Full
guide: [Project Initialization (Wiki)](https://github.com/astrapi69/write-book-template/wiki/Project-Initialization)

---

### 3. Automate Metadata Population

Replace placeholders in `config/metadata.yaml`:

```bash
poetry run update-metadata-values
```

This loads metadata values from `config/metadata_values.json`, replaces all placeholders like `{{BOOK_TITLE}}`, formats
lists to YAML syntax, and deletes the JSON file after successful population.

---

### 4. Export Your Book

```bash
# Export all formats with cover
make export

# Single formats
make pdf
make ebook
make docx
make html
make markdown

# Print for KDP: interior and cover (see "Print for KDP" below)
make paperback hardcover

# Safe mode (fast drafts, no source modifications)
make ebook ARGS="--safe"
```

The generated files will be available in the `output/` folder.

### Print for KDP

The paperback is the e-book on paper: `make paperback` builds the EPUB, sets it on
6 x 9 in pages with `manuscripta-print-pdf` (manuscripta's print stylesheet, then
`config/print.css`), checks that nothing runs into the paper edge, and renders the wrap
cover (back, spine, front) for the page count of the interior:

```bash
# Once: system packages (Ubuntu/Debian) and the project environment
sudo apt install libpango-1.0-0 libharfbuzz0b libpangoft2-1.0-0 libharfbuzz-subset0 \
  fonts-dejavu fonts-inter poppler-utils
make install

# The e-book cover with title, from the background assets/covers/cover.png
make ebook-cover

# Interior and cover for the paperback
make paperback
```

KDP takes two files: the interior `output/<name>_paperback.pdf` and the cover
`output/cover-paperback.pdf`. The cover fits only the page count it was rendered for, so
build both together after every change of the text. Upload the e-book without a cover
inside: KDP adds the cover from the title setup. `make print-interior` builds the interior
and its margin check alone, without a cover.

The hardcover takes the same interior (`make hardcover` copies it to
`output/<name>_hardcover.pdf`); its cover wraps around the boards. KDP publishes no formula
for that size: its cover calculator and its upload check name it for a page count. That
size and its page count go into `config/metadata.yaml`:

```yaml
hardcover_cover:
  size: "14.365x10.417"   # WIDTHxHEIGHT in inches, as KDP names it
  pages: 267              # the interior KDP named it for
```

`make hardcover` stops when the interior has another page count; take the size for it from
KDP. To try a size without writing it down: `make hardcover HARDCOVER_SIZE=WIDTHxHEIGHT`.
Each target exports the e-book first, which empties `output/`, so build both print
editions in one call:

```bash
make paperback hardcover
```

The export workflow (`.github/workflows/export.yml`) builds the same files when a branch
named `export/paperback...` is pushed: the interior always, the paperback cover when
`assets/covers/cover.png` exists, and the hardcover files when `config/metadata.yaml` also
has `hardcover_cover`.

The cover takes title, subtitle and author from `config/metadata.yaml`, the back text from
`config/cover-back-page-description.md`, the author text from
`config/cover-back-page-author-introduction.md` and the photo
`assets/author/author-backpage-image.jpeg` if it exists. The covers come from manuscripta
(`manuscripta-cover`, `manuscripta-hardcover-size`); claim, colours and fonts are
manuscripta's unless the optional block `cover_look` in `config/metadata.yaml` names others:

```yaml
cover_look:
  claim: "One short line under the subtitle."
  accent_colour: "#ff5ccd"       # the claim and the last back paragraph
```

The other keys (`title_colour`, `text_colour`, `shade_colour`, `font_bold`, `font_semibold`,
`font_medium`, `font_regular`) are listed in manuscripta's README, "Covers for the e-book and
KDP".

---

### 5. Start Writing

- Add chapters in `manuscript/chapters/`
- Edit `manuscript/front-matter/toc.md` for your table of contents
- Add illustrations or diagrams under `assets/`

---

## Editions and Releases

A book keeps two long-lived branches: a work branch that takes every change by pull request, and a release
branch that holds only what was released. A book in several languages keeps one such pair per edition, named
after the language, and tags each edition on its own:

| Book                 | Work branch  | Release branch | Tag         |
|----------------------|--------------|----------------|-------------|
| One language         | `develop`    | `main`         | `vX.Y.Z`    |
| German edition       | `develop-de` | `main-de`      | `vX.Y.Z-de` |
| English edition      | `develop-en` | `main-en`      | `vX.Y.Z-en` |

A change that concerns several editions goes into each work branch by its own pull request.

### Releasing an Edition

1. Raise `version` in `pyproject.toml` by pull request into the work branch. Change the repository's own texts
   that describe the release (this README, publishing notes) in the same step, so that the tag holds them.
2. Run `make release-check` on that commit. It runs every pre-commit hook on all files, builds the e-book and
   the print files the book has the input for (the interior always, the paperback cover when
   `assets/covers/cover.png` exists, the hardcover files when `config/metadata.yaml` also has
   `hardcover_cover`; `make print-targets` names them), and validates every EPUB in
   `output/` with
   [EPUBCheck](https://www.w3.org/publishing/epubcheck/), which has to be installed. It refuses a working tree
   with uncommitted changes, before the steps and again after them (an export can rewrite a tracked file),
   since its result stands for a commit, and stops at the first step that fails. `make epubcheck` runs the
   validation alone.
3. Cut a release branch from the work branch (`release/X.Y.Z`, or `release/X.Y.Z-de` for an edition) and open
   the release pull request from it into the release branch. Where the repository deletes the head branch of a
   merged pull request (its setting "Automatically delete head branches"), the work branch itself must not be
   the head: the merge would delete it.
4. Merge, and check that the merge commit has the tree that step 2 checked:
   `git diff --quiet <checked commit> <merge commit>`.
5. Set an annotated tag on the merge commit, with the results of step 2 in its message (`make tag-message`
   writes a tag message file).

### Workflows in a Private Repository

`ci.yml` starts on every push to `main` and `develop` and on every pull request; `export.yml` starts by hand or
on a branch named `export/...`. Standard GitHub-hosted runners are free in a public repository; in a private one
each run uses the account's included minutes and is billed beyond them
([GitHub Docs, "GitHub Actions billing"](https://docs.github.com/en/billing/concepts/product-billing/github-actions)).
To spend runs on releases only, let both workflows start on the release branches alone and run the same checks
locally in between (`make precommit`, `make release-check`):

```yaml
on:
  push:
    branches:
      - main        # with editions: main-de, main-en
```

---

## Directory Structure

```text
write-book-template/
│── manuscript/
│   ├── chapters/
│   │   ├── 01-introduction.md
│   │   ├── 02-chapter.md
│   ├── front-matter/
│   │   ├── toc.md
│   │   ├── toc-print.md
│   │   ├── preface.md
│   │   ├── foreword.md
│   ├── back-matter/
│   │   ├── about-the-author.md
│   │   ├── acknowledgments.md
│   │   ├── appendix.md
│   │   ├── bibliography.md
│   │   ├── epilogue.md
│   │   ├── glossary.md
│   │   ├── imprint.md
│── assets/
│   ├── covers/
│   ├── images/
│   ├── fonts/
│   ├── templates/
│── config/
│   ├── metadata.yaml
│   ├── export-settings.yaml
│   ├── voice-settings.yaml
│── output/
│── pyproject.toml
│── Makefile
│── LICENSE
│── README.md
```

---

## Makefile Targets

Run `make help` for a full list. Key targets:

| Target                   | Description                                 |
|--------------------------|---------------------------------------------|
| `make setup`             | Install dependencies and initialize project |
| `make export`            | Export all formats with cover               |
| `make pdf`               | Export PDF                                  |
| `make ebook`             | Export EPUB                                 |
| `make paperback`         | Interior PDF, margin check and cover (KDP)  |
| `make hardcover`         | Same interior, hardcover cover (KDP)        |
| `make ebook-cover`       | E-book cover with title from the background |
| `make epubcheck`         | Validate every EPUB in output/ (EPUBCheck)  |
| `make release-check`     | Release gate: hooks, exports, EPUBCheck     |
| `make check-links`       | Fetch every outside link of the EPUBs       |
| `make kdp-description`   | Check the book description for KDP          |
| `make check-translation` | Compare a translation with its original     |
| `make apply-edits`       | Apply a reviewed list of replacements       |
| `make audiobook`         | Generate audiobook                          |
| `make translate-en-de`   | Translate English to German (DeepL)         |
| `make ms-check`          | Run manuscript style checks                 |
| `make ms-validate`       | Full manuscript validation pipeline         |
| `make clean`             | Remove output and cache artifacts           |

Full documentation: [Makefile Overview (Wiki)](https://github.com/astrapi69/write-book-template/wiki/Makefile-Overview)

---

## Documentation

The full documentation is available in the [Wiki](https://github.com/astrapi69/write-book-template/wiki).

**Getting Started:**
[Home](https://github.com/astrapi69/write-book-template/wiki) |
[Project Initialization](https://github.com/astrapi69/write-book-template/wiki/Project-Initialization) |
[How to Write a Book](https://github.com/astrapi69/write-book-template/wiki/How-to-Write-a-Book) |
[Generate Project Structure](https://github.com/astrapi69/write-book-template/wiki/Generate-Project-Structure)

**Writing Tools:**
[Chapter File Generator](https://github.com/astrapi69/write-book-template/wiki/Chapter-File-Generator) |
[Generate Images](https://github.com/astrapi69/write-book-template/wiki/Generate-Images) |
[Restructure Chapters](https://github.com/astrapi69/write-book-template/wiki/Restructure-Chapters)

**Translation:**
[Translate with DeepL](https://github.com/astrapi69/write-book-template/wiki/Translate-Markdown-with-DeepL) |
[Translate with LM Studio](https://github.com/astrapi69/write-book-template/wiki/Translate-with-LM%E2%80%90Studio) |
[Translation CLI Commands](https://github.com/astrapi69/write-book-template/wiki/Translation-CLI-Commands-Shortcuts)

**Export:**
[Automatic Book Export](https://github.com/astrapi69/write-book-template/wiki/Automatically-Export-Book) |
[Export Shortcuts](https://github.com/astrapi69/write-book-template/wiki/Shortcuts-For-Export) |
[Export to EPUB 2](https://github.com/astrapi69/write-book-template/wiki/Export-to-EPUB-2) |
[Export HTML to PDF (KDP)](https://github.com/astrapi69/write-book-template/wiki/Exporting-HTML-Books-to-PDF-with-Puppeteer-(KDP-Ready))

**Audio:**
[Generate Audiobook](https://github.com/astrapi69/write-book-template/wiki/Generate-Audiobook)

---

## Customization

- **Metadata:** Modify `config/metadata.yaml` to personalize your book details
- **Export Settings:** Edit `config/export-settings.yaml` to change section order per book type
- **Voice Settings:** Edit `config/voice-settings.yaml` for audiobook TTS configuration

---

## Requirements

- Python 3.11+
- [Poetry](https://python-poetry.org/) for dependency management
- [Pandoc](https://pandoc.org/installing.html) for manuscript conversion

---

## Powered By

- [manuscripta](https://github.com/astrapi69/manuscripta) - Book production pipeline (export, translation, audiobook,
  project management)
- [manuscript-tools](https://pypi.org/project/manuscript-tools/) - Manuscript validation, sanitization, and metrics

---

## Troubleshooting

Refer to
the [Makefile Overview (Wiki)](https://github.com/astrapi69/write-book-template/wiki/Makefile-Overview#troubleshooting)
for common issues and solutions.

---

## Contributing

Found a bug or want to contribute? Pull requests and suggestions are welcome!

---

## License

Released under the MIT License. See the `LICENSE` file for details.
