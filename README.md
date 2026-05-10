# CORE

> Turn any REST API documentation into a curated dashboard of cards.

[![CI](https://github.com/kosmodev/api-to-ui-desktop-app/actions/workflows/ci.yml/badge.svg)](https://github.com/kosmodev/api-to-ui-desktop-app/actions/workflows/ci.yml)

CORE is a native macOS SwiftUI application that ingests OpenAPI / Postman specs **or** unstructured text/HTML documentation (via LLM extraction), lets you pick the endpoints you actually use, and renders each one as a schema-driven card with a typed form, an Execute button, and a result panel — all running through native `URLSession` (no proxy, no CORS, no browser).

## Status

🚀 **Phase 00 Foundations in progress** (4/5 tasks done)
- ✅ 00-01 Project setup
- ✅ 00-02 SwiftData base + VersionedSchema
- ✅ 00-03 Privacy logger (OSLog)
- ✅ 00-04 Keychain wrapper
- ⬜ 00-05 CI / lint setup

## Quick Start

```bash
# 1. Run bootstrap script to generate the Xcode project
./scripts/bootstrap.sh

# 2. Open in Xcode
open CORE.xcworkspace

# 3. Build and run (Cmd+R in Xcode)
```

## Development

### Prerequisites

- macOS 14.0+
- Xcode 15.0+
- Swift 5.10+
- [SwiftLint](https://github.com/realm/SwiftLint) (optional, for lint)
- [swift-format](https://github.com/apple/swift-format) (optional, for formatting)

### Pre-commit Hooks

Install pre-commit hooks (optional but recommended):

```bash
# For pre-commit.com
pip install pre-commit
pre-commit install

# For lefthook
brew install lefthook
lefthook install
```

### Running Tests

```bash
xcodebuild test -scheme CORETests -destination 'platform=macOS'
```

### Running Lint

```bash
swiftlint lint --strict
swift format lint -r . --strict
```

## Project Structure

```
CORE.xcworkspace          # Xcode workspace (use this, not .xcodeproj)
├── CORE/                 # macOS application target
│   ├── Sources/         # App entry point, AppDelegate
│   └── Resources/        # Info.plist, Assets, Entitlements
├── CORECore/             # Core library (Swift Package)
│   └── Sources/         # Core functionality
│       ├── Models/      # SwiftData models
│       ├── Persistence/ # Migration and schema
│       ├── Logging/     # OSLog logging
│       └── Security/    # Keychain service
├── CORETests/            # Unit tests
└── COREUITests/          # UI tests
```

## Available Tasks

See [docs/plans/README.md](docs/plans/README.md) for the full 66-task implementation plan.

## Documentation

| Document | Purpose |
|---|---|
| [main.spec.md](main.spec.md) | Full functional + non-functional spec |
| [docs/plans/README.md](docs/plans/README.md) | 66-task implementation plan |
| [predicted-issues.md](predicted-issues.md) | 20 known risks with mitigations |

## License

TBD