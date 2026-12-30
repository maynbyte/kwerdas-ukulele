# Kwerdas

Kwerdas 1.1 is an offline Android ukulele songbook with four ready-to-play songs, four practice drills, 132 chord shapes in G–C–E–A tuning and an index of 101 OPM and 101 international hits.

## First session

1. Open **Songs** and choose **OPM** or **International**. Start with one of the two playable songs at the top or filter by **With charts**.
2. Follow the arrows for downstrokes, upstrokes, mutes and rests. Tap a chord above a lyric to see the fingering. Tap the transpose number to reset. Transposition changes chord names and diagrams only. Tab fret numbers remain in the original key. Swipe long tabs horizontally.
3. Hit entries marked **Add chart** contain title and artist only. Select **Add or import chart** to attach your own sheet. Use **+** to add a new song. Preview your chart before saving on the device. Personal sheets are stored locally. No account, downloads or internet connection are required.
4. Use **Practice** to try chord changes, auto-scroll and the metronome.
5. Export a private JSON backup from the overflow menu before switching phones or uninstalling. Version 1.1 reads both v1 and v2 backups and exports v2. Restores merge by ID, updating matching charts and favorites.

## Included song sheets

- **Alon sa Pampang** and **Ilaw sa Bintana** are original Tagalog beginner songs with picking drills.
- **Twinkle, Twinkle, Little Star** uses the theme from [Mozart, K. 265](https://imslp.org/wiki/12_Variations_on_%27Ah,_vous_dirai-je_maman%27,_K.265/300e_%28Mozart,_Wolfgang_Amadeus%29), Leipzig, Breitkopf & Härtel, 1878, plate W.A.M. 265.
- **Ode to Joy** uses the finale theme of [Beethoven, Symphony No. 9, Op. 125](https://imslp.org/wiki/Symphony_No.9,_Op.125_%28Beethoven,_Ludwig_van%29), Mainz, Schott, 1826, plate 2322.

The two public-domain melodies have simplified ukulele tabs, new English verses and beginner accompaniment. Bundled sheets are read-only and can be favorited. The app includes no commercial recordings or transcriptions of the indexed hits.

## Import or paste a sheet

Use UTF-8 text up to 64,000 bytes and 16,000 characters. Supported extensions include .cho, .chopro, .chordpro, .pro, .crd, .tab and .txt. The reader supports a subset of ChordPro. Put a chord immediately before its associated words.

    {title: Window}
    {artist: Kwerdas}
    {tempo: 82}
    {strum: D - D U D X D U}
    {sov}
    [C]May ilaw sa [Am]bintana
    {eov}
    {sot}
    A|------3-|
    E|----0---|
    C|--0-----|
    G|0-------|
    {eot}

Use a separate line for each directive. Pair verse, chorus and bridge markers (sov/eov, soc/eoc, sob/eob). Add comments with {c: text}. Tempo ranges from 40 to 160 BPM. A tab needs four equal-width rows labeled A E C G or G C E A with a vertical bar after each string name. Standalone tabs work without markers. Use hyphens for spacing. Enter 0 for an open string. The editor flags unsupported directives, mismatched sections and unsupported chords.

### Plain text charts

Use spaces, commas or vertical bars to separate chords. New lines start new rows. Long lines wrap after four chords. Chord roots use capital letters A through G and an optional # or b. Supported qualities are major (no suffix), m, 7, maj7, m7, sus2, sus4, dim, aug, 6 and dim7. A basic finger exercise looks like this.

    C Am C Am
    Am C Am C

Slash chords are unsupported. Plain chord charts allow 200 rows and mixed sheets allow 400 blocks. Transposition is temporary. The metronome uses a local click sample.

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
