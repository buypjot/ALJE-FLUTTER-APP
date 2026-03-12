import 'dart:io';

Future<void> openPrintHtml(String htmlContent) async {
  if (Platform.isWindows) {
    final file = File('${Directory.current.path}/print_preview.html');
    await file.writeAsString(htmlContent);

    // Open file in default browser
    Process.run('start', [file.path], runInShell: true);
  } else {
    // Android / iOS
    final file = File('${Directory.systemTemp.path}/print_preview.html');
    await file.writeAsString(htmlContent);

    print("Saved HTML: ${file.path}");
  }
}
