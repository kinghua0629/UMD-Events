# Repository Guidelines

## Project Structure & Module Organization

The iOS app lives in `UMDEvents/`. Keep event planning and calendar services in `UMDEvents/Events/`, SwiftUI views in `UMDEvents/Views/`, widget code in `UMDEventsWidget/` and cross-target types in `Shared/`. Xcode uses synchronized folders. Tests live in `UMDEventsTests/`. Keep the project wiki up to date.

## Build, Test, and Development Commands

See `README.md` for Xcode setup, build, archive, test and device provisioning commands. Run `python3 tools/wiki_lint.py` after documentation changes.

## Coding Style & Naming Conventions

Follow existing Swift conventions. Use `xcrun swift-format format -i <file>` and `xcrun swift-format lint --strict <file>` with the repository configuration for new Swift files. Keep formatting changes scoped. Add Simplified Chinese translations for new user-facing strings in the relevant target.

## Testing Guidelines

Use Swift Testing in `UMDEventsTests/*Tests.swift`. Include tests for new behavior and regressions. Run the relevant checks before submitting changes and identify any device-only checks still outstanding.

## Commit & Pull Request Guidelines

Use concise, imperative commit subjects, such as `Add event listing view`, and keep commits focused on one change. Pull requests should explain the purpose, summarize implementation changes, link relevant issues, and describe validation performed. Include screenshots for visible interface changes and note any setup requirements.

## Security & Configuration

Never commit credentials, API keys, or private data. Keep local configuration out of version control and provide placeholder configuration examples when needed.
