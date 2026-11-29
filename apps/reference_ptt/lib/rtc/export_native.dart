// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<String> exportFile(String filename, String contents, String mime) async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/$filename');
  await file.writeAsString(contents);
  return file.path;
}
