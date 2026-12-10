import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Файлы приложения по относительным путям (`accounts/<id>/meta.json`).
///
/// Интерфейс нужен, чтобы тесты работали с памятью, а не с диском.
abstract interface class FileStore {
  Future<Uint8List?> read(String path);

  /// Запись целиком: читатель видит либо старое, либо новое содержимое.
  Future<void> write(String path, List<int> bytes);

  Future<void> delete(String path);

  /// Удаляет каталог со всем содержимым.
  Future<void> deleteDirectory(String path);

  /// Дожидается всех начатых записей.
  Future<void> flush();
}

/// Файлы в каталоге приложения.
///
/// Запись идёт во временный файл, который затем переименовывается: при сбое
/// или закрытии приложения посреди записи старый файл остаётся целым.
/// Записи в один файл выполняются строго по очереди в порядке вызова.
class IoFileStore implements FileStore {
  IoFileStore(this.root);

  final Directory root;
  final Map<String, Future<void>> _queues = {};

  File _file(String path) => File('${root.path}/$path');

  @override
  Future<Uint8List?> read(String path) async {
    await _queues[path];
    try {
      return await _file(path).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String path, List<int> bytes) => _enqueue(path, () async {
    final file = _file(path);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  });

  @override
  Future<void> delete(String path) => _enqueue(path, () async {
    try {
      await _file(path).delete();
    } on FileSystemException {
      // Файла уже нет.
    }
  });

  @override
  Future<void> deleteDirectory(String path) async {
    await flush();
    final dir = Directory('${root.path}/$path');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<void> flush() => Future.wait(_queues.values.toList());

  Future<void> _enqueue(String path, Future<void> Function() action) {
    final previous = _queues[path] ?? Future<void>.value();
    final next = previous.then((_) => action()).catchError((Object _) {
      // Ошибка записи кэша не должна ронять приложение: данные просто
      // не сохранятся и будут загружены заново.
    });
    _queues[path] = next;
    unawaited(
      next.whenComplete(() {
        if (identical(_queues[path], next)) _queues.remove(path);
      }),
    );
    return next;
  }
}
