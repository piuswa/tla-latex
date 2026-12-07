# latexmkrc: typeset TLA+ in a LaTeX paper with TLATeX, without touching it.
#
# latexmk reads this file automatically when it runs in this folder, so
# VS Code (LaTeX Workshop) picks it up without any extra settings.
#
# The main .tex file is never modified. TLATeX writes a copy with the typeset
# TLA+ to <name>_tla.tex, and that copy is compiled under the original job
# name, so the output is still <name>.pdf (and <name>.aux, <name>.log, ...).

# ---- settings --------------------------------------------------------------

# Main .tex file of the paper, e.g. 'paper.tex'. Leave empty to use the only
# .tex file in this folder that contains \documentclass. Either way, a file
# named on the command line (`latexmk other.tex`) takes priority.
my $main = '';

# Path to tla2tools.jar. Leave empty to use the TLA2TOOLS environment variable,
# or else a tla2tools.jar listed in the CLASSPATH environment variable.
my $tla_jar = '';

# ---------------------------------------------------------------------------

$pdf_mode = 1;                    # build the PDF with pdflatex

use File::Copy     qw(copy);
use File::Compare  qw(compare);
use File::Basename qw(basename);

my ($name, $gen, $scratch);

$main     = file_from_command_line() || $main || find_single_main_file();
$tla_jar ||= find_tla_jar();

if ($main) {
    $main .= '.tex' unless $main =~ /\.tex$/;
    ($name = $main) =~ s/\.tex$//;
    $gen     = "${name}_tla";       # generated file that is actually compiled
    $scratch = "${name}_tla_new";   # TLATeX writes here first

    @default_files = ($main);       # what plain `latexmk` builds

    # compile the generated file, but name everything after the main file
    $pdflatex = qq{pdflatex %O -jobname="$name" "$gen.tex"};

    # `latexmk -c` also removes the generated file
    $clean_ext = "%R_tla.tex";

    redirect_generated_args();
}

# A .tex file named on the command line: `latexmk paper.tex`, `latexmk paper`,
# or the full path that LaTeX Workshop passes.
sub file_from_command_line {
    my @args = @ARGV;
    while (defined(my $arg = shift @args)) {
        if ($arg =~ /^--?[er]$/) { shift @args; next }   # -e <code>, -r <file>
        next if $arg =~ /^-/;
        (my $base = basename($arg)) =~ s/\.tex$//;
        $base =~ s/_tla(_new)?$//;    # never treat the generated file as the paper
        return "$base.tex" if -e "$base.tex";
    }
    return '';
}

# The only .tex file in this folder with a \documentclass line, not counting
# our generated files and tlatex.tex (a scratch file TLATeX leaves behind).
sub find_single_main_file {
    my @found = grep { !/_tla(_new)?\.tex$/ && $_ ne 'tlatex.tex'
                       && file_has_line($_, qr/^\s*\\documentclass/) }
                glob('*.tex');
    return $found[0] if @found == 1;

    # Stop rather than let latexmk build every .tex file in the folder.
    die @found
        ? "latexmkrc: several main .tex files found (@found).\n"
          . "Run `latexmk <file>.tex`, or set \$main at the top of latexmkrc.\n"
        : "latexmkrc: no .tex file with \\documentclass found in this folder.\n";
}

# If latexmk was called on the generated file (`latexmk paper_tla.tex`),
# build the main file instead, so latexmk looks for paper.pdf, not
# paper_tla.pdf.
sub redirect_generated_args {
    for (my $i = 0; $i < @ARGV; $i++) {
        if ($ARGV[$i] =~ /^--?[er]$/) { $i++; next }
        next if $ARGV[$i] =~ /^-/;
        $ARGV[$i] =~ s/_tla(?:_new)?((?:\.tex)?)$/$1/;
    }
}

# Where is tla2tools.jar?
sub find_tla_jar {
    return $ENV{TLA2TOOLS} if $ENV{TLA2TOOLS};
    my $sep = $^O eq 'MSWin32' ? ';' : ':';
    for my $entry (split /\Q$sep\E/, $ENV{CLASSPATH} // '') {
        return $entry if basename($entry) =~ /^tla2tools\.jar$/i && -e $entry;
    }
    return '';
}

sub file_has_line {
    my ($file, $re) = @_;
    open(my $fh, '<', $file) or return 0;
    while (my $line = <$fh>) {
        return 1 if $line =~ $re;
    }
    return 0;
}

# Write <name>_tla.tex. It is only replaced when its content changes, so its
# timestamp stays the same otherwise and editors that rebuild on file
# changes (VS Code) don't loop.
sub make_generated_file {
    # ignores commented-out blocks
    if (!file_has_line($main, qr/^\s*\\begin\{tla\}/)) {
        copy($main, "$scratch.tex") or return warn "latexmkrc: could not copy $main\n";
    } elsif (!$tla_jar || !-e $tla_jar) {
        warn $tla_jar
            ? "latexmkrc: $tla_jar not found, TLA+ blocks will be missing\n"
            : "latexmkrc: tla2tools.jar not found (set TLA2TOOLS), TLA+ blocks will be missing\n";
        copy($main, "$scratch.tex") or return;
    } else {
        # TLATeX's -out crashes ("Error while renaming files") if the output
        # file does not exist yet, so create it empty first
        open(my $fh, '>', "$scratch.tex") and close $fh;
        # TLATeX reads the column width of each tla block from the LaTeX log
        # of its output file; that is <name>.log from the last build
        copy("$name.log", "$scratch.log") if -e "$name.log";

        my $failed = system('java', '-cp', $tla_jar, 'tla2tex.TeX', '-out', $scratch, $main) != 0;
        # scratch files from the LaTeX run TLATeX does internally
        unlink map { "tlatex.$_" } qw(tex aux dvi log);
        if ($failed) {
            warn "latexmkrc: TLATeX failed, TLA+ blocks will be missing\n";
            copy($main, "$scratch.tex") or return;
        }
    }

    # tell VS Code that the real root file is the main file, so it never tries
    # to build <name>_tla.tex on its own
    prepend_line("$scratch.tex", "% !TEX root = $main\n");

    if (!-e "$gen.tex" || compare("$scratch.tex", "$gen.tex") == 1) {
        rename("$scratch.tex", "$gen.tex") or warn "latexmkrc: could not write $gen.tex\n";
        print "latexmkrc: updated $gen.tex\n";
    } else {
        print "latexmkrc: $gen.tex is up to date\n";
    }
    unlink "$scratch.tex", "$scratch.old", "$scratch.new", "$scratch.log";
}

sub prepend_line {
    my ($file, $line) = @_;
    open(my $in, '<', $file) or return;
    my @lines = <$in>;
    close $in;
    open(my $out, '>', $file) or return;
    print $out $line, @lines;
    close $out;
}

# latexmk remembers what it compiled in <name>.fdb_latexmk. If that record is
# from a build that did not use <name>_tla.tex yet (e.g. from before this
# setup), latexmk thinks the PDF is up to date and does nothing. Forget the
# record in that case, so the next build starts from scratch once.
sub drop_stale_record {
    my $fdb = "$name.fdb_latexmk";
    return unless -e $fdb;
    open(my $fh, '<', $fdb) or return;
    my $uses_gen = grep { /\Q$gen.tex\E/ } <$fh>;
    close $fh;
    if (!$uses_gen) {
        print "latexmkrc: old build record found, rebuilding from scratch\n";
        unlink $fdb;
    }
}

# don't regenerate when latexmk is only cleaning up (-c / -C / -CA)
my $cleaning = grep { /^--?c(a)?$/i } @ARGV;
if (!$cleaning && $main && -e $main) {
    make_generated_file();
    drop_stale_record();
}
