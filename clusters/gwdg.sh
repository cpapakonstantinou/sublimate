# Modules for Sublimate on the GWDG clusters (Emmy, Grete).
# To use it, copy it to ~/.config/sublimate/user/modules.sh. See sublimate(5).
# Checked on glogin11, December 2026, software revision 25.04.

# _want PROGRAM MODULE loads MODULE unless PROGRAM is there already.
_want() { command -v "$1" >/dev/null 2>&1 || module load "$2" >/dev/null 2>&1; }

_want magick imagemagick   # pictures and equations

# gnuplot appears only after a compiler is loaded. A compiler that you loaded
# yourself is kept.
if ! command -v gnuplot >/dev/null 2>&1; then
  case ":${LOADEDMODULES:-}:" in
  *:gcc/* | *:intel* | *:nvhpc* | *:aocc*) ;;
  *) module load gcc >/dev/null 2>&1 ;;
  esac
  _want gnuplot gnuplot
fi

_want java openjdk         # only needed for PlantUML
# Not available as modules: LaTeX, pdftoppm, Graphviz.

unset -f _want
