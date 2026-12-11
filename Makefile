TESTS := $(wildcard tests/*_test-*.sh)

.PHONY: test install

test:
	@set -e; for t in $(TESTS); do echo "== $$t"; sh $$t; done

install:
	./install-hooks.jq
