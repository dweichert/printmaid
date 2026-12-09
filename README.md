# printmaid

Turn Markdown with **Mermaid** and **PlantUML** diagrams into a PDF, from the
macOS command line.

printmaid is a small Bash script around tools you install with Homebrew. It
hands your Markdown to [pandoc](https://pandoc.org), and a pandoc Lua filter
replaces diagram code blocks with images rendered by
[mermaid-cli](https://github.com/mermaid-js/mermaid-cli) and
[PlantUML](https://plantuml.com). There is no GUI, no Node project, no Docker.

```bash
printmaid design.md            # writes design.pdf
```

## Install

```bash
git clone https://github.com/dweichert/printmaid.git
cd printmaid
brew bundle                    # pandoc, typst, mermaid-cli, plantuml, librsvg
make install                   # ~/.local/bin/printmaid
```

`make install` needs no `sudo`. It installs to `~/.local` and tells you if
`~/.local/bin` is not in your `PATH` yet. Pick another place with
`make install PREFIX=/some/dir`. `/usr/local` belongs to root on Apple
silicon Macs and needs `sudo make install PREFIX=/usr/local`.

You need only what your documents use:

| Tool           | Needed for                             | Homebrew                         |
|----------------|----------------------------------------|----------------------------------|
| `pandoc`       | always                                 | `brew install pandoc`            |
| `typst`        | PDF engine (default if installed)      | `brew install typst`             |
| `xelatex` etc. | PDF engine, alternative to typst       | `brew install --cask basictex`   |
| `mmdc`         | ` ```mermaid ` blocks                  | `brew install mermaid-cli`       |
| Chrome         | ` ```mermaid ` blocks (mmdc needs it)  | `brew install --cask google-chrome` |
| `plantuml`     | ` ```plantuml ` / ` ```puml ` blocks   | `brew install plantuml`          |
| `rsvg-convert` | crisp vector PlantUML diagrams         | `brew install librsvg`           |

`printmaid --check` shows what is installed.

mermaid-cli renders through a headless Chrome, which Homebrew's `mermaid-cli`
does not include. printmaid uses an installed Google Chrome, Chromium,
Microsoft Edge or Brave. Set `PRINTMAID_CHROME` to the executable of another
Chromium-based browser. If you downloaded puppeteer's own browser
(`npx puppeteer browsers install chrome-headless-shell`) and have none of the
above, mmdc uses that.

Without `rsvg-convert`, PlantUML diagrams fall back to 300 dpi PNG (LaTeX)
or SVG (typst, where text spacing may look off).

## Usage

```
printmaid [options] INPUT.md [-- PANDOC_OPTIONS...]

  -o, --output FILE        PDF to write (default: INPUT with .pdf extension)
  -e, --engine ENGINE      typst, xelatex, lualatex or pdflatex
  -t, --theme THEME        Mermaid theme: default, neutral, dark, forest
  -c, --mermaid-config F   Mermaid JSON config file passed to mmdc
      --toc                Add a table of contents
      --open               Open the PDF when done
      --check              Show which dependencies are installed
```

Everything after `--` goes to pandoc unchanged:

```bash
printmaid notes.md -e xelatex -- -V papersize=a4 -V lang=de --number-sections
```

## Writing diagrams

A fenced code block with the language `mermaid`, `plantuml` or `puml` becomes
a diagram. Any other block stays code.

````markdown
```mermaid
flowchart LR
    A[Markdown] --> B[printmaid] --> C[(PDF)]
```

```plantuml
Alice -> Bob: Hello
```
````

`@startuml` / `@enduml` may be left out. Use pandoc's attribute syntax for a
caption, an id to link to, or a size:

````markdown
```{.mermaid #fig-flow caption="The **build** flow" width=60%}
flowchart TD
    A --> B
```
````

The id makes the figure a link target: `[the build flow](#fig-flow)`.

Front matter can set the Mermaid options for one document:

```yaml
---
title: Architecture
mermaid-theme: neutral
mermaid-config: mermaid.json
---
```

## How it works

1. `bin/printmaid` checks the dependencies the document needs and calls pandoc.
2. `share/printmaid/diagrams.lua` renders each diagram block and puts the
   image into pandoc's media bag, as vector PDF where it can.
3. pandoc builds the PDF with typst or LaTeX.

The Lua filter also works without the wrapper (for Mermaid, pass a
puppeteer config with `PRINTMAID_PUPPETEER_CONFIG` if mmdc cannot find
Chrome):

```bash
pandoc doc.md --lua-filter share/printmaid/diagrams.lua --pdf-engine=typst -o doc.pdf
```

## Development

```bash
make test       # stubs mmdc and plantuml, needs pandoc and a PDF engine
make lint       # shellcheck
make example    # renders examples/example.md and opens it
```

`PRINTMAID_REAL_TOOLS=1 make test` runs the tests against the real mmdc and
PlantUML.

## License

[MIT](LICENSE)
