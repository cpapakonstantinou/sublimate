# Slab waveguide notes

A core of index $n_1$ between claddings of index $n_2 < n_1$ guides light by **total internal reflection**. The field of a *TE* mode obeys

$$
\frac{d^2 E_y}{dx^2} + \left( k_0^2 n^2(x) - \beta^2 \right) E_y = 0
$$

The effective index $n_{\mathrm{eff}} = \beta / k_0$ lies between $n_2$ and $n_1$. `modes.lua` computes it for silicon nitride in silica, 800 nm thick, at 1550 nm:

![Ray picture of the TE0 mode](waveguide.svg)

| Mode | Effective index | Power in the core |
|------|----------------:|------------------:|
| TE0  | 1.8836 | 92 % |
| TE1  | 1.5613 | 59 % |

- [x] Derive the mode condition
- [ ] Add the TM modes
