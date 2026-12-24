/// Le seam de fichiers par défaut, branché sur un greffon simulé.
@TestOn('vm')
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_media/src/data/z_media_plugin_seams.dart';

/// Fichier du greffon dont toute lecture de contenu fait échouer le test.
final class _FakeFile extends PlatformFile {
  _FakeFile(this.name, String uri, {this.size}) : uri = Uri.parse(uri);

  @override
  final String name;
  @override
  final Uri uri;
  final int? size;

  static int reads = 0;

  Never _read() {
    reads++;
    throw StateError('contenu lu pendant la sélection');
  }

  @override
  int? lengthSync() => size;
  @override
  Future<int?> length() async => _read();
  @override
  Never get xFile => _read();
  @override
  Future<Uint8List> readAsBytes() async => _read();
  @override
  Stream<Uint8List> readAsByteStream() => _read();
}

class _FakePicker extends FilePickerPlatform {
  List<PlatformFile> result = const <PlatformFile>[];
  Object? failure;
  FileType? type;
  List<String>? extensions;
  bool? multiple;

  List<PlatformFile> _answer(
    FileType type,
    List<String>? allowedExtensions, {
    required bool multiple,
  }) {
    this.type = type;
    extensions = allowedExtensions;
    this.multiple = multiple;
    if (failure != null) throw failure!;
    return result;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async =>
      _answer(type, allowedExtensions, multiple: false).firstOrNull;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async =>
      _answer(type, allowedExtensions, multiple: true);
}

void main() {
  late FilePickerPlatform original;
  late _FakePicker picker;

  setUp(() {
    original = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker = _FakePicker();
    _FakeFile.reads = 0;
  });
  tearDown(() => FilePickerPlatform.instance = original);

  test('transmet la restriction et rend des fichiers neutres', () async {
    picker.result = <PlatformFile>[
      _FakeFile('a.pdf', 'file:///tmp/a.pdf', size: 3),
      _FakeFile('b.pdf', 'file:///tmp/b.pdf', size: 3),
    ];
    final files = await ZPluginFilePickSeam()
        .pickFiles(extensions: <String>['pdf'], multiple: true);
    expect(files.map((f) => f.name), <String>['a.pdf', 'b.pdf']);
    expect(files.first.localPath, '/tmp/a.pdf');
    expect(picker.type, FileType.custom);
    expect(picker.extensions, <String>['pdf']);
    expect(picker.multiple, isTrue);
  });

  test('sans restriction, tout type est proposé', () async {
    await ZPluginFilePickSeam()
        .pickFiles(extensions: const <String>[], multiple: false);
    expect(picker.type, FileType.any);
    expect(picker.extensions, isNull);
    expect(picker.multiple, isFalse);
  });

  test('annulation et échec du greffon rendent une liste vide', () async {
    final seam = ZPluginFilePickSeam();
    expect(await seam.pickFiles(extensions: const <String>[], multiple: false),
        isEmpty);
    picker.failure = StateError('greffon');
    expect(await seam.pickFiles(extensions: const <String>[], multiple: false),
        isEmpty);
  });

  test('un seul fichier demandé, un seul rendu', () async {
    picker.result = <PlatformFile>[_FakeFile('a.pdf', 'file:///tmp/a.pdf')];
    final files = await ZPluginFilePickSeam()
        .pickFiles(extensions: const <String>[], multiple: false);
    expect(files, const <AppFile>[
      AppFile(name: 'a.pdf', localPath: '/tmp/a.pdf'),
    ]);
  });

  test('un fichier du web, sans chemin, est rendu avec son adresse blob',
      () async {
    const String blob = 'blob:http://localhost:8080/5f0c-42';
    picker.result = <PlatformFile>[_FakeFile('w.pdf', blob, size: 7)];
    for (final bool multiple in <bool>[true, false]) {
      final files = await ZPluginFilePickSeam()
          .pickFiles(extensions: const <String>[], multiple: multiple);
      expect(files, const <AppFile>[
        AppFile(name: 'w.pdf', localPath: blob, sizeBytes: 7),
      ]);
    }
  });

  test('aucun contenu n est lu, même si la taille est inconnue', () async {
    picker.result = <PlatformFile>[
      _FakeFile('gros.iso', 'blob:http://localhost/1'),
    ];
    final files = await ZPluginFilePickSeam()
        .pickFiles(extensions: const <String>[], multiple: true);
    expect(_FakeFile.reads, 0);
    expect(files.single.sizeBytes, isNull);
  });

  test('une source illisible par son adresse est ignorée', () async {
    picker.result = <PlatformFile>[
      _FakeFile('d.txt', 'data:text/plain;base64,QUJD'),
      _FakeFile('p.heic', 'ph:///ABC'),
      _FakeFile('ok.txt', 'file:///tmp/ok.txt'),
    ];
    final files = await ZPluginFilePickSeam()
        .pickFiles(extensions: const <String>[], multiple: true);
    expect(files.map((f) => f.name), <String>['ok.txt']);
  });
}
