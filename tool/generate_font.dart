// Generates the bundled GlyphprintFont12x24 data from Terminus 24px BDFs.
//
// Reproducing the shipped data from the Terminus 4.49.1 source release
// (terminus-font-4.49.1.tar.gz):
//
//   1. Copy the unpacked source tree; never patch the original:
//        cp -R terminus-font-4.49.1 /tmp/terminus-ru
//        cd /tmp/terminus-ru
//   2. Apply Terminus's own alternative variants for the standard (Russian)
//      letter forms; the defaults are the Bulgarian forms:
//        patch -p1 -i alt/dv1.diff   # в and д
//        patch -p1 -i alt/ij1.diff   # и й ѝ ӣ ӥ
//      Expected SHA-256 afterwards:
//        ter-u24n.bdf a2acc69cff60e5d132da4c2b575f97b5b2243ef27b540aedb687bcec2ef29bd3
//        ter-u24b.bdf f8fd753704ba02a526098e5839ce4dd059cbe8a59540feb9a01ca82b0d97054e
//      No other variant in alt/ is applied.
//   3. From the glyphprint repository root:
//        dart run tool/generate_font.dart \
//          --regular /tmp/terminus-ru/ter-u24n.bdf \
//          --bold /tmp/terminus-ru/ter-u24b.bdf --out lib/src/font/data
//        dart format lib/src/font/data
//
// Usage:
//   dart run tool/generate_font.dart \
//     --regular <ter-u24n.bdf> --bold <ter-u24b.bdf> --out lib/src/font/data
//
// Keeps only the runes in tool/required_runes.dart: `requiredRunes` for the
// bundled font and `greekRunes` for the optional Greek files. A required rune the BDF
// lacks is taken from tool/glyph_patches.dart; if it has no patch either, the
// generator lists the missing runes and exits with code 1. A patch for a rune
// the BDF does have is ignored (the BDF glyph is used) and a note is printed.
//
// Overrides (regularOverrides / boldOverrides in tool/glyph_patches.dart)
// are different: they REPLACE the BDF glyph for their rune even when the BDF
// has it. They are empty at present. A rune may not have both a patch and an
// override (exit 2). Overrides for non-required runes are ignored with a note.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'glyph_patches.dart';
import 'required_runes.dart';

const _cellWidth = 12;
const _cellHeight = 24;

void main(List<String> args) {
  final opts = _parseArgs(args);
  final ok = [
    _generate(
      weight: 'regular',
      bdfPath: opts['regular']!,
      runeSet: requiredRunes,
      patches: regularPatches,
      overrides: regularOverrides,
      outPath: '${opts['out']}/glyphprint_font_12x24_regular.g.dart',
      constName: 'glyphprintFont12x24RegularBase64',
    ),
    _generate(
      weight: 'bold',
      bdfPath: opts['bold']!,
      runeSet: requiredRunes,
      patches: boldPatches,
      overrides: boldOverrides,
      outPath: '${opts['out']}/glyphprint_font_12x24_bold.g.dart',
      constName: 'glyphprintFont12x24BoldBase64',
    ),
    for (final (weight, bdf, name) in [
      ('regular', opts['regular']!, 'Regular'),
      ('bold', opts['bold']!, 'Bold'),
    ])
      _generate(
        weight: weight,
        bdfPath: bdf,
        runeSet: greekRunes,
        patches: const {},
        overrides: const {},
        outPath: '${opts['out']}/glyphprint_font_12x24_greek_$weight.g.dart',
        constName: 'glyphprintFont12x24Greek${name}Base64',
      ),
  ];
  if (ok.contains(false)) exit(1);
}

Map<String, String> _parseArgs(List<String> args) {
  const usage =
      'usage: dart run tool/generate_font.dart '
      '--regular <ter-u24n.bdf> --bold <ter-u24b.bdf> --out <dir>';
  final opts = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a.startsWith('--') && i + 1 < args.length) {
      opts[a.substring(2)] = args[++i];
    } else {
      _fail('unexpected argument "$a"\n$usage');
    }
  }
  for (final k in ['regular', 'bold', 'out']) {
    if (!opts.containsKey(k)) _fail('missing --$k\n$usage');
  }
  return opts;
}

Never _fail(String message) {
  stderr.writeln('generate_font: $message');
  exit(2);
}

/// Builds one weight; returns false (after printing why) when a required rune
/// is neither in the BDF nor in [patches]. Runes in [overrides] replace the
/// BDF glyph.
bool _generate({
  required String weight,
  required String bdfPath,
  required Set<int> runeSet,
  required Map<int, List<String>> patches,
  required Map<int, List<String>> overrides,
  required String outPath,
  required String constName,
}) {
  final bdf = _parseBdf(File(bdfPath).readAsLinesSync(), bdfPath);
  final glyphs = <int, List<int>>{};
  final missing = <int>[];
  final patched = <int>[];
  final redrawn = <int>[];
  for (final rune in overrides.keys) {
    if (patches.containsKey(rune)) {
      _fail('$weight: ${_hex(rune)} has both a patch and an override');
    }
  }
  for (final rune in runeSet) {
    final fromBdf = bdf[rune];
    final patch = patches[rune];
    final override = overrides[rune];
    if (override != null) {
      glyphs[rune] = _parsePatch(override, '$weight override ${_hex(rune)}');
      redrawn.add(rune);
    } else if (fromBdf != null) {
      glyphs[rune] = fromBdf;
      if (patch != null) {
        stdout.writeln(
          'note: $weight: BDF has ${_hex(rune)}; ignoring its patch',
        );
      }
    } else if (patch != null) {
      glyphs[rune] = _parsePatch(patch, '$weight ${_hex(rune)}');
      patched.add(rune);
    } else {
      missing.add(rune);
    }
  }
  for (final (kind, map) in [('patch', patches), ('override', overrides)]) {
    for (final rune in map.keys) {
      if (!runeSet.contains(rune)) {
        stdout.writeln(
          'note: $weight: $kind for ${_hex(rune)} is not a required rune; '
          'ignored',
        );
      }
    }
  }
  if (missing.isNotEmpty) {
    stderr.writeln(
      'generate_font: $weight: ${missing.length} required rune(s) missing '
      'from $bdfPath and from the patches:',
    );
    for (final r in missing) {
      stderr.writeln('  ${_hex(r)} ${String.fromCharCode(r)}');
    }
    return false;
  }

  final runes = glyphs.keys.toList()..sort();
  final bytes = BytesBuilder();
  final record = ByteData(4 + 2 * _cellHeight);
  for (final rune in runes) {
    record.setUint32(0, rune);
    final rows = glyphs[rune]!;
    for (var i = 0; i < _cellHeight; i++) {
      record.setUint16(4 + 2 * i, rows[i] << (16 - _cellWidth));
    }
    bytes.add(record.buffer.asUint8List());
  }
  final encoded = base64.encode(bytes.takeBytes());

  final out = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT EDIT BY HAND.')
    ..writeln('// Generated by tool/generate_font.dart.')
    ..writeln('//')
    ..writeln('// GlyphprintFont12x24 $weight: ${runes.length} glyphs.')
    ..writeln('// A modified subset of Terminus 24px $weight')
    ..writeln('// (Copyright (C) 2020 Dimitar Toshkov Zhekov), licensed under')
    ..writeln('// the SIL Open Font License 1.1; see THIRD_PARTY_LICENSES.md.')
    ..writeln(
      '// Built from the BDFs with the Terminus alt variants dv1 and ij1 '
      'applied.',
    )
    ..writeln(
      '// Hand-drawn glyphs (missing from Terminus): '
      '${patched.isEmpty ? 'none' : patched.map(_hex).join(' ')}.',
    )
    ..writeln(
      '// Redrawn glyphs (replace the Terminus glyph): '
      '${redrawn.isEmpty ? 'none' : redrawn.map(_hex).join(' ')}.',
    )
    ..writeln()
    ..writeln(
      '/// Base64 of records: a 4-byte big-endian rune, then $_cellHeight '
      'big-endian',
    )
    ..writeln(
      '/// uint16 rows whose high $_cellWidth bits are the dots '
      '(MSB = leftmost dot).',
    )
    ..writeln('const String $constName =');
  const chunk = 72;
  for (var i = 0; i < encoded.length; i += chunk) {
    final end = i + chunk < encoded.length ? i + chunk : encoded.length;
    final last = end == encoded.length;
    out.writeln("    '${encoded.substring(i, end)}'${last ? ';' : ''}");
  }
  File(outPath)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln(
    '$weight: wrote ${runes.length} glyphs '
    '(${patched.length} patched, ${redrawn.length} redrawn) to $outPath',
  );
  return true;
}

/// Parses a BDF file into rune -> 24 rows of 12 bits, placing each glyph in
/// the cell by its BBX relative to FONTBOUNDINGBOX.
Map<int, List<int>> _parseBdf(List<String> lines, String path) {
  int? fbbW, fbbH, fbbX, fbbY;
  final glyphs = <int, List<int>>{};
  int? encoding;
  List<int>? bbx;
  List<String>? hexRows;
  for (final raw in lines) {
    final line = raw.trim();
    final parts = line.split(RegExp(r'\s+'));
    if (hexRows != null) {
      if (parts[0] == 'ENDCHAR') {
        if (encoding != null && encoding >= 0) {
          if (bbx == null || fbbW == null) {
            _fail('$path: glyph ${_hex(encoding)} without BBX/FONTBOUNDINGBOX');
          }
          glyphs[encoding] = _place(
            hexRows,
            bbx,
            fbbW,
            fbbH!,
            fbbX!,
            fbbY!,
            '$path ${_hex(encoding)}',
          );
        }
        hexRows = null;
        encoding = null;
        bbx = null;
      } else {
        hexRows.add(line);
      }
      continue;
    }
    switch (parts[0]) {
      case 'FONTBOUNDINGBOX':
        [fbbW, fbbH, fbbX, fbbY] = parts.skip(1).map(int.parse).toList();
        if (fbbW != _cellWidth || fbbH != _cellHeight) {
          _fail(
            '$path: FONTBOUNDINGBOX is ${fbbW}x$fbbH, '
            'expected ${_cellWidth}x$_cellHeight',
          );
        }
      case 'STARTCHAR':
        encoding = null;
        bbx = null;
      case 'ENCODING':
        encoding = int.parse(parts[1]);
      case 'BBX':
        bbx = parts.skip(1).map(int.parse).toList();
      case 'BITMAP':
        hexRows = [];
    }
  }
  if (glyphs.isEmpty) _fail('$path: no glyphs found');
  return glyphs;
}

List<int> _place(
  List<String> hexRows,
  List<int> bbx,
  int fbbW,
  int fbbH,
  int fbbX,
  int fbbY,
  String what,
) {
  final [w, h, xOff, yOff] = bbx;
  if (hexRows.length != h) {
    _fail('$what: BBX height $h but ${hexRows.length} bitmap rows');
  }
  final rows = List<int>.filled(_cellHeight, 0);
  // Cell row 0 is at y = fbbH + fbbY - 1; glyph row i is at y = yOff + h-1-i.
  final top = fbbH + fbbY - yOff - h;
  final left = xOff - fbbX;
  for (var i = 0; i < h; i++) {
    final value = int.parse(hexRows[i], radix: 16);
    final bits = hexRows[i].length * 4;
    for (var j = 0; j < w; j++) {
      if ((value >> (bits - 1 - j)) & 1 == 0) continue;
      final r = top + i;
      final c = left + j;
      if (r < 0 || r >= _cellHeight || c < 0 || c >= _cellWidth) {
        _fail('$what: ink at glyph ($j, $i) falls outside the cell');
      }
      rows[r] |= 1 << (_cellWidth - 1 - c);
    }
  }
  return rows;
}

List<int> _parsePatch(List<String> patch, String what) {
  if (patch.length != _cellHeight) {
    _fail('patch $what has ${patch.length} rows, expected $_cellHeight');
  }
  return [
    for (final (i, row) in patch.indexed)
      if (row.length != _cellWidth || !RegExp(r'^[#.]+$').hasMatch(row))
        _fail('patch $what row $i must be $_cellWidth of "#"/"."')
      else
        int.parse(row.replaceAll('#', '1').replaceAll('.', '0'), radix: 2),
  ];
}

String _hex(int r) => 'U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')}';
