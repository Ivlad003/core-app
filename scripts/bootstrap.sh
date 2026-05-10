#!/bin/bash
set -e

echo "=== CORE Project Bootstrap ==="

# Check for XcodeGen
if ! command -v xcodegen &> /dev/null; then
    echo "Installing XcodeGen..."
    brew install xcodegen
fi

# Check for required tools
command -v swift &> /dev/null || { echo "Swift not found"; exit 1; }

# Generate Xcode project
echo "Generating Xcode project..."
xcodegen generate

# Resolve Swift packages
echo "Resolving Swift packages..."
xcodebuild -resolvePackageDependencies -project CORE.xcodeproj -scheme CORE

echo ""
echo "=== Bootstrap Complete ==="
echo "Open CORE.xcworkspace in Xcode and build."
