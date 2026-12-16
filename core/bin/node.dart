import 'dart:convert';
import 'dart:js_interop';

import 'package:chroma_folio_core/cli.dart';

@JS('process.argv')
external JSArray<JSString> get argv;
@JS('paletteCliRead')
external String read(String path);
@JS('paletteCliError')
external void fail(String message);

void main() {
  final args = argv.toDart.skip(2).map((s) => s.toDart).toList();
  try {
    print(runCli(args, (path) => read(path)));
  } on FormatException catch (e) {
    fail(
      args.contains('--json') ? jsonEncode({'error': e.message}) : e.message,
    );
  }
}
