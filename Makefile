# ===== Makefile =====
.DEFAULT_GOAL := help
SHELL := /bin/bash

# Tool configuration
POETRY ?= poetry
MDL_CLI_VER ?= 0.49.1
CODESPELL_IGNORE ?= .codespellignore
MANUSCRIPT ?= manuscript

# Helper for markdownlint autofix
define _run_markdownlint_fix
	@if command -v npx >/dev/null 2>&1; then \
		npx --yes markdownlint-cli@$(MDL_CLI_VER) --fix "**/*.md"; \
	else \
		echo "markdownlint: npx not found - please install npm (e.g. 'sudo apt install npm')" >&2; \
		exit 1; \
	fi
endef

# ----------------------------------------------------------------------
# Help
# ----------------------------------------------------------------------

.PHONY: help

help: ## Show all available make targets
	@echo "Available targets:"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | sort \
	  | awk 'BEGIN {FS=":.*?## "}; {printf "  \033[36m%-28s\033[0m %s\n", $$1, $$2}'

# ----------------------------------------------------------------------
# Environment Setup
# ----------------------------------------------------------------------

.PHONY: setup lock-install install update

setup: lock-install ## Install dependencies and initialize project
	@$(POETRY) run init-bp $(ARGS)

lock-install: ## Lock and install project dependencies
	@$(POETRY) lock
	@$(POETRY) install

install: ## Install project dependencies
	@$(POETRY) install

update: ## Update dependencies (including manuscripta)
	@$(POETRY) update

# ----------------------------------------------------------------------
# Project Initialization
# ----------------------------------------------------------------------

.PHONY: init-bp init-project

init-bp: lock-install ## Initialize a new book project using the template
	@$(POETRY) run init-bp $(ARGS)

init-project: init-bp ## Alias: initialize a new project

# ----------------------------------------------------------------------
# Chapter Creation
# ----------------------------------------------------------------------

.PHONY: create-chapters create-next-chapter cc cnc

create-chapters: ## Create multiple new chapter files
	@$(POETRY) run create-chapters $(ARGS)

create-next-chapter: ## Create the next chapter file
	@$(POETRY) run create-chapters --total 1

cc: create-chapters ## Alias: create-chapters

cnc: create-next-chapter ## Alias: create-next-chapter

# ----------------------------------------------------------------------
# Book Export
# ----------------------------------------------------------------------

.PHONY: export export-all export-all-nc \
        ebook ebook-copy \
        pdf docx markdown html \
        comic-html comic-pdf audiobook

export: ## Export all formats WITH default cover
	@$(POETRY) run export-all-with-cover $(ARGS)

export-all: ## Export all formats WITH default cover (alias)
	@$(POETRY) run export-all-with-cover $(ARGS)

export-all-nc: ## Export all formats WITHOUT cover
	@$(POETRY) run export-all $(ARGS)

# Frequently used export flows
ebook: ## Export E-Book (EPUB)
	@$(POETRY) run export-epub $(ARGS)

ebook-copy: ## Export E-Book and copy EPUB to ~/Downloads (or EPUB_DEST)
	@$(POETRY) run export-epub-safe --copy-epub-to $(or $(EPUB_DEST),~/Downloads) $(ARGS)

# ----------------------------------------------------------------------
# Print for KDP: the e-book on paper, and the covers
# ----------------------------------------------------------------------
# The paperback and the hardcover take the same interior: the EPUB set on
# 6 x 9 in pages by manuscripta-print-pdf (manuscripta's print stylesheet,
# then config/print.css), checked against the paper edge
# (manuscripta-check-margins). It needs the extra manuscripta[print]
# (make install) and, on the system, Pango, poppler-utils and the fonts
# DejaVu and Inter; see "Print for KDP" in README.md. Only the cover
# differs: the paperback's follows the page count of the interior; the
# hardcover's size comes from KDP, which publishes no formula for it, and
# stands in config/metadata.yaml (hardcover_cover) with the page count KDP
# named it for. The e-book export empties output/, so build both in one
# call:
#
#     make paperback hardcover

.PHONY: print-interior paperback hardcover ebook-cover

# The covers come from manuscripta (0.13.0): manuscripta-cover sets them on
# this background, manuscripta-hardcover-size reads the hardcover size.
COVER_BACKGROUND ?= assets/covers/cover.png

print-interior: ebook ## Print interior only: the e-book on 6 x 9 in pages, checked against the paper edge
	@epub="$$(ls output/*_ebook.epub 2>/dev/null | head -n 1)"; \
	if [ -z "$$epub" ]; then echo "no EPUB in output/: 'make ebook' failed" >&2; exit 1; fi; \
	$(POETRY) run manuscripta-print-pdf "$$epub" && \
	pdf="$$(ls output/*_paperback.pdf | head -n 1)" && \
	$(POETRY) run manuscripta-check-margins "$$pdf"

paperback: print-interior ## Paperback for KDP: the interior, its margin check, and the cover for its page count
	@pdf="$$(ls output/*_paperback.pdf | head -n 1)"; \
	pages="$$(pdfinfo "$$pdf" | awk '/^Pages:/ {print $$2}')"; \
	$(POETRY) run manuscripta-cover --wrap "$$pages" $(COVER_BACKGROUND) output/cover-paperback.pdf && \
	echo "Upload to KDP: interior $$pdf, cover output/cover-paperback.pdf"

# HARDCOVER_SIZE=WIDTHxHEIGHT overrides config/metadata.yaml, to try a size.
HARDCOVER_SIZE ?=

hardcover: print-interior ## Hardcover for KDP: the same interior and the cover at the size config/metadata.yaml names
	@pdf="$$(ls output/*_paperback.pdf | head -n 1)"; \
	pages="$$(pdfinfo "$$pdf" | awk '/^Pages:/ {print $$2}')"; \
	size="$(HARDCOVER_SIZE)"; \
	if [ -z "$$size" ]; then \
		size="$$($(POETRY) run manuscripta-hardcover-size config/metadata.yaml "$$pages")" || exit 1; \
	fi; \
	interior="$${pdf%_paperback.pdf}_hardcover.pdf"; \
	cp "$$pdf" "$$interior" && \
	$(POETRY) run manuscripta-cover --hardcover "$$size" $(COVER_BACKGROUND) output/cover-hardcover.pdf && \
	echo "Upload to KDP: interior $$interior, cover output/cover-hardcover.pdf"

ebook-cover: ## E-book cover with title (assets/covers/cover.jpg) from the background
	@$(POETRY) run manuscripta-cover $(COVER_BACKGROUND) assets/covers/cover.jpg

# Single-format convenience targets
pdf: ## Export PDF
	@$(POETRY) run export-pdf $(ARGS)

docx: ## Export DOCX
	@$(POETRY) run export-docx $(ARGS)

markdown: ## Export Markdown
	@$(POETRY) run export-markdown $(ARGS)

html: ## Export HTML
	@$(POETRY) run export-html $(ARGS)

# Comic exports
comic-html: ## Export comic as HTML
	@$(POETRY) run export-comic-html $(ARGS)

comic-pdf: ## Export comic as PDF
	@$(POETRY) run export-comic-pdf $(ARGS)

# Audiobook
audiobook: ## Generate audiobook from manuscript
	@$(POETRY) run manuscripta-audiobook $(ARGS)

# ----------------------------------------------------------------------
# Safe/Draft Exports (skip image processing)
# ----------------------------------------------------------------------

.PHONY: ebook-safe pdf-safe docx-safe markdown-safe html-safe

ebook-safe: ## Quick draft EPUB (skip image steps)
	@$(POETRY) run export-epub-safe $(ARGS)

pdf-safe: ## Quick draft PDF (skip image steps)
	@$(POETRY) run export-pdf-safe $(ARGS)

docx-safe: ## Quick draft DOCX (skip image steps)
	@$(POETRY) run export-docx-safe $(ARGS)

markdown-safe: ## Quick draft Markdown (skip image steps)
	@$(POETRY) run export-markdown-safe $(ARGS)

html-safe: ## Quick draft HTML (skip image steps)
	@$(POETRY) run export-html-safe $(ARGS)

# ----------------------------------------------------------------------
# Translation (DeepL)
# ----------------------------------------------------------------------

.PHONY: translate-de-en translate-en-de translate-en-es translate-de-es

translate-de-en: ## Translate manuscript German -> English (DeepL)
	@$(POETRY) run translate-de-en $(ARGS)

translate-en-de: ## Translate manuscript English -> German (DeepL)
	@$(POETRY) run translate-en-de $(ARGS)

translate-en-es: ## Translate manuscript English -> Spanish (DeepL)
	@$(POETRY) run translate-en-es $(ARGS)

translate-de-es: ## Translate manuscript German -> Spanish (DeepL)
	@$(POETRY) run translate-de-es $(ARGS)

# ----------------------------------------------------------------------
# Translation (LMStudio - local)
# ----------------------------------------------------------------------

.PHONY: translate-lms translate-lms-en-de translate-lms-de-en \
        translate-lms-en-es translate-lms-en-fr

translate-lms: ## Translate manuscript via LMStudio
	@$(POETRY) run translate-book-lmstudio $(ARGS)

translate-lms-en-de: ## Translate English -> German (LMStudio)
	@$(POETRY) run translate-book-en-de

translate-lms-de-en: ## Translate German -> English (LMStudio)
	@$(POETRY) run translate-book-de-en

translate-lms-en-es: ## Translate English -> Spanish (LMStudio)
	@$(POETRY) run translate-book-en-es

translate-lms-en-fr: ## Translate English -> French (LMStudio)
	@$(POETRY) run translate-book-en-fr

# ----------------------------------------------------------------------
# Markdown Cleanup (manuscripta tools)
# ----------------------------------------------------------------------

.PHONY: quotes-command fix-quotes fix-quotes-dry unbold-headers replace-emojis fix-bullets

# The book's language: the key language of config/metadata.yaml, else its
# key lang, as the export reads them, cut to the part before the first
# hyphen or underscore and in lower case (de-DE is de).
# BOOK_LANGUAGE=<code> stands in for the file.
# No answer is no German: a missing file, a file that is no YAML, a file
# without a language, or a $(POETRY) that cannot run python with PyYAML
# stops the target with a message. It leaves its answer in $lang.
define _book_language
lang="$(BOOK_LANGUAGE)"; \
if [ -z "$$lang" ]; then \
	if [ ! -f config/metadata.yaml ]; then \
		echo "$@: config/metadata.yaml is missing, so the book's language is unknown (BOOK_LANGUAGE=<code> names it)" >&2; \
		exit 2; \
	fi; \
	if ! $(POETRY) run python -c "import yaml" >/dev/null 2>&1; then \
		echo "$@: cannot read the book's language: $(POETRY) run python could not import yaml (make install sets that up; BOOK_LANGUAGE=<code> names the language)" >&2; \
		exit 2; \
	fi; \
	if ! lang="$$($(POETRY) run python -c "import yaml; data = yaml.safe_load(open('config/metadata.yaml', encoding='utf-8')); data = data if isinstance(data, dict) else {}; print(data.get('language') or data.get('lang') or '')" 2>/dev/null)"; then \
		echo "$@: config/metadata.yaml cannot be read as YAML, so the book's language is unknown (BOOK_LANGUAGE=<code> names it)" >&2; \
		exit 2; \
	fi; \
fi; \
lang="$$(printf '%s' "$$lang" | tr '[:upper:]' '[:lower:]')"; \
lang="$${lang%%[-_]*}"; \
if [ -z "$$lang" ]; then \
	echo "$@: config/metadata.yaml names no language (keys language, lang); BOOK_LANGUAGE=<code> names it" >&2; \
	exit 2; \
fi
endef

# The quote command of the book's language. manuscripta has one for de, en,
# fr and es; a book in any other language stops with a message, since the
# command of another language would convert its quotation marks.
# The selection stands here once: fix-quotes, ms-quotes and their previews
# run this shell text, so the Makefile has one converter. It leaves its
# answer in $quotes.
define _quotes_command
$(_book_language); \
case "$$lang" in \
	de) quotes="fix-german-quotes" ;; \
	en) quotes="fix-english-quotes" ;; \
	fr) quotes="fix-french-quotes" ;; \
	es) quotes="fix-spanish-quotes" ;; \
	*) echo "$@: no quote command for the language '$$lang'; manuscripta has one for de, en, fr and es" >&2; exit 2 ;; \
esac
endef

quotes-command: ## Name the quote command of the book's language (BOOK_LANGUAGE=<code> stands in for config/metadata.yaml)
	@$(_quotes_command); echo "$$quotes"

fix-quotes: ## Fix quotation marks in the book's language (ARGS=<paths>)
	@$(_quotes_command); $(POETRY) run "$$quotes" $(ARGS)

fix-quotes-dry: ## Preview the quotation mark fixes (ARGS=<paths>)
	@$(_quotes_command); $(POETRY) run "$$quotes" --dry-run $(ARGS)

unbold-headers: ## Remove bold markers from Markdown headers
	@$(POETRY) run unbold-md-headers $(ARGS)

replace-emojis: ## Replace emojis with text equivalents
	@$(POETRY) run replace-emojis $(ARGS)

fix-bullets: ## Fix broken Markdown bullet points
	@$(POETRY) run replace-md-bullet-points $(ARGS)

# ----------------------------------------------------------------------
# Checks and reviewed edits (manuscripta 0.14.0 and 0.15.0)
# ----------------------------------------------------------------------
# None of these is a step of release-check; each is run when its subject
# changed. check-links fetches every outside link of the EPUBs in output/,
# so it needs the network: a dead link (404, 410, a host name that does
# not resolve) fails it, with ARGS="--strict" an unverified one too.
# kdp-description reads config/book-description.html, the HTML that goes
# into KDP's description field; kdp-description-fix converts that file in
# place. check-translation compares the Markdown files below $(MANUSCRIPT)
# with their original, which lies at a git ref (SOURCE_REF, for a book
# whose editions are branches) or in a directory (SOURCE_DIR); what
# differs on purpose goes into config/translation-check.yaml. apply-edits
# applies a reviewed list of replacements (EDITS, a JSON file, its paths
# from the repository root) and writes no file when one edit does not fit.

.PHONY: check-links kdp-description kdp-description-fix check-translation \
        apply-edits apply-edits-dry

check-links: ## Fetch every outside link of the EPUBs in output/ (build first: make ebook)
	@count=0; failed=0; \
	while IFS= read -r epub; do \
		count=$$((count + 1)); \
		echo "== $$epub"; \
		$(POETRY) run manuscripta-check-links $(ARGS) "$$epub" || failed=$$((failed + 1)); \
	done < <(find output -name "*.epub" 2>/dev/null | sort); \
	echo "EPUB files checked: $$count, failed: $$failed"; \
	if [ "$$count" -eq 0 ]; then echo "check-links: no EPUB in output/; run 'make ebook' first" >&2; exit 1; fi; \
	[ "$$failed" -eq 0 ]

kdp-description: ## Check config/book-description.html against what KDP takes
	@$(POETRY) run manuscripta-kdp-description --check $(ARGS)

kdp-description-fix: ## Convert config/book-description.html in place to what KDP takes
	@$(POETRY) run manuscripta-kdp-description --fix $(ARGS)

check-translation: ## Compare the manuscript with its original: SOURCE_REF=<git ref> or SOURCE_DIR=<directory>
	@if [ -z "$(SOURCE_REF)$(SOURCE_DIR)" ]; then \
		echo "check-translation: name the original with SOURCE_REF=<git ref> or SOURCE_DIR=<directory>" >&2; \
		exit 2; fi
	@$(POETRY) run manuscripta-check-translation \
		$(if $(SOURCE_REF),--source-ref "$(SOURCE_REF)") \
		$(if $(SOURCE_DIR),--source-dir "$(SOURCE_DIR)") \
		--root "$(MANUSCRIPT)" $(ARGS)

define _require_edits
	@if [ -z "$(EDITS)" ]; then \
		echo "apply-edits: name the list with EDITS=<JSON file>" >&2; \
		exit 2; fi
endef

apply-edits: ## Apply a reviewed list of replacements: EDITS=<JSON file>
	$(call _require_edits)
	@$(POETRY) run manuscripta-apply-edits "$(EDITS)" $(ARGS)

apply-edits-dry: ## Report whether every edit of EDITS=<JSON file> fits, and write nothing
	$(call _require_edits)
	@$(POETRY) run manuscripta-apply-edits --check "$(EDITS)" $(ARGS)

# ----------------------------------------------------------------------
# Manuscript Tools (provided by manuscript-tools)
# ----------------------------------------------------------------------

.PHONY: ms-check ms-check-strict ms-sanitize ms-sanitize-dry \
        ms-quotes ms-quotes-dry ms-format ms-format-dry \
        ms-metrics ms-validate ms-validate-fix

ms-check: ## Manuscript: core style checks
	@$(POETRY) run ms-check $(MANUSCRIPT)

ms-check-strict: ## Manuscript: all checks (filler, passive, sentence length)
	@$(POETRY) run ms-check $(MANUSCRIPT) --strict

ms-sanitize: ## Manuscript: sanitize with backup
	@$(POETRY) run ms-sanitize $(MANUSCRIPT) --backup

ms-sanitize-dry: ## Manuscript: preview sanitization
	@$(POETRY) run ms-sanitize $(MANUSCRIPT) --dry-run

# ms-quotes and its preview run the quote command of the book's language,
# the one fix-quotes runs (manuscripta), on the manuscript folder. The
# converter of manuscript-tools knows German marks only and none of the
# switches of that command.
# ms-quotes passes --backup, as ms-sanitize does and as the converter of
# manuscript-tools did by default: the command by itself writes <file>.bak
# only for a file Git does not track, and Git cannot give back the
# uncommitted text of a file it tracks.
ms-quotes: ## Manuscript: fix quotation marks in the book's language, with backup (the command of fix-quotes)
	@$(_quotes_command); $(POETRY) run "$$quotes" --backup $(MANUSCRIPT)

ms-quotes-dry: ## Manuscript: preview quotation mark fixes
	@$(_quotes_command); $(POETRY) run "$$quotes" --dry-run $(MANUSCRIPT)

ms-format: ## Manuscript: fix broken bold/italic formatting
	@$(POETRY) run ms-format $(MANUSCRIPT)

ms-format-dry: ## Manuscript: preview formatting fixes
	@$(POETRY) run ms-format $(MANUSCRIPT) --dry-run

ms-metrics: ## Manuscript: word counts and readability
	@$(POETRY) run ms-metrics $(MANUSCRIPT)

ms-validate: ## Manuscript: full pipeline (sanitize + check + readability)
	@$(POETRY) run ms-validate $(MANUSCRIPT)

# The second phase of ms-validate converts quotation marks with the German
# converter of manuscript-tools, and --fix lets it write; the pipeline has
# no option to leave the phase out (manuscript-tools#24). So the target
# runs for a German book only and stops for any other language before a
# file is written.
ms-validate-fix: ## Manuscript: full pipeline with auto-fix (German books only: its quote phase writes German marks)
	@$(_book_language); \
	if [ "$$lang" != "de" ]; then \
		echo "ms-validate-fix: the pipeline's quote phase writes German quotation marks and cannot be left out (manuscript-tools#24); this book's language is '$$lang'. Run its steps one by one: make ms-sanitize, make ms-quotes, make ms-format" >&2; \
		exit 2; \
	fi; \
	$(POETRY) run ms-validate $(MANUSCRIPT) --fix

# ----------------------------------------------------------------------
# Project Releases
# ----------------------------------------------------------------------

.PHONY: tag-message

tag-message: ## Interactive: Generate tag message file and (optionally) create tag
	@$(POETRY) run make-tag-message

# ----------------------------------------------------------------------
# Cleanup
# ----------------------------------------------------------------------

.PHONY: clean clean-venv clean-git-cache

clean: ## Remove output and cache artifacts
	@rm -rf output output_backup export.log || true
	@find . -type d -name "__pycache__" -prune -exec rm -rf {} + || true
	@rm -rf .mypy_cache .ruff_cache .coverage coverage.xml || true

clean-venv: ## Remove Poetry virtualenv
	@$(POETRY) env remove --all || true

clean-git-cache: ## Remove the git cache
	@$(POETRY) run clean-git-cache $(ARGS)

# ----------------------------------------------------------------------
# Markdown Quality (individual tools)
# ----------------------------------------------------------------------

.PHONY: mdlint mdlint-fix codespell codespell-fix

mdlint: ## Run markdownlint on all Markdown files
	@if command -v npx >/dev/null 2>&1; then \
		npx --yes markdownlint-cli@$(MDL_CLI_VER) "**/*.md"; \
	else \
		echo "markdownlint: npx not found - please install npm" >&2; \
	fi

mdlint-fix: ## Run markdownlint with auto-fix
	@$(call _run_markdownlint_fix)

codespell: ## Run codespell on manuscript
	@$(POETRY) run codespell $(MANUSCRIPT) --ignore-words=$(CODESPELL_IGNORE)

codespell-fix: ## Run codespell with auto-fix
	@$(POETRY) run codespell $(MANUSCRIPT) --ignore-words=$(CODESPELL_IGNORE) --write-changes

# ----------------------------------------------------------------------
# Quality & Hooks (combined)
# ----------------------------------------------------------------------

.PHONY: hooks fix lint precommit

hooks: ## Install or refresh pre-commit hooks
	@$(POETRY) run pre-commit install

fix: mdlint-fix codespell-fix ## Run all auto-fixes (markdownlint + codespell)

lint: mdlint codespell ## Run all linters (markdownlint + codespell)

precommit: ## Run all pre-commit hooks
	@$(POETRY) run pre-commit run -a

# ----------------------------------------------------------------------
# Release check
# ----------------------------------------------------------------------
# What the workflows check, as one local command, for the commit a release
# is cut from: every pre-commit hook on all files, the e-book, the print
# files the book has the input for (the interior always, the paperback
# cover when $(COVER_BACKGROUND) exists, the hardcover files when
# config/metadata.yaml also has hardcover_cover; make print-targets names
# them), and EPUBCheck on every EPUB in output/. It stops at the first step
# that fails, and it refuses a working tree with uncommitted changes,
# before the steps and after them (an export can rewrite a tracked file),
# since its result stands for a commit. See "Editions and Releases" in
# README.md.

.PHONY: epubcheck print-targets release-check

# EPUBCheck, the EPUB validator of the W3C: https://www.w3.org/publishing/epubcheck/
EPUBCHECK ?= epubcheck

define _require_epubcheck
	@command -v $(EPUBCHECK) >/dev/null 2>&1 || { \
		echo "epubcheck: command '$(EPUBCHECK)' not found; install EPUBCheck or name it with EPUBCHECK=<command>" >&2; \
		exit 1; }
endef

epubcheck: ## Validate every EPUB in output/ with EPUBCheck (build it first: make ebook)
	$(call _require_epubcheck)
	@count=0; failed=0; \
	while IFS= read -r epub; do \
		count=$$((count + 1)); \
		echo "== $$epub"; \
		$(EPUBCHECK) "$$epub" || failed=$$((failed + 1)); \
	done < <(find output -name "*.epub" 2>/dev/null | sort); \
	echo "EPUB files validated: $$count, with errors: $$failed"; \
	if [ "$$count" -eq 0 ]; then echo "epubcheck: no EPUB in output/; run 'make ebook' first" >&2; exit 1; fi; \
	[ "$$failed" -eq 0 ]

# The print targets this book has the input for: the interior always, the
# paperback cover when $(COVER_BACKGROUND) exists, the hardcover files when
# config/metadata.yaml also has the key hardcover_cover (read as YAML, so a
# quoted key counts; a missing, empty or unparsable file does not).
# A check that cannot run is no answer: when $(POETRY) cannot run python
# with PyYAML, the selection fails with a message instead of leaving the
# hardcover out.
# The selection stands here once: release-check runs this shell text, and
# the Export workflow asks make print-targets, so the local gate and the
# workflow cannot choose differently. It leaves its answer in $targets.
define _print_targets
targets="print-interior"; \
if [ -f "$(COVER_BACKGROUND)" ]; then \
	targets="paperback"; \
	if ! $(POETRY) run python -c "import yaml" >/dev/null 2>&1; then \
		echo "print-targets: cannot tell whether this book has a hardcover: $(POETRY) run python could not import yaml (make install sets that up)" >&2; \
		exit 2; \
	fi; \
	if $(POETRY) run python -c "import sys, yaml; sys.exit('hardcover_cover' not in (yaml.safe_load(open('config/metadata.yaml', encoding='utf-8')) or {}))" >/dev/null 2>&1; then targets="paperback hardcover"; fi; \
fi
endef

print-targets: ## Name the print targets this book has the input for
	@$(_print_targets); echo "$$targets"

release-check: ## Release gate for a commit: pre-commit on all files, e-book, print files, EPUBCheck
	@if [ -n "$$(git status --porcelain)" ]; then \
		echo "release-check: the working tree has uncommitted changes; commit them first, the result stands for a commit" >&2; \
		git status --short >&2; \
		exit 1; fi
	$(call _require_epubcheck)
	@$(_print_targets); \
	commit="$$(git rev-parse HEAD)"; \
	echo "release-check: commit $$commit" && \
	echo "release-check: pre-commit on all files" && $(MAKE) --no-print-directory precommit && \
	echo "release-check: make $$targets" && $(MAKE) --no-print-directory $$targets && \
	echo "release-check: EPUBCheck" && $(MAKE) --no-print-directory epubcheck && \
	if [ -n "$$(git status --porcelain)" ]; then \
		echo "release-check: the steps changed the working tree; the result does not stand for commit $$commit" >&2; \
		git status --short >&2; \
		exit 1; fi && \
	echo "release-check: passed for commit $$commit (pre-commit on all files, make $$targets, epubcheck)"
