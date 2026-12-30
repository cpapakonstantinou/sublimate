# The programs and plugins inside Sublimate. Neovim, kitty and tree-sitter are
# the official builds, checked against the checksums in nvim/versions. The
# parsers are compiled here. libexec/build does the work and keeps what is
# already in the right version. With ./configure --with-system-kitty or
# --with-system-nvim it links to the system's program instead.

VERSIONS := nvim/versions
COMPONENTS := neovim kitty tree-sitter plugins
STAMPS := $(COMPONENTS:%=$(BUILD)/%.stamp)

$(BUILD)/needs.stamp: libexec/needs
	@sh libexec/needs
	@mkdir -p $(@D) && touch $@

# Changes only when ./configure chose differently.
$(BUILD)/choice: FORCE
	@mkdir -p $(@D)
	@echo "$(SYSTEM_KITTY) $(SYSTEM_NVIM)" | cmp -s - $@ || echo "$(SYSTEM_KITTY) $(SYSTEM_NVIM)" >$@
FORCE:

$(BUILD)/%.stamp: $(VERSIONS) libexec/build libexec/versions $(BUILD)/choice | $(BUILD)/needs.stamp
	@SYSTEM_KITTY="$(SYSTEM_KITTY)" SYSTEM_NVIM="$(SYSTEM_NVIM)" sh libexec/build "$(TREE)" $*
	@touch $@

$(BUILD)/plugins.stamp: $(BUILD)/neovim.stamp $(BUILD)/tree-sitter.stamp \
  nvim/init.lua nvim/lua/sublimate/plugins.lua nvim/lua/sublimate/versions.lua

versions:
	@sh libexec/update --list

# Changes nvim/versions, which you can review and commit. NAME is one or more
# of the names there, "plugins", or NAME=VERSION. Without NAME, everything.
update:
	+@MAKE="$(MAKE)" sh libexec/update "$(TREE)" $(NAME)
