// Renders the example receipt without a printer.
//
//   dart run tool/preview.dart [--layout standard|slip] [--paper 58|80]
//       [--out file.pbm] [--lang ru|kk|uz|tg]
//
// Without --out the bitmap is printed as text ('#' = ink). With --out a P4
// PBM file is written; any image viewer or `convert` can open it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';

import '../example/glyphprint_example.dart';

/// Encodes [bitmap] as a binary PBM (P4): 1 = black, rows padded to bytes,
/// the same layout as [Bitmap.toPacked].
Uint8List encodePbm(Bitmap bitmap) {
  final header = ascii.encode('P4\n${bitmap.width} ${bitmap.height}\n');
  final packed = bitmap.toPacked();
  return Uint8List(header.length + packed.length)
    ..setRange(0, header.length, header)
    ..setRange(header.length, header.length + packed.length, packed);
}

/// The usage text printed after a [PreviewUsageError].
const previewUsage =
    'Usage: dart run tool/preview.dart [--layout standard|slip] '
    '[--paper 58|80] [--out file.pbm] [--lang ru|kk|uz|tg]';

/// A bad command-line argument for the preview tool.
class PreviewUsageError implements Exception {
  /// Creates an error with a [message].
  PreviewUsageError(this.message);

  /// What was wrong.
  final String message;

  @override
  String toString() => message;
}

/// The parsed command line of the preview tool.
class PreviewArgs {
  /// Creates parsed arguments.
  const PreviewArgs({
    required this.layout,
    required this.paper,
    required this.lang,
    this.out,
  });

  /// `standard` or `slip`.
  final String layout;

  /// The paper width.
  final PaperWidth paper;

  /// `ru`, `kk`, `uz` or `tg`.
  final String lang;

  /// The PBM file to write, or null to print the bitmap as text.
  final String? out;
}

/// Parses the preview tool's [args]; throws [PreviewUsageError] for an
/// unknown option, a missing value or a value outside the allowed set.
PreviewArgs parsePreviewArgs(List<String> args) {
  var layout = 'standard';
  var paper = PaperWidth.mm80;
  var lang = 'ru';
  String? out;
  for (var i = 0; i < args.length; i++) {
    final option = args[i];
    String value() {
      if (i + 1 >= args.length) {
        throw PreviewUsageError('Missing value for $option');
      }
      return args[++i];
    }

    switch (option) {
      case '--layout':
        final v = value();
        if (v != 'standard' && v != 'slip') {
          throw PreviewUsageError('Unknown layout "$v"');
        }
        layout = v;
      case '--paper':
        final v = value();
        if (v != '58' && v != '80') {
          throw PreviewUsageError('Unknown paper "$v"');
        }
        paper = PaperWidth.fromMm(int.parse(v));
      case '--lang':
        final v = value();
        if (v != 'ru' && v != 'kk' && v != 'uz' && v != 'tg') {
          throw PreviewUsageError('Unknown language "$v"');
        }
        lang = v;
      case '--out':
        out = value();
      default:
        throw PreviewUsageError('Unknown option "$option"');
    }
  }
  return PreviewArgs(layout: layout, paper: paper, lang: lang, out: out);
}

void main(List<String> args) {
  final PreviewArgs parsed;
  try {
    parsed = parsePreviewArgs(args);
  } on PreviewUsageError catch (e) {
    stderr.writeln('${e.message}\n$previewUsage');
    exit(64);
  }
  final bitmap = parsed.layout == 'slip'
      ? slipPrinter(
          language: parsed.lang,
          paper: parsed.paper,
        ).renderBitmap(exampleSlipReceipt(language: parsed.lang))
      : examplePrinter(
          language: parsed.lang,
          paper: parsed.paper,
        ).renderBitmap(exampleReceipt(language: parsed.lang));
  final out = parsed.out;
  if (out == null) {
    stdout.write(bitmap.toDebugString());
  } else {
    File(out).writeAsBytesSync(encodePbm(bitmap));
    stdout.writeln('Wrote $out (${bitmap.width}x${bitmap.height})');
  }
}
