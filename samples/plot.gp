# Silicon nitride core in silica, 0.8 um thick; indices from modes.lua
k0 = 2*pi/1.55
a = 0.4
kappa(n) = k0*sqrt(1.996**2 - n**2)
gamma_(n) = k0*sqrt(n**2 - 1.444**2)
even(x, n) = abs(x) < a ? cos(kappa(n)*x) : cos(kappa(n)*a)*exp(-gamma_(n)*(abs(x) - a))
odd(x, n) = abs(x) < a ? sin(kappa(n)*x) : sgn(x)*sin(kappa(n)*a)*exp(-gamma_(n)*(abs(x) - a))

set title "TE modes of a slab waveguide at 1550 nm"
set xlabel "x (um)"
set ylabel "field (peak = 1)"
set key top left
set samples 500
set object 1 rectangle from -a, graph 0 to a, graph 1 fillcolor rgb "#dddddd" fillstyle solid noborder behind
plot [-1.5:1.5] [-1.2:1.2] even(x, 1.8836) lw 2 title "TE0", odd(x, 1.5613) lw 2 title "TE1"
