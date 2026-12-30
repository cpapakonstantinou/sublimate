# Makes the "module" command available in bash, if this system has one.
if ! type module >/dev/null 2>&1; then
  for f in "${LMOD_PKG:-/none}/init/bash" "${MODULESHOME:-/none}/init/bash" \
    /etc/profile.d/lmod.sh /etc/profile.d/modules.sh /etc/profile.d/z00_lmod.sh /sw/etc/profile/profile.sh \
    /usr/share/lmod/lmod/init/bash /usr/share/Modules/init/bash /usr/share/modules/init/bash; do
    if [ -r "$f" ]; then
      . "$f" >/dev/null 2>&1
      type module >/dev/null 2>&1 && break
    fi
  done
  unset f
fi
