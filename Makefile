TESTS := $(wildcard tests/*_test-*.sh)
SHELL_SOURCES := $(wildcard *.sh tests/*.sh)

.PHONY: test install

test:
	shellcheck $(SHELL_SOURCES)
	@set -e; for t in $(TESTS); do echo "== $$t"; sh $$t; done

install:
	./install-hooks.jq
