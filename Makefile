TESTS := $(wildcard tests/*_test-*.sh)
SHELL_SOURCES := $(wildcard *.sh tests/*.sh)

.PHONY: test install

test:
	shellcheck $(SHELL_SOURCES)
	@fail=0; for t in $(TESTS); do echo "== $$t"; sh $$t || fail=1; done; exit $$fail

install:
	./install-hooks.jq
