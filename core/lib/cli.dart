import 'dart:convert';

import 'package:args/args.dart';

import 'engine.dart';
import 'tools.dart';

String runCli(
  List<String> args,
  String Function(String path) read, {
  bool mcp = false,
}) {
  final parser = ArgParser()
    ..addFlag('help', abbr: 'h', negatable: false)
    ..addFlag(
      'json',
      negatable: false,
      help: 'Return structured JSON, including for preview and export.',
    )
    ..addOption(
      'input',
      help: 'Recipe, generated JSON, color array or preview URL. Use - for stdin.',
    )
    ..addOption('format', allowed: formats);
  for (final key in fields.keys) {
    parser.addOption(key, help: jsonEncode(fields[key]));
  }
  final options = parser.parse(args);
  if (options.flag('help') || args.isEmpty) {
    final help = StringBuffer('chroma-folio <command> [options]\n');
    for (final op in Operation.values) {
      help.writeln(op.name.padRight(12) + op.description);
    }
    help.writeln('manifest    List commands and schemas');
    if (mcp) help.writeln('mcp         Serve tools over standard I/O');
    help.writeln();
    help.write(parser.usage);
    return help.toString();
  }
  if (options.rest.isEmpty || options.rest.length > 2) {
    throw const FormatException('Expected a command and optional input file');
  }
  final command = options.rest.first;
  if (command == 'manifest' &&
      args.every((a) => a == 'manifest' || a == '--json')) {
    return jsonEncode(manifest());
  }
  final op = Operation.values.firstWhere(
    (o) => o.name == command,
    orElse: () =>
        throw FormatException('Unknown command "$command". See --help'),
  );
  if (options.rest.length == 2 && options.wasParsed('input')) {
    throw const FormatException('Supply only one input');
  }
  final input = options.option('input') ?? options.rest.elementAtOrNull(1);
  final data = <String, Object?>{};
  if (input != null) {
    final source = input.startsWith('https://') || input.startsWith('http://')
        ? input
        : read(input);
    data.addAll(importRecipe(source).toJson());
  }
  for (final key in options.options.where(options.wasParsed)) {
    if (!['input', 'json', 'help'].contains(key)) {
      if (data.containsKey(key) &&
          input != null &&
          ['colors', 'seed'].contains(key)) {
        throw const FormatException('Provide a single palette source');
      }
      data[key] = decodeField(key, options.option(key)!);
    }
  }
  final result = op.run(data);
  if (options.flag('json')) return jsonEncode(result);
  return switch (op) {
    Operation.export => result['content'] as String,
    Operation.preview => result['url'] as String,
    _ => const JsonEncoder.withIndent('  ').convert(result),
  };
}
