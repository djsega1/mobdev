import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_exceptions.dart';
import '../data/image_store.dart';
import '../data/models.dart';

/// Картинка через [ImageStore]: из памяти, с диска или из сети.
///
/// Уже загруженная картинка берётся из памяти синхронно, поэтому перерисовка
/// и поворот не мигают и не делают запросов.
class CachedImageView extends StatefulWidget {
  const CachedImageView({
    super.key,
    required this.kind,
    required this.path,
    required this.placeholder,
    required this.errorBuilder,
    this.fit = BoxFit.contain,
    this.semanticLabel,
  });

  final ImageKind kind;
  final String path;
  final BoxFit fit;
  final String? semanticLabel;
  final Widget placeholder;

  /// [error] — [ApiException] или ошибка декодирования; [retry] — загрузить снова.
  final Widget Function(BuildContext context, Object error, VoidCallback retry)
  errorBuilder;

  @override
  State<CachedImageView> createState() => _CachedImageViewState();
}

class _CachedImageViewState extends State<CachedImageView> {
  late final ImageStore _store = context.read<ImageStore>();
  Uint8List? _bytes;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(CachedImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.kind != widget.kind) {
      _start();
    }
  }

  void _start() {
    _error = null;
    _bytes = _store.memory(widget.kind, widget.path);
    if (_bytes != null) return;
    final path = widget.path;
    _store
        .load(widget.kind, path)
        .then(
          (bytes) {
            if (mounted && widget.path == path) setState(() => _bytes = bytes);
          },
          onError: (Object error) {
            if (mounted && widget.path == path) setState(() => _error = error);
          },
        );
  }

  void _retry() => setState(_start);

  @override
  Widget build(BuildContext context) {
    if (_bytes case final bytes?) {
      return Image.memory(
        bytes,
        fit: widget.fit,
        gaplessPlayback: true,
        semanticLabel: widget.semanticLabel,
        errorBuilder: (context, error, _) =>
            widget.errorBuilder(context, error, _retry),
      );
    }
    if (_error case final error?) {
      return widget.errorBuilder(context, error, _retry);
    }
    return widget.placeholder;
  }
}

/// Нет сети и картинки на устройстве.
bool isOffline(Object error) => error is NetworkException;
