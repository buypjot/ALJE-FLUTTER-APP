// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

Future<void> openPrintHtml(String htmlContent) async {
  final blob = html.Blob([htmlContent], 'text/html');
  final url = html.Url.createObjectUrlFromBlob(blob);

  html.window.open(url, "_blank");

  Future.delayed(const Duration(seconds: 5), () {
    html.Url.revokeObjectUrl(url);
  });
}
