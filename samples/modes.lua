-- TE modes of a symmetric slab waveguide: silicon nitride in silica.
local wavelength, thickness = 1.55, 0.8 -- micrometres
local core, cladding = 1.996, 1.444     -- refractive indices at 1550 nm
local k0 = 2 * math.pi / wavelength

-- Zero where the field repeats itself after one round trip across the core.
local function mismatch(neff, m)
  local kappa = k0 * math.sqrt(core ^ 2 - neff ^ 2)
  local gamma = k0 * math.sqrt(neff ^ 2 - cladding ^ 2)
  return kappa * thickness - m * math.pi - 2 * math.atan(gamma / kappa)
end

local m = 0
while mismatch(cladding, m) > 0 do
  local low, high = cladding, core
  for _ = 1, 50 do
    local middle = (low + high) / 2
    if mismatch(middle, m) > 0 then low = middle else high = middle end
  end
  print(('TE%d  neff = %.4f'):format(m, low))
  m = m + 1
end
