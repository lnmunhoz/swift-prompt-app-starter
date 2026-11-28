# make setup     once: your team ID, bundle prefix, Xcode and iPhone (saved in git-ignored files)
# make run       build and launch in the Simulator
# make device    build and install on your iPhone
# make test      unit and UI tests in the Simulator
# make lint      swift-format and SwiftLint (also run by the pre-commit hook)
# make format    fix formatting in place
# make rename NAME="Recipes"   make it your app
# make skills    update the agent skills in .agents/skills
# make icon      re-render the app icon from art/icon/make.mjs
# make diagrams  re-render the README diagrams from docs/diagrams/*.mmd

-include Local.mk
DEVELOPER_DIR ?= $(shell xcode-select -p)
export DEVELOPER_DIR
SIM ?= iPhone 16 Pro
DEVICE ?=

PROJECT := PromptApp.xcodeproj
SCHEME := PromptApp
DD := build/dd
SIM_APP := $(DD)/Build/Products/Debug-iphonesimulator/PromptApp.app
DEVICE_APP := $(DD)/Build/Products/Debug-iphoneos/PromptApp.app
# AnyLanguageModel's @Generable is a macro. Xcode asks you to trust it once; command-line builds
# skip that check.
XCFLAGS := -skipMacroValidation
SIM_ID = $(shell scripts/sim-id.sh "$(SIM)")

.PHONY: setup generate build run device test lint format rename skills icon diagrams clean

setup:
	@scripts/setup.sh

generate:
	@command -v xcodegen >/dev/null || { echo "XcodeGen missing: brew install xcodegen"; exit 1; }
	@xcodegen generate --quiet

build: generate
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination "platform=iOS Simulator,id=$(SIM_ID)" \
		-derivedDataPath $(DD) $(XCFLAGS) build | scripts/xcpretty.sh

run: build
	@xcrun simctl boot $(SIM_ID) 2>/dev/null || true
	@open -a Simulator
	xcrun simctl install $(SIM_ID) $(SIM_APP)
	xcrun simctl launch $(SIM_ID) $$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" $(SIM_APP)/Info.plist)

device: generate
	@test -n "$(DEVICE)" || { echo "No iPhone set: run make setup, or make device DEVICE=<id from xcrun devicectl list devices>"; exit 1; }
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination 'generic/platform=iOS' -derivedDataPath $(DD) \
		-allowProvisioningUpdates $(XCFLAGS) build | scripts/xcpretty.sh
	xcrun devicectl device install app --device $(DEVICE) $(DEVICE_APP)

test: generate
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination "platform=iOS Simulator,id=$(SIM_ID)" \
		-derivedDataPath $(DD) $(XCFLAGS) test | scripts/xcpretty.sh

lint:
	@scripts/lint.sh

format:
	xcrun swift-format format --in-place --recursive --parallel PromptApp PromptAppTests PromptAppUITests Packages/PromptKit

rename:
	@scripts/rename.sh "$(NAME)"

skills:
	@scripts/update-skills.sh

icon:
	bun art/icon/make.mjs && resvg -w 1024 -h 1024 art/icon/AppIcon.svg PromptApp/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png

clean:
	rm -rf build $(PROJECT)

diagrams:
	@scripts/diagrams.sh
