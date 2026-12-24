/// Le seam de fichiers par défaut, branché sur un greffon simulé.
@TestOn('vm')
library;

import 'package:file_picker/file_picker.dart';
// Seul point d'injection du greffon : il n'est pas réexporté.
// ignore: implementation_imports
import 'package:file_picker/src/platform/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_media/src/data/z_media_plugin_seams.dart';

class _FakePicker extends FilePickerPlatform {
  FilePickerResult? result;
  Object? failure;
  FileType? type;
  List<String>? extensions;
  bool? multiple;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
    bool cancelUploadOnWindowBlur = true,
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    multiple = allowMultiple;
    if (failure != null) throw failure!;
    return result;
  }
}

void main() {
  late FilePickerPlatform original;
  late _FakePicker picker;

  setUp(() {
    original = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker = _FakePicker();
  });
  tearDown(() => FilePickerPlatform.instance = original);

  test('transmet la restriction et rend des fichiers neutres', () async {
    picker.result = FilePickerResult(<PlatformFile>[
      PlatformFile(name: 'a.pdf', size: 3, path: '/tmp/a.pdf'),
      PlatformFile(name: 'b.pdf', size: 3, path: '/tmp/b.pdf'),
    ]);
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
}
