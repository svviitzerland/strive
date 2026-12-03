# Strive — common tasks. Run `make` for the list.
.DEFAULT_GOAL := help
DEVICE ?=

help:            ## Show this list
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-14s %s\n", $$1, $$2}'

project:         ## Generate Strive.xcodeproj from project.yml and config/local.env
	@scripts/generate.sh

test:            ## Run the watch protocol unit tests on the Mac
	@swift test

watch-apps:      ## Build and sign every watch app in watch/ into build/watch/ (bundled into the iPhone app)
	@for app in watch/*/; do scripts/build-watch-app.sh "$$app" || exit 1; done

install: project ## Build and install on a connected iPhone: make install DEVICE=<udid from `xcrun devicectl list devices`>
	@test -n "$(DEVICE)" || { echo "DEVICE=<iPhone UDID> is required"; exit 1; }
	@xcodebuild -project Strive.xcodeproj -scheme Strive -configuration Debug -destination "id=$(DEVICE)" \
		-allowProvisioningUpdates -derivedDataPath build/xcode build -quiet
	@xcrun devicectl device install app --device "$(DEVICE)" build/xcode/Build/Products/Debug-iphoneos/Strive.app

icon:            ## Redraw the app icon
	@swift scripts/make-strive-icon.swift Strive/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png

clean:           ## Remove build output and the generated project
	@rm -rf build/xcode Strive.xcodeproj .build

.PHONY: help project test watch-apps install icon clean
