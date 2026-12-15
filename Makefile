APP := $(CURDIR)/.build/Desktop Time.app
TARGET := arm64-apple-macos13
SOURCES := Tracking.swift Spaces.swift main.swift
SIGN_IDENTITY ?= -

.PHONY: build install test release
build:
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Info.plist "$(APP)/Contents/"
	cp LICENSE "$(APP)/Contents/Resources/"
	swiftc -swift-version 6 -target $(TARGET) -O $(SOURCES) -o "$(APP)/Contents/MacOS/DesktopTime"
	codesign --force --sign "$(SIGN_IDENTITY)" "$(APP)"

install: build
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(HOME)/Applications/Desktop Time.app"

test:
	mkdir -p .build
	swiftc -target $(TARGET) Tracking.swift Spaces.swift Tests.swift -o .build/tests
	.build/tests

release:
	@test -n "$(SIGN_IDENTITY)" && test "$(SIGN_IDENTITY)" != "-" || { echo "Set SIGN_IDENTITY to a Keychain code-signing identity."; exit 1; }
	$(MAKE) build
	codesign --verify --strict "$(APP)"
	ditto -c -k --keepParent --norsrc "$(APP)" .build/Desktop-Time-arm64.zip
