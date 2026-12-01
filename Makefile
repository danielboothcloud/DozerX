build:
	@brew bundle --no-upgrade
	@xcodegen generate
	@xed "."

project:
	@xcodegen generate

release:
	@echo "Running Fastlane deploy"
	@bundle exec fastlane release

.PHONY: build project release
