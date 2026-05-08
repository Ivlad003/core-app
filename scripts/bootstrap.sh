#!/usr/bin/env bash
set -euo pipefail

# Minimal bootstrap script for CORE
# - Generates Xcode project from project.yml via xcodegen
# - Resolves Swift packages
# This is a lightweight placeholder to make the repository bootstrappable.

echo "CORE bootstrap: generating Xcode project (if xcodegen is installed) and resolving Swift packages"

if command -v xcodegen >/dev/null 2>&1; then
  echo "Running: xcodegen generate"
  xcodegen generate
else
  echo "xcodegen not found. Install with: brew install xcodegen"
  echo "You can still run the script once xcodegen is available."
fi

if command -v swift >/dev/null 2>&1; then
  echo "Resolving Swift packages: swift package resolve"
  swift package resolve
else
  echo "swift toolchain not available in PATH; please install a compatible Swift toolchain to resolve packages"
fi

echo "Bootstrap finished (placeholder). If project.yml is missing, create it according to docs/plans/00-foundations/00-01-project-setup.md"
