import 'package:open_filex/open_filex.dart';

/// Open a file using the native open file mechanism (mobile).
Future<void> openFileNative(String path) async {
  await OpenFilex.open(path);
}
