#!/bin/sh
# Run SwiftLint from Homebrew on Apple silicon or Intel Macs.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

if command -v swiftlint >/dev/null 2>&1; then
  swiftlint lint --config "${SRCROOT}/.swiftlint.yml" "${SRCROOT}/Dozer"
else
  echo "warning: SwiftLint is not installed. Run 'brew bundle' to install it."
fi
