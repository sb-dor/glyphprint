// Renders the example receipt without a printer.
//
//   dart run tool/preview.dart [--paper 58|80] [--out file.pbm] [--lang ru|kk|uz]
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

void main(List<String> args) {
  var paper = PaperWidth.mm80;
  var lang = 'ru';
  String? out;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--paper':
        paper = PaperWidth.fromMm(int.tryParse(_value(args, ++i)));
      case '--out':
        out = _value(args, ++i);
      case '--lang':
        lang = _value(args, ++i);
      default:
        stderr.writeln(
          'Usage: dart run tool/preview.dart '
          '[--paper 58|80] [--out file.pbm] [--lang ru|kk|uz]',
        );
        exit(64);
    }
  }
  final bitmap = examplePrinter(
    language: lang,
    paper: paper,
  ).renderBitmap(exampleReceipt(language: lang));
  if (out == null) {
    stdout.write(bitmap.toDebugString());
  } else {
    File(out).writeAsBytesSync(encodePbm(bitmap));
    stdout.writeln('Wrote $out (${bitmap.width}x${bitmap.height})');
  }
}

String _value(List<String> args, int i) {
  if (i >= args.length) {
    stderr.writeln('Missing value for ${args[i - 1]}');
    exit(64);
  }
  return args[i];
}
