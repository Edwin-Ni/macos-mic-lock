LABEL  := io.github.edwin-ni.miclock
BINDIR := $(HOME)/.local/bin
BINARY := $(BINDIR)/miclock
AGENT  := $(HOME)/Library/LaunchAgents/$(LABEL).plist
DOMAIN := gui/$(shell id -u)

.PHONY: build install uninstall status clean

build: build/miclock

build/miclock: main.swift Info.plist miclock.entitlements Makefile
	mkdir -p build
	swiftc -O -warnings-as-errors main.swift -o $@ \
		-Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist
	codesign --force --sign - --options runtime --entitlements miclock.entitlements $@

# bootout returns before the old process is gone, so wait for it to unload.
define unload
	@launchctl bootout $(DOMAIN)/$(LABEL) 2>/dev/null || true
	@while launchctl print $(DOMAIN)/$(LABEL) >/dev/null 2>&1; do sleep 0.1; done
endef

install: build
	$(unload)
	mkdir -p "$(BINDIR)" "$(dir $(AGENT))"
	install -m 755 build/miclock "$(BINARY)"
	sed 's|@BINARY@|$(BINARY)|' launchagent.plist > "$(AGENT)"
	chmod 644 "$(AGENT)"
	launchctl bootstrap $(DOMAIN) "$(AGENT)"

uninstall:
	$(unload)
	rm -f "$(AGENT)" "$(BINARY)"

status:
	@launchctl print $(DOMAIN)/$(LABEL) | grep -E '^	(state|pid|runs|last exit code) ='

clean:
	rm -rf build
