import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'account_store.dart';
import 'models.dart';

class _Entry {
  _Entry(this.size, this.used);
  final int size;
  int used;
}

/// Кэш картинок аккаунта: в памяти и на диске (`images/`).
///
/// Лимиты на диске: превью — [thumbLimit] байт, полные картинки — [fullLimit].
/// При превышении удаляются картинки, к которым дольше всего не обращались (LRU).
/// Время обращения хранится в `images/index.json`.
///
/// Одна и та же картинка загружается один раз: повторные вызовы [load] (например,
/// перерисовка после поворота) получают тот же результат из памяти.
class ImageStore {
  ImageStore({
    required this._store,
    required this._download,
    this.thumbLimit = 20 * 1024 * 1024,
    this.fullLimit = 40 * 1024 * 1024,
    this.memoryLimit = 32 * 1024 * 1024,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AccountStore _store;
  final Future<Uint8List> Function(ImageKind kind, String path) _download;
  final DateTime Function() _clock;

  final int thumbLimit;
  final int fullLimit;

  /// Сколько байт картинок держать в памяти (самые недавние).
  final int memoryLimit;

  static const _indexPath = 'images/index.json';

  /// Ключ (`thumb/<hash>`) → размер и время обращения. Порядок не важен.
  final Map<String, _Entry> _index = {};
  late final Future<void> _ready = _loadIndex();

  final LinkedHashMap<String, Uint8List> _memory = LinkedHashMap();
  int _memoryBytes = 0;
  final Map<String, Future<Uint8List>> _inflight = {};

  static String _key(ImageKind kind, String path) =>
      '${kind.name}/${AccountStore.hashName(path)}';

  int limitFor(ImageKind kind) =>
      kind == ImageKind.thumb ? thumbLimit : fullLimit;

  /// Картинка уже в памяти: показать без ожидания.
  Uint8List? memory(ImageKind kind, String path) => _memory[_key(kind, path)];

  /// Из памяти, с диска или из сети. Ошибки сети пробрасываются ([ApiException]).
  Future<Uint8List> load(ImageKind kind, String path) {
    final key = _key(kind, path);
    final cached = _memory[key];
    if (cached != null) return Future.value(cached);
    return _inflight[key] ??= _load(kind, path, key).whenComplete(() {
      // Блок, а не стрелка: remove вернул бы этот же Future.
      _inflight.remove(key);
    });
  }

  /// Есть ли картинка на устройстве (без сети).
  Future<bool> isStored(ImageKind kind, String path) async {
    await _ready;
    final key = _key(kind, path);
    return _memory.containsKey(key) || _index.containsKey(key);
  }

  /// Сколько байт картинок этого вида на диске.
  Future<int> storedBytes(ImageKind kind) async {
    await _ready;
    return _sizeOf(kind);
  }

  Future<Uint8List> _load(ImageKind kind, String path, String key) async {
    await _ready;
    if (_index.containsKey(key)) {
      final bytes = await _store.readBytes(key);
      if (bytes != null) {
        _index[key]!.used = _now;
        _remember(key, bytes);
        await _saveIndex();
        return bytes;
      }
      _index.remove(key);
    }
    final bytes = await _download(kind, path);
    _remember(key, bytes);
    await _persist(kind, key, bytes);
    return bytes;
  }

  Future<void> _persist(ImageKind kind, String key, Uint8List bytes) async {
    final limit = limitFor(kind);
    // Картинка больше всего лимита не сохраняется: она вытеснила бы весь кэш.
    if (bytes.length > limit) return;
    await _store.writeBytes(key, bytes);
    _index[key] = _Entry(bytes.length, _now);
    await _evict(kind, limit, keep: key);
    await _saveIndex();
  }

  Future<void> _evict(ImageKind kind, int limit, {required String keep}) async {
    var total = _sizeOf(kind);
    if (total <= limit) return;
    final candidates =
        _index.entries
            .where((e) => e.key.startsWith('${kind.name}/') && e.key != keep)
            .toList()
          ..sort((a, b) => a.value.used.compareTo(b.value.used));
    for (final entry in candidates) {
      if (total <= limit) break;
      total -= entry.value.size;
      _index.remove(entry.key);
      await _store.deleteFile(entry.key);
    }
  }

  int _sizeOf(ImageKind kind) => _index.entries
      .where((e) => e.key.startsWith('${kind.name}/'))
      .fold(0, (sum, e) => sum + e.value.size);

  void _remember(String key, Uint8List bytes) {
    final old = _memory.remove(key);
    if (old != null) _memoryBytes -= old.length;
    _memory[key] = bytes;
    _memoryBytes += bytes.length;
    while (_memoryBytes > memoryLimit && _memory.length > 1) {
      final oldest = _memory.keys.first;
      _memoryBytes -= _memory.remove(oldest)!.length;
    }
  }

  int get _now => _clock().millisecondsSinceEpoch;

  Future<void> _loadIndex() async {
    final json = await _store.readJson(_indexPath);
    if (json is! Map<String, Object?>) return;
    for (final MapEntry(:key, :value) in json.entries) {
      if (value is List &&
          value.length == 2 &&
          value[0] is int &&
          value[1] is int) {
        _index[key] = _Entry(value[0] as int, value[1] as int);
      }
    }
  }

  Future<void> _saveIndex() => _store.writeJson(_indexPath, {
    for (final MapEntry(:key, :value) in _index.entries)
      key: [value.size, value.used],
  });
}
