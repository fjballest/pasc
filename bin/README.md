# bin: project scripts

Copies of the generic scripts in `~/bin` that this project uses, so it is
self-contained. The copies in `~/bin` are the canonical ones (manual pages
in `~/man`); refresh this one with `cp ~/bin/md2pdf bin/`, once that one
has the option `-n`, so far only here.

## md2pdf [-n] [file.md | dir]...   or   md2pdf [-n] file.md file.pdf

Make PDFs from Markdown: `file.md` gives `file.pdf` next to it, a dir a
PDF for each `*.md` in it. Each PDF has a table of contents after the title
(`##` and `###`, with page numbers), page numbers at the foot, and the
headings as its outline (bookmarks). Links to `x.md` beside it go to
`x.pdf`. A code span naming a file of the project or a Python def, class or
global in it links to it as an acme address relative to the PDF
(`../pasclib/vm.py:/^class.VM[(:]/`, `.` for a space), so B3 on it in apdf
opens the source there; all relative links stay relative. With `-n` code spans
get no links to the source, as in the user guide.

It needs markdown-it-py, mdit-py-plugins and WeasyPrint (installed once with
`pip install --user`) and the Pango library. `docs/build.sh` uses it for the
documents in `docs/`.
