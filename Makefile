APP := $(CURDIR)/.build/Desktop Time.app
TARGET := $(shell uname -m)-apple-macos13

.PHONY: build install test
build:
	mkdir -p "$(APP)/Contents/MacOS"
	cp Info.plist "$(APP)/Contents/"
	swiftc -swift-version 6 -target $(TARGET) -O Tracking.swift Spaces.swift main.swift -o "$(APP)/Contents/MacOS/DesktopTime"
	codesign --force --sign - "$(APP)"

install: build
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(HOME)/Applications/Desktop Time.app"

test:
	mkdir -p .build
	swiftc -target $(TARGET) Tracking.swift Spaces.swift Tests.swift -o .build/tests
	.build/tests
