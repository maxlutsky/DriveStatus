---
name: localized-strings
description: Route every user-facing string in DriveStatus through a String Catalog. Use whenever adding or changing text a person will read — view text, button and menu titles, accessibility labels and values, error messages, recovery suggestions, empty and failure states, or any display name returned from a model, view model, or extension. Also use when reviewing a diff for hardcoded UI text, when a new SwiftUI view or feature is added, or when asked about localization, .xcstrings, LocalizedStringResource, or String(localized:).
---

# Localized strings in DriveStatus

Every string a person can read lives in a String Catalog. No exceptions for
"temporary" or "debug" screens — the debug source picker is localized too,
because temporary UI has a habit of shipping.

## Which catalog

There are two, and the right one depends on where the string is *defined*, not
where it is displayed.

| Text defined in | Catalog | How to reference it |
| --- | --- | --- |
| App target (`DriveStatus/`) | `DriveStatus/Localizable.xcstrings` | String literal in `Text`/`Label`, or `String(localized:)`, or `LocalizedStringResource` |
| Package (`DriveHealthKit/`) | `DriveHealthKit/Sources/DriveHealthKit/Resources/Localizable.xcstrings` | `String(localized:bundle: .module)` — **the bundle argument is required** |

Package strings that omit `bundle: .module` silently look up in the main bundle,
find nothing, and fall back to the key. In English that looks perfectly fine,
which is exactly why it goes unnoticed until a translation is added.

## Choosing the right type

**A literal passed straight to SwiftUI** needs nothing special. `Text`, `Label`,
`Button`, `LabeledContent`, `ContentUnavailableView`, `.navigationTitle` and
`.accessibilityLabel` all take `LocalizedStringKey`, so the literal is picked up
automatically:

```swift
Text("Select a Drive")
Label("Refresh", systemImage: "arrow.clockwise")
```

**Text returned from a property or function** is a plain `String` by default,
which SwiftUI will *not* localize. Return `LocalizedStringResource` instead so
resolution is deferred to the point of display:

```swift
var explanation: LocalizedStringResource {
    switch self {
    case .healthy: "This drive is wearing normally and reports no errors."
    ...
    }
}
```

**Text that must be a `String`** — because it is joined, compared, or handed to
an API that takes `String` — uses `String(localized:)` with a comment:

```swift
String(localized: "Internal", comment: "A drive built into the Mac")
```

## Rules

1. **Never concatenate user-facing text.** Interpolate inside the literal so the
   whole sentence is one translatable unit and translators can reorder it:
   `String(localized: "Reported by \(name)")`, never `"Reported by " + name`.
2. **Always write a comment** for anything whose meaning is not obvious from the
   text alone. `"Location"` could be a place or a drive bay; the comment decides.
3. **Reuse a key only when the meaning is identical.** Two English strings that
   happen to match may translate differently. If they mean different things, give
   them distinct keys rather than sharing one entry.
4. **Do not localize identifiers.** Model numbers, serial numbers, BSD names and
   `rawValue`s are data, not text. Leave them alone.
5. **Numbers, dates, and byte counts go through `FormatStyle`** (`.formatted(...)`),
   never manual string building — that is what makes them locale-correct.
6. **A string with a plural must use a plural rule** in the catalog, not an
   `if count == 1` in Swift.

## Adding a string

1. Write it in code using the right form from the table above.
2. Add the matching entry to the correct `.xcstrings`. The key is the literal
   with interpolations replaced by format specifiers: `%@` for strings, `%lld`
   for integers, `%f` for doubles.
3. Run the check below and fix anything it reports.

Opening the catalog in Xcode will also sync entries automatically on build, but
the file can be edited directly — it is plain JSON.

## Verifying

```sh
python3 Scripts/verify-strings.py
```

This builds with `SWIFT_EMIT_LOC_STRINGS=YES`, reads the keys the Swift compiler
actually extracted, and diffs them against both catalogs. It reports strings used
in code but missing from a catalog, and keys left behind in a catalog after a
rename. Both fail the check. Run it after any change to user-facing text.

## Note on `swift build`

Command-line SwiftPM copies `.xcstrings` into the resource bundle without
compiling it, so `swift test` resolves package strings to their keys. That is
harmless for English, and Xcode compiles the catalog properly into
`en.lproj/Localizable.strings` for the real app build. Do not "fix" this by
moving package strings into the app.
