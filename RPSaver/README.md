# RPSaver iOS 1.0.0 — development preview

Native SwiftUI application, iOS 17+. Source only until CI is green. No actual user content in this project.

## Build
On macOS with Xcode: install XcodeGen, run `xcodegen generate` in this directory, open RPSaver.xcodeproj, select a signing team and run on an iPhone. The dedicated Actions workflow builds an unsigned IPA; it needs signing or a compatible sideloading method before installation. 

## Implemented
Local atomic protected JSON persistence, conversation profiles and pictures, conversation covers, story creation and rename, message creation/edit/insertion/deletion, RP/OOC/marker labels, alternate speakers, duplicate warning, three reading layouts, theme accents, bookmarks, manual saved reading position, story switcher, global search, JSON backup import/export, device authentication and app-switcher privacy overlay. Legacy JSON imports preserve message text and split stories at markers; Windows image paths are not portable. Imports add copies.

## Not release-ready
First implementation uses JSON, not the planned SQLite/FTS5; entire archive is loaded and rewritten on edits. Search is linear. Very long messages use SwiftUI text; large-library performance is unverified. Automatic exact reading position, batch paste, draft recovery, undo/redo, trash, rich character profiles, story artwork, custom themes, highlights, TTS, custom encrypted backup container and automatic migration of artwork/metadata remain planned. Duplicate entry override is not implemented yet. iOS 16 support remains planned. No real archive has been imported or tested. No app icon yet. Device tests and signed distribution required before release.

## QA
Use synthetic data. Verify save/relaunch, Unicode and paragraph breaks, legacy import, backups and restore, no overwrites on failures, privacy lock, all reader modes, picture import and long story scrolling. Never commit private archives.
