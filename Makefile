# ./configure                   optional: --prefix, --with-system-kitty, ...
# make                          build into build/
# make install                  install for all users, in /usr/local
# make install PREFIX=~/.local  install for one user, without root
# make uninstall                leaves the files in home folders alone
# make versions                 list the programs and plugins, and what is newer
# make update [NAME=...]        move them to newer versions
# make deb                      write build/sublimate_VERSION_ARCH.deb
# make pack                     write build/sublimate-cluster.tar.gz
# DESTDIR is put in front of every installed path, for packaging.

-include config.mk

VERSION := 0.1.0
PREFIX  ?= /usr/local
DESTDIR ?=
override PREFIX := $(patsubst ~/%,$(HOME)/%,$(PREFIX))

BUILD := $(CURDIR)/build

all: build

# A pack, made by "make pack", has everything in packed/ and builds nothing.
ifeq ($(wildcard packed),)
TREE := $(BUILD)/lib/sublimate
include mk/deps.mk
include mk/deb.mk
include mk/pack.mk
build: $(STAMPS)
else
TREE := $(CURDIR)/packed/sublimate
build:
	@test "$$(cat packed/machine)" = "$$(uname -m)" || \
	  { echo "sublimate: error: pack is for $$(cat packed/machine), machine is $$(uname -m)" >&2; exit 1; }
update versions deb pack:
	@echo "sublimate: error: make $@: not available in a pack; run it in the source folder" >&2; exit 1
endif

install: build
	@VERSION="$(VERSION)" sh libexec/place install "$(TREE)" "$(PREFIX)" "$(DESTDIR)"
	@[ -n "$(DESTDIR)" ] || sh libexec/migrate "$(PREFIX)"
	@[ -n "$(DESTDIR)$(wildcard packed)" ] || sh libexec/needs --optional

uninstall:
	@sh libexec/place uninstall "$(PREFIX)" "$(DESTDIR)"

# Installs into a scratch folder and starts the editor there.
check: build
	@VERSION="$(VERSION)" sh libexec/place install "$(TREE)" /usr "$(BUILD)/check"
	@"$(BUILD)/check/usr/bin/sublimate" --check

clean:
	rm -rf build

distclean: clean
	rm -f config.mk

.PHONY: all build install uninstall check update versions deb pack clean distclean
.DELETE_ON_ERROR:
