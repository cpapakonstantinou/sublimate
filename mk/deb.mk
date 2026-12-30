# make deb: a binary package for this machine's architecture and for systems
# with at least its glibc. It brings its own Neovim and kitty in
# /usr/lib/sublimate, next to any that the system has. When ./configure chose
# those of the system, the package depends on them instead.

MAINTAINER ?= Sublimate <root@localhost>
DEB_ARCH    = $(shell dpkg --print-architecture)
DEB_ROOT   := $(BUILD)/deb
DEB         = $(BUILD)/sublimate_$(VERSION)_$(DEB_ARCH).deb

deb: build
	@rm -rf "$(DEB_ROOT)"
	@VERSION="$(VERSION)" sh libexec/place install "$(TREE)" /usr "$(DEB_ROOT)"
	@SYSTEM_KITTY="$(SYSTEM_KITTY)" SYSTEM_NVIM="$(SYSTEM_NVIM)" MIN_KITTY="$(MIN_KITTY)" MIN_NVIM="$(MIN_NVIM)" \
	  sh libexec/deb "$(DEB_ROOT)" "$(VERSION)" "$(DEB_ARCH)" "$(MAINTAINER)"
	@dpkg-deb --root-owner-group --build "$(DEB_ROOT)" "$(DEB)" >/dev/null
	@echo "sublimate: wrote $(DEB)" >&2
