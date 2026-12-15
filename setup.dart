import 'dart:io';

Future<void> run(String command, List<String> args, [String? path]) async {
  final child = await Process.start(command, args, workingDirectory: path,
      runInShell: Platform.isWindows, mode: ProcessStartMode.inheritStdio);
  final code = await child.exitCode;
  if (code != 0) exit(code);
}

Future<void> main() async {
  Directory.current = File.fromUri(Platform.script).parent;
  const path = 'stilltime';
  if (Directory(path).existsSync()) {
    stderr.writeln('stilltime already exists. Your project was left untouched.');
    exit(1);
  }
  await run('flutter', ['create', '--no-pub', '--platforms=android',
    '--org', 'dev.onehour', path]);
  final demo = File('$path/test/widget_test.dart');
  if (demo.existsSync()) demo.deleteSync();
  for (final file in Directory('source').listSync(recursive: true).whereType<File>()) {
    final dest = '$path/${file.path.substring('source/'.length)}';
    File(dest).parent.createSync(recursive: true);
    file.copySync(dest);
  }
  await run('flutter', ['pub', 'get'], path);
  await run('dart', ['format', 'lib', 'test'], path);
  await run('flutter', ['test'], path);
  stdout.writeln('Ready. Run cd stilltime then flutter run');
}
