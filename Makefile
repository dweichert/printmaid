PREFIX ?= $(HOME)/.local
BINDIR = $(PREFIX)/bin
SHAREDIR = $(PREFIX)/share/printmaid

.PHONY: install uninstall test lint example

# mkdir -p instead of install -d: install -d tries to chmod existing
# directories such as /usr/local/bin and fails without root.
install:
	mkdir -p $(BINDIR) $(SHAREDIR)
	install -m 0755 bin/printmaid $(BINDIR)/printmaid
	install -m 0644 share/printmaid/diagrams.lua $(SHAREDIR)/diagrams.lua
	@case ":$$PATH:" in *":$(BINDIR):"*) ;; \
	  *) echo "Note: $(BINDIR) is not in your PATH. Add it to ~/.zshrc:"; \
	     echo "  export PATH=\"$(BINDIR):\$$PATH\"" ;; esac

uninstall:
	rm -f $(BINDIR)/printmaid
	rm -rf $(SHAREDIR)

test:
	tests/run.sh

lint:
	shellcheck bin/printmaid tests/run.sh tests/stubs/*

example:
	bin/printmaid examples/example.md --open
