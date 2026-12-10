import 'dart:io';

Future<void> openHtml(String htmlContent, String filename) async {
  final tempDir = Directory.systemTemp;
  final sanitized = filename.replaceAll(RegExp(r'[^\w\.\-]'), '_');
  final file = File('${tempDir.path}/$sanitized');
  await file.writeAsString(htmlContent);

  if (Platform.isWindows) {
    await Process.run('cmd', ['/c', 'start', '', file.path]);
  } else if (Platform.isMacOS) {
    await Process.run('open', [file.path]);
  } else if (Platform.isLinux) {
    await Process.run('xdg-open', [file.path]);
  }
}
