# Sublimate

A text editor with Sublime Text conventions, based on Neovim (0.13 or newer) and configured in Lua. It has a file tree, split panes, multiple cursors, snippets and code folding, and previews LaTeX, Markdown, CSV, SVG, PDF, gnuplot, Graphviz and PlantUML. It runs in its own window or in a terminal, also on clusters.

## Install

Linux, x86_64 or aarch64, glibc 2.39 or newer. Needs make, git, curl, tar, xz and a C compiler. For one user:

    ./configure --prefix=$HOME/.local
    make
    make install

Without `--prefix` it goes to `/usr/local`, and `make install` needs root. `--with-system-kitty` and `--with-system-nvim` use the installed programs instead of private copies.

    make uninstall     # keeps your settings
    make versions      # what is used, and what is newer
    make update        # move to newer versions, NAME="kitty plugins" for some
    make deb           # Debian package
    make pack          # offline package for clusters and older systems

## Use

    sublimate [file ...]
    sublimate --ssh user@host
    sublimate --check

Ctrl+Shift+P or F1 opens the command palette, which lists every command and its shortcut.

## Documentation

    man sublimate      # command, previews, remote use, clusters, installation
    man 5 sublimate    # shortcuts, settings, snippets, modules, versions

`sublimate --man` and `sublimate --man 5` work without MANPATH.

## Licences

The Monokai Pro themes come from [monokai-pro.nvim](https://github.com/loctvl842/monokai-pro.nvim) (MIT), a community port not made by Monokai.
