# latexmk + TLATeX: typeset TLA+ in LaTeX papers automatically

A single `latexmkrc` file that lets you write TLA+ directly in your LaTeX paper
inside `\begin{tla} ... \end{tla}` blocks, and have it pretty-printed by
[TLATeX](https://lamport.org/tla/tools.html) every time you
build. You keep running plain `latexmk`, or just hit save in VS Code.

Your source file is **never modified**. The typeset TLA+ goes into a generated
copy, and that copy is compiled so that the output still has your file's name.

Your main file can have any name; see
[Which file gets built](#which-file-gets-built). In this README, `<name>` stands
for that name without `.tex`. For a paper in `spec-paper.tex`, `<name>.pdf`
means `spec-paper.pdf` and `<name>_tla.tex` means `spec-paper_tla.tex`.

---

## Why

TLATeX's LaTeX mode is the standard way to put nicely formatted TLA+ into a
paper, but using it by hand is awkward:

- **It rewrites your source file.** By default TLATeX inserts the generated
  typesetting (a `tlatex` environment full of low-level LaTeX) after every
  `tla` block in your `.tex` file. Your source fills up with machine-generated
  code that shows up in every `git diff`.
- **You have to remember an extra step.** You need to run TLATeX, then LaTeX, in
  the right order, every time you change a spec.
- **It depends on the previous LaTeX run.** TLATeX reads the column width of
  each `tla` block from the LaTeX log, so it has to be run after LaTeX has
  produced one.
- **It fights with editors that build on save.** If a build step rewrites a
  file the editor is watching, the editor starts another build, which
  rewrites the file again, and so on.

This `latexmkrc` handles all of that inside latexmk, so building the paper is a
single command again.

## What it does

latexmk automatically reads a file called `latexmkrc` from the current folder
when it starts. Each time you run `latexmk`, this one does the following before
any LaTeX runs:

1. **Works out which file is the paper** (see
   [Which file gets built](#which-file-gets-built)).
2. **Checks for TLA+.** It looks for a `\begin{tla}` line in `<name>.tex`
   (lines commented out with `%` are ignored). If there is none, it skips
   TLATeX completely, so Java isn't needed for papers without TLA+.
3. **Runs TLATeX on a copy.** It runs
   `java -cp <path to tla2tools.jar> tla2tex.TeX -out <name>_tla_new <name>.tex`, which
   writes the typeset version to a scratch file instead of overwriting
   `<name>.tex`. Before that, it copies `<name>.log` from the last build to the
   location where TLATeX expects it, so TLATeX can use the column widths.
   Afterwards it deletes the `tlatex.*` scratch files TLATeX leaves behind.
4. **Marks the copy as a non-root file.** It adds `% !TEX root = <name>.tex` as
   the first line of the copy, so VS Code never tries to build the generated
   file on its own.
5. **Updates `<name>_tla.tex` only if something changed.** If the new output is
   identical to the existing `<name>_tla.tex`, the file is left alone and its
   timestamp doesn't change. This prevents rebuild loops in editors that watch
   files.
6. **Compiles the copy under the original name.** pdflatex is run as
   `pdflatex -jobname=<name> <name>_tla.tex`, so you get `<name>.pdf`,
   `<name>.aux`, `<name>.log` and so on, exactly as if you had compiled
   `<name>.tex` directly.

It also:

- **Fails safe.** If `tla2tools.jar` can't be found or TLATeX exits with an
  error, it prints a warning and compiles `<name>.tex` unchanged. The paper still
  builds, but the TLA+ blocks are missing from the PDF.
- **Migrates old projects.** latexmk records what it compiled in
  `<name>.fdb_latexmk`. If that record comes from a build that didn't use
  `<name>_tla.tex` (for example from before you added this file), latexmk would
  think `<name>.pdf` is up to date and do nothing. The rc file detects this and
  deletes the record once, so the next build starts from scratch.
- **Cleans up after itself.** `latexmk -c` also removes `<name>_tla.tex`, and no
  regeneration happens while cleaning.

## Requirements

- **A TeX distribution with `latexmk`, `pdflatex` and `latex`**, such as
  TeX Live, MacTeX or MiKTeX. TLATeX runs `latex` itself to measure the
  formulas. latexmk is a Perl script, so Perl is needed too. TeX Live and MacTeX
  include it; on Windows with MiKTeX you may need to install
  [Strawberry Perl](https://strawberryperl.com/).
- **Java**, to run TLATeX.
- **`tla2tools.jar`**, which contains TLATeX. Download it from the
  [TLA+ releases page](https://github.com/tlaplus/tlaplus/releases), or use the
  copy that comes with the TLA+ Toolbox.
- **`tlatex.sty`**, the LaTeX package that defines the `tla` and `tlatex`
  environments. It is inside `tla2tools.jar` (see step 3 below).

## Setup

### 1. Copy `latexmkrc` next to your paper

```
my-paper/
├── latexmkrc
└── <name>.tex
```

The file must be named exactly `latexmkrc` (or `.latexmkrc`) and be in the same
folder as your main `.tex` file.

### 2. Make `java`, `latex` and `tla2tools.jar` findable

The build needs three things it looks up on its own:

| What | How it is found |
| --- | --- |
| `java` | your `PATH` |
| `latex`, `pdflatex`, `latexmk` | your `PATH` |
| `tla2tools.jar` | the `TLA2TOOLS` environment variable (or one of the alternatives below) |

#### Check `java` and `latex`

Open a new terminal and run:

```sh
java -version
latex --version
latexmk --version
```

If all three print a version, you're done with this part. TeX distributions and
Java installers normally add themselves to `PATH`. If one of them says
"command not found", add its `bin` folder to `PATH`: on macOS/Linux with a line
like `export PATH="/path/to/bin:$PATH"` in `~/.zshrc` or `~/.bashrc`; on Windows
under *Edit environment variables for your account* → `Path` → *Edit* → *New*.

#### Point `TLA2TOOLS` at `tla2tools.jar`

A `.jar` file isn't a program you can put on `PATH` and run by name. Java
loads it from a path you give it. So instead of `PATH`, the rc file reads the
jar's location from an environment variable called `TLA2TOOLS`. Put the jar
somewhere permanent (for example `~/tools/tla2tools.jar`) and set the variable
to its full path.

**macOS (zsh, the default shell).** Add this line to `~/.zshrc`:

```sh
export TLA2TOOLS="$HOME/tools/tla2tools.jar"
```

**Linux (bash).** Add the same line to `~/.bashrc`. With fish, run
`set -Ux TLA2TOOLS ~/tools/tla2tools.jar` once instead.

**Windows (PowerShell).**

```powershell
[Environment]::SetEnvironmentVariable("TLA2TOOLS", "C:\tools\tla2tools.jar", "User")
```

Or without a terminal: Start → search *environment variables* → *Edit
environment variables for your account* → *New…*, with name `TLA2TOOLS` and
value `C:\tools\tla2tools.jar`.

Then **open a new terminal** (and quit and reopen VS Code, all windows) so the
variable is picked up. To check it, run:

```sh
java -cp "$TLA2TOOLS" tla2tex.TeX -help       # macOS / Linux
```

```powershell
java -cp $env:TLA2TOOLS tla2tex.TeX -help     # Windows PowerShell
```

This should print TLATeX's usage text.

#### Alternatives to `TLA2TOOLS`

The rc file looks for the jar in this order and uses the first one it finds:

1. The `$tla_jar` setting at the top of `latexmkrc`, if you fill it in:
   ```perl
   my $tla_jar = '/Users/me/tools/tla2tools.jar';
   ```
   Handy if you don't want to touch your environment, but the path then lives
   in the project, so it won't work as-is for co-authors.
2. The `TLA2TOOLS` environment variable.
3. A `tla2tools.jar` entry in the `CLASSPATH` environment variable. If you
   already set up TLATeX the way its own documentation describes (jar on
   `CLASSPATH`), this works without any further setup.

#### Optional: a `tla2tex` command for running TLATeX by hand

The build doesn't need this, but if you also want to run TLATeX yourself from
any folder (for example to pretty-print a `.tla` file), you can put a small
wrapper on your `PATH`.

macOS / Linux: save this as `~/bin/tla2tex`, run `chmod +x ~/bin/tla2tex`, and
make sure `~/bin` is on your `PATH`:

```sh
#!/bin/sh
exec java -cp "$TLA2TOOLS" tla2tex.TLA "$@"
```

Windows: save this as `tla2tex.bat` in a folder that is on your `Path`:

```bat
@java -cp "%TLA2TOOLS%" tla2tex.TLA %*
```

Then `tla2tex Spec.tla` typesets a whole module into `Spec.dvi`, and
`tla2tex -latexCommand pdflatex Spec.tla` gives you `Spec.pdf` instead. To
process a LaTeX file with `tla` blocks by hand, use `tla2tex.TeX` instead of
`tla2tex.TLA` in the wrapper.

### 3. Make `tlatex.sty` available and load it

Load the package in your preamble:

```latex
\usepackage{tlatex}
```

and put a copy of `tlatex.sty` next to your paper, or install it once for all
your documents (see the next section). It is stored inside `tla2tools.jar` (a
jar is a zip file) at `tla2tex/tlatex.sty`:

```sh
unzip -j "$TLA2TOOLS" tla2tex/tlatex.sty               # macOS / Linux
```

```powershell
tar -xf $env:TLA2TOOLS tla2tex/tlatex.sty; move tla2tex\tlatex.sty .   # Windows
```

Commit `tlatex.sty` with your paper so co-authors and build servers have it
too.

#### Optional: add `tlatex.sty` to your LaTeX path

If you write several papers with TLA+, you can install `tlatex.sty` once in
your personal TeX folder instead of copying it into every project. LaTeX then
finds it from any folder, just like a package from your TeX distribution. This
covers both your own build and the `latex` run TLATeX does internally.

A copy next to a paper still takes priority over the installed one, so you can
keep committing `tlatex.sty` in shared repositories for co-authors and build
servers that don't have it installed.

**TeX Live and MacTeX (macOS, Linux, Windows).** Your personal TeX folder is
called `TEXMFHOME`. It is usually `~/Library/texmf` on macOS, `~/texmf` on Linux
and `%USERPROFILE%\texmf` on Windows; `kpsewhich` tells you for sure. Packages go
in its `tex/latex/` subfolder:

```sh
# macOS / Linux
dir="$(kpsewhich -var-value TEXMFHOME)/tex/latex/tlatex"
mkdir -p "$dir"
unzip -jo "$TLA2TOOLS" tla2tex/tlatex.sty -d "$dir"
```

```powershell
# Windows (PowerShell)
$dir = "$(kpsewhich -var-value TEXMFHOME)/tex/latex/tlatex"
New-Item -ItemType Directory -Force $dir | Out-Null
tar -xf $env:TLA2TOOLS -C $dir --strip-components=1 tla2tex/tlatex.sty
```

No further step is needed: TeX Live searches `TEXMFHOME` directly.

**MiKTeX (Windows).** MiKTeX only searches folders you register with it:

1. Create a folder such as `C:\Users\<you>\texmf\tex\latex\tlatex` and put
   `tlatex.sty` in it (the `tar` command above works with that folder as
   `$dir`).
2. Open MiKTeX Console → *Settings* → *Directories*, click **+**, and add the
   top folder, `C:\Users\<you>\texmf`.
3. Choose *Tasks* → *Refresh file name database* (or run
   `initexmf --update-fndb`).

**Check that it worked.** From any folder, run:

```sh
kpsewhich tlatex.sty
```

It should print the path of the installed file. If it prints nothing, LaTeX
can't find it.

**Alternative: the `TEXINPUTS` variable.** If you'd rather keep `tlatex.sty`
in a folder of your choice, add that folder to the `TEXINPUTS` environment
variable, for example in `~/.zshrc` or `~/.bashrc`:

```sh
export TEXINPUTS="$HOME/tex-styles:"
```

The trailing `:` matters. It means "and then the usual places". Without it,
LaTeX can't find its standard packages any more. On Windows, use `;` instead of
`:`.

**When you update `tla2tools.jar`**, extract `tlatex.sty` again, so the style
file matches the TLATeX version that generates the typesetting.

### 4. Write TLA+ in your paper

```latex
\documentclass{article}
\usepackage{tlatex}

\begin{document}

The counter starts at zero and only ever increases:

\begin{tla}
Init == x = 0
Next == x' = x + 1
\end{tla}

\end{document}
```

Each `\begin{tla}` must be on its own line (indentation is fine). Write plain
ASCII TLA+ inside the block. TLATeX takes care of the symbols and alignment.

For everything else you can do in these blocks, such as PlusCal (`pcal`
environments), shaded comments, or blocks TLATeX should skip (`notla`), see
[TLATeX's manual for LaTeX documents](https://lamport.org/tla/texinfo.txt).

## Usage

### Command line

From the folder that contains your paper:

```sh
latexmk          # build the PDF
latexmk -c       # remove auxiliary files and <name>_tla.tex
latexmk -C       # same as -c, but also removes the PDF
```

A normal build prints one of these lines before LaTeX starts:

```
latexmkrc: updated <name>_tla.tex      # TLA+ or text changed, will recompile
latexmkrc: <name>_tla.tex is up to date
```

### VS Code (LaTeX Workshop)

No configuration is needed. LaTeX Workshop's default recipe runs `latexmk` in
the folder of your root file, and latexmk picks up `latexmkrc` automatically.

1. Open the folder that contains your paper.
2. Edit `<name>.tex` and save. LaTeX Workshop builds it, and the PDF viewer shows
   `<name>.pdf` with the TLA+ typeset.

Always edit `<name>.tex`. `<name>_tla.tex` is regenerated on every build, so any
change you make to it is lost.

### Which file gets built

Nothing in `latexmkrc` is tied to a particular file name. The paper is chosen
like this:

1. **A file named on the command line**, e.g. `latexmk paper.tex` or
   `latexmk paper`. This is also what LaTeX Workshop does.
2. **Otherwise, the `$main` setting** at the top of `latexmkrc`, if you fill it
   in. For example, for a paper in `paper.tex`:
   ```perl
   my $main = 'paper.tex';     # 'paper' works too
   ```
3. **Otherwise, the only `.tex` file in the folder that contains
   `\documentclass`.** Generated `*_tla.tex` files and TLATeX's `tlatex.tex`
   don't count, and neither do chapter files pulled in with `\input`, since
   they have no `\documentclass`.

If step 3 finds several candidates, latexmk stops with:

```
latexmkrc: several main .tex files found (notes.tex paper.tex).
Run `latexmk <file>.tex`, or set $main at the top of latexmkrc.
```

Do what it says: name the file on the command line, or set `$main` once.

Running latexmk on a generated file (`latexmk <name>_tla.tex`) builds
`<name>.tex` instead.

### Files it creates

| File | What it is | Commit it? |
| --- | --- | --- |
| `<name>_tla.tex` | `<name>.tex` with the TLATeX output inserted. This is the file pdflatex actually compiles. | No |
| `<name>_tla_new.*`, `tlatex.*` (except `tlatex.sty`) | Scratch files from TLATeX. Deleted at the end of each run. | No |
| `<name>.pdf`, `<name>.aux`, `<name>.log`, … | The usual LaTeX output, named after your paper. | Usually not |

Suggested `.gitignore` entries:

```gitignore
*_tla.tex
*_tla_new.*
*.aux
*.log
*.fdb_latexmk
*.fls
*.synctex.gz
```

## Troubleshooting

**`latexmkrc: tla2tools.jar not found (set TLA2TOOLS), TLA+ blocks will be missing`**
None of the jar lookups found anything. See
[step 2](#point-tla2tools-at-tla2toolsjar). If it works in a terminal but not in
VS Code, quit VS Code completely and reopen it.

**`latexmkrc: /some/path/tla2tools.jar not found, TLA+ blocks will be missing`**
`TLA2TOOLS` (or `$tla_jar`) is set, but there's no file at that path. Check for
typos, and use a full path rather than one starting with `~` on Windows.

**`latexmkrc: TLATeX failed, TLA+ blocks will be missing`**
Java ran, but TLATeX exited with an error. Its own message is printed just
above this line. Common causes are `java` being unable to run the jar or
`latex` not being on `PATH`. TLA+ syntax errors usually don't cause this:
TLATeX formats what you wrote as best it can, so check the PDF.

**`latexmkrc: several main .tex files found (...)`**
See [Which file gets built](#which-file-gets-built).

**`latexmkrc: no .tex file with \documentclass found in this folder.`**
You're running latexmk in the wrong folder, or your main file's
`\documentclass` line is commented out.

**The TLA+ alignment or line breaks look off after changing the layout**
TLATeX uses the column widths from the previous build's `<name>.log`. After you
add a `tla` block for the first time, or change the page or column width, build
once more.

**`! LaTeX Error: File 'tlatex.sty' not found.`**
Put a copy next to your paper (see
[step 3](#3-make-tlatexsty-available-and-load-it)) or install it in your TeX
path (see [Optional: add `tlatex.sty` to your LaTeX path](#optional-add-tlatexsty-to-your-latex-path)).
Run `kpsewhich tlatex.sty` to see whether LaTeX can find it.

**latexmk says "Nothing to do" although `<name>.tex` changed**
This should be handled by the stale-record check. If it still happens, run
`latexmk -C` and build again.

**Error line numbers don't match `<name>.tex`**
pdflatex compiles `<name>_tla.tex`, which has one extra line at the top and the
TLATeX output after each `tla` block. Line numbers in errors refer to that file.
Open `<name>_tla.tex` to find the spot, then fix it in `<name>.tex`.

## Limitations

- **TLA+ blocks must be in the main file.** Only the main `.tex` file is checked
  and processed. `tla` blocks in files pulled in with `\input` or `\include`
  are not typeset. Those files are still included in the PDF as usual.
- **Don't use `latexmk -pvc`.** latexmk reads `latexmkrc` only once, when it
  starts, and in `-pvc` mode it watches `<name>_tla.tex` rather than
  `<name>.tex`. Each build has to be a fresh `latexmk` run, which is what the
  command line and LaTeX Workshop's build-on-save do.
- **Build in the source folder.** The rc file reads `<name>.log` and writes
  `<name>_tla.tex` in the current folder. Options that move the output elsewhere
  (`-outdir`, `-auxdir`) are not supported.
- **pdflatex only.** `$pdf_mode = 1` selects pdflatex. Switching to XeLaTeX or
  LuaLaTeX would also need a matching `$xelatex` or `$lualatex` line using the
  same `-jobname` approach.
- **SyncTeX points to the generated file.** Jumping between the PDF and the
  source (forward and inverse search) uses positions in `<name>_tla.tex`, not
  `<name>.tex`.
- **A file named `tlatex.tex` in your folder will be deleted** whenever TLATeX
  runs, since TLATeX itself uses that name for scratch files.
