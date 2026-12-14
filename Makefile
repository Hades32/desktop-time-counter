APP := $(CURDIR)/.build/Desktop Time.app
TARGET := $(shell uname -m)-apple-macos13
SOURCES := Tracking.swift Spaces.swift main.swift
RELEASE := $(CURDIR)/.build/release/Desktop Time.app

.PHONY: build install test release
build:
	mkdir -p "$(APP)/Contents/MacOS"
	cp Info.plist "$(APP)/Contents/"
	swiftc -swift-version 6 -target $(TARGET) -O $(SOURCES) -o "$(APP)/Contents/MacOS/DesktopTime"
	codesign --force --sign - "$(APP)"

install: build
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(HOME)/Applications/Desktop Time.app"

test:
	mkdir -p .build
	swiftc -target $(TARGET) Tracking.swift Spaces.swift Tests.swift -o .build/tests
	.build/tests

release: .build/DesktopTime-arm64 .build/DesktopTime-x86_64
	mkdir -p "$(RELEASE)/Contents/MacOS" "$(RELEASE)/Contents/Resources"
	cp Info.plist "$(RELEASE)/Contents/"
	cp LICENSE "$(RELEASE)/Contents/Resources/"
	lipo -create $^ -output "$(RELEASE)/Contents/MacOS/DesktopTime"
	codesign --force --sign - "$(RELEASE)"
	codesign --verify --strict --all-architectures "$(RELEASE)"
	ditto -c -k --keepParent --norsrc "$(RELEASE)" .build/Desktop-Time-universal.zip

.build/DesktopTime-%: $(SOURCES) Makefile
	mkdir -p .build
	swiftc -swift-version 6 -target $*-apple-macos13 -O $(SOURCES) -o "$@"
