# make pack: one file that installs on other Linux systems, such as clusters,
# without root, internet or a compiler. It holds what is in build/, with a
# Neovim build that runs on systems from about 2014 on, and no settings.

pack: build
	@sh libexec/pack "$(TREE)" "$(BUILD)/sublimate-cluster.tar.gz"
