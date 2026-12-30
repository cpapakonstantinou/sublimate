# Modules for Sublimate on Jean Zay.
# To use it, copy it to ~/.config/sublimate/user/modules.sh. See sublimate(5).
# Checked on jean-zay2, December 2026. Graphviz is part of the system.

# _want PROGRAM MODULE loads MODULE unless PROGRAM is there already.
_want() { command -v "$1" >/dev/null 2>&1 || module load "$2" >/dev/null 2>&1; }

_want magick imagemagick   # pictures and equations
_want gnuplot gnuplot
# LaTeX preview also needs pdftoppm, which was not found:
# _want pdflatex texlive

unset -f _want
