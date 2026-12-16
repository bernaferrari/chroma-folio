import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:chroma_folio_core/cli.dart';
import 'package:chroma_folio_core/tools.dart';

base class ChromaFolioServer extends MCPServer with ToolsSupport {
  ChromaFolioServer()
    : super.fromStreamChannel(
        stdioChannel(input: stdin, output: stdout),
        implementation: Implementation(name: 'chroma-folio', version: '1.0.0'),
      ) {
    for (final op in Operation.values) {
      registerTool(
        Tool(
          name: op.tool,
          description: op.description,
          inputSchema: ObjectSchema.fromMap(op.schema),
          annotations: ToolAnnotations(
            readOnlyHint: true,
            openWorldHint: false,
          ),
        ),
        (request) async {
          try {
            final result = op.run(request.arguments ?? {});
            return CallToolResult(
              structuredContent: result,
              content: [TextContent(text: jsonEncode(result))],
            );
          } on FormatException catch (e) {
            return CallToolResult(
              isError: true,
              content: [TextContent(text: e.message)],
            );
          }
        },
      );
    }
  }
}

void main(List<String> args) {
  if (args.length == 1 && args.first == 'mcp') {
    ChromaFolioServer();
    return;
  }
  try {
    stdout.writeln(
      runCli(
        args,
        (path) => path == '-' ? _stdin() : File(path).readAsStringSync(),
        mcp: true,
      ),
    );
  } on FormatException catch (e) {
    _error(e.message, args);
  } on FileSystemException catch (e) {
    _error(e.toString(), args);
  }
}

String _stdin() {
  final buffer = StringBuffer();
  while (true) {
    final line = stdin.readLineSync(encoding: utf8);
    if (line == null) return buffer.toString();
    buffer.writeln(line);
  }
}

void _error(String message, List<String> args) {
  stderr.writeln(
    args.contains('--json') ? jsonEncode({'error': message}) : message,
  );
  exitCode = 64;
}
