# Kwerdas

An offline ukulele songbook for Android. Browse 101 OPM and 101 international song titles, keep personal chord charts, and practice with 132 standard G–C–E–A chord shapes. No account or network connection is required to use the app.

## First session

1. Open **Practice** and select **First changes**. Tap a chord to check its finger positions. A circle above a string means play it open.
2. Try the tempo control or change the key using the transpose buttons. Tap the number to return to the original key.
3. Browse **Songs** or use **+** to add a new song. Import a UTF-8 text chart or type chord names. The hit catalog contains titles and artist credits. It does not include recordings, lyrics or transcriptions.
4. Use **With charts** to see playable entries. Your own charts and favorites remain on this device. Use the overflow menu to export a JSON backup before switching phones or uninstalling. Store the backup privately. Restoring merges entries by ID and updates matching charts and favorites.

### Plain text charts

Use spaces, commas or vertical bars to separate chords. New lines start new rows. Long lines wrap after four chords. Chord roots use capital letters A through G and an optional # or b. Supported qualities are major (no suffix), m, 7, maj7, m7, sus2, sus4, dim, aug, 6 and dim7. A basic finger exercise looks like this.

    C Am C Am
    Am C Am C

Use chord names only. Section labels, lyrics and slash chords are not supported. Transposition is temporary and preserves your original chart. The metronome uses a locally generated click. Four original exercises are included.

## Development

Use Flutter 3.32.8 with Dart 3.8.1, JDK 21, Android SDK 35 and NDK 27.0.12077973. The Android application ID is com.maynbyte.kwerdas. Minimum Android API level is 24.

    flutter pub get --enforce-lockfile
    flutter analyze --no-pub
    flutter test --no-pub
    flutter build apk --release --no-pub

The Android workflow uploads kwerdas.apk as a build artifact. This configuration signs test builds with the local Android debug key. Configure a stable private release signing key before distributing updates. Never commit signing credentials. Builds signed by different keys cannot update one another in place.

## Code map

- lib/data contains catalog parsing, Drift SQLite persistence, chart validation and shape generation.
- lib/features contains browsing, editing, practice and chord views.
- lib/widgets contains the shared Material theme and song artwork.
- Riverpod manages songbook and theme state. GoRouter handles navigation. SharedPreferences stores the theme. Just Audio plays the metronome.
- assets contains original artwork, the click sample and the hand-curated song index.

The catalog is a curated selection, not a live ranking. Song titles and artist names identify the listed works. Personal imports stay outside this repository.
