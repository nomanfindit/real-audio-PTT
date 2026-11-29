// SPDX-License-Identifier: Apache-2.0
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<String> exportFile(String filename, String contents, String mime) async {
  final blob = web.Blob([contents.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  // Let the browser start consuming the URL before releasing it.
  Future<void>.delayed(
    const Duration(seconds: 5),
    () => web.URL.revokeObjectURL(url),
  );
  return 'Download started';
}
