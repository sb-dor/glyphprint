/// Hand-drawn 12x24 glyphs for required runes that the Terminus 24px BDF
/// sources lack (₸ ₼ ₽ ₴).
///
/// Each glyph is 24 strings of 12 characters, top row first: `#` is a black
/// dot, `.` a white one. They follow the neighbouring Terminus digits: cap
/// height from row 4 to the baseline at row 18, one-dot strokes in regular
/// and two-dot vertical strokes in bold.
///
/// `tool/generate_font.dart` uses a patch only when the BDF has no glyph for
/// that rune; if the BDF does have it, the BDF glyph wins and the generator
/// prints a note.
///
/// The overrides at the end of this file are different: they REPLACE the BDF
/// glyph for their rune (redrawn glyphs), for Terminus glyphs that are wrong
/// for receipts. They are empty at present.
library;

/// Patches for the regular weight, keyed by rune.
const Map<int, List<String>> regularPatches = {
  // ₸ tenge: T with a second bar.
  0x20B8: [
    '............',
    '............',
    '............',
    '............',
    '.#########..',
    '............',
    '.#########..',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '.....#......',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₼ manat: an arch with a short vertical stroke through its top.
  0x20BC: [
    '............',
    '............',
    '............',
    '............',
    '.....#......',
    '.....#......',
    '...#####....',
    '..#..#..#...',
    '.#...#...#..',
    '.#...#...#..',
    '.#...#...#..',
    '.#...#...#..',
    '.#.......#..',
    '.#.......#..',
    '.#.......#..',
    '.#.......#..',
    '.#.......#..',
    '.#.......#..',
    '.#.......#..',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₽ ruble: Р with a bar across the stem.
  0x20BD: [
    '............',
    '............',
    '............',
    '............',
    '..#######...',
    '..#......#..',
    '..#.......#.',
    '..#.......#.',
    '..#.......#.',
    '..#.......#.',
    '..#......#..',
    '..#######...',
    '..#.........',
    '..#.........',
    '#######.....',
    '..#.........',
    '..#.........',
    '..#.........',
    '..#.........',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₴ hryvnia: a mirrored S with two bars.
  0x20B4: [
    '............',
    '............',
    '............',
    '............',
    '...#####....',
    '..#.....#...',
    '.#.......#..',
    '.........#..',
    '........#...',
    '.#########..',
    '......#.....',
    '.....#......',
    '....#.......',
    '.#########..',
    '..#.........',
    '.#..........',
    '.#.......#..',
    '..#.....#...',
    '...#####....',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
};

/// Patches for the bold weight, keyed by rune.
const Map<int, List<String>> boldPatches = {
  // ₸ tenge: T with a second bar.
  0x20B8: [
    '............',
    '............',
    '............',
    '............',
    '.##########.',
    '............',
    '.##########.',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₼ manat: an arch with a short vertical stroke through its top.
  0x20BC: [
    '............',
    '............',
    '............',
    '............',
    '.....##.....',
    '.....##.....',
    '...######...',
    '..##.##.##..',
    '.##..##..##.',
    '.##..##..##.',
    '.##..##..##.',
    '.##..##..##.',
    '.##......##.',
    '.##......##.',
    '.##......##.',
    '.##......##.',
    '.##......##.',
    '.##......##.',
    '.##......##.',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₽ ruble: Р with a bar across the stem.
  0x20BD: [
    '............',
    '............',
    '............',
    '............',
    '..#######...',
    '..##....##..',
    '..##.....##.',
    '..##.....##.',
    '..##.....##.',
    '..##.....##.',
    '..##....##..',
    '..#######...',
    '..##........',
    '..##........',
    '########....',
    '..##........',
    '..##........',
    '..##........',
    '..##........',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // ₴ hryvnia: a mirrored S with two bars.
  0x20B4: [
    '............',
    '............',
    '............',
    '............',
    '...######...',
    '..##....##..',
    '.##......##.',
    '.........##.',
    '........##..',
    '.##########.',
    '......##....',
    '.....##.....',
    '....##......',
    '.##########.',
    '..##........',
    '.##.........',
    '.##......##.',
    '..##....##..',
    '...######...',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
};

// Overrides REPLACE the BDF glyph for their rune, unlike the patches above
// (which only fill runes the BDF lacks). None are needed at present: the
// standard Russian forms of в д и й ӣ come from Terminus's own alt variants
// dv1 and ij1, applied to the BDFs before generation (see the header of
// tool/generate_font.dart). The maps stay so a future fix can use them.

/// Redrawn glyphs for the regular weight, keyed by rune; they replace the
/// BDF glyph.
const Map<int, List<String>> regularOverrides = {};

/// Redrawn glyphs for the bold weight, keyed by rune; they replace the BDF
/// glyph.
const Map<int, List<String>> boldOverrides = {};
