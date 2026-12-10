import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_repository.dart';
import '../l10n/app_localizations.dart';
import '../logic/home_cubit.dart';

/// Полная картинка из `/img/` с увеличением жестом.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.path});

  final String path;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  int _attempt = 0;

  void _retry(String url) {
    // Убираем неудачную попытку из кэша, иначе Image не станет грузить заново.
    NetworkImage(url).evict();
    setState(() => _attempt++);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final url = context.read<ChatRepository>().imageUrl(widget.path).toString();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: l.closeImage,
          icon: const Icon(Icons.close),
          onPressed: context.read<HomeCubit>().closeImage,
        ),
      ),
      body: InteractiveViewer(
        minScale: 1,
        maxScale: 6,
        child: Center(
          child: Image.network(
            url,
            key: ValueKey(_attempt),
            fit: BoxFit.contain,
            semanticLabel: widget.path.split('/').last,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              final total = progress.expectedTotalBytes;
              return CircularProgressIndicator(
                color: Colors.white,
                value: total == null
                    ? null
                    : progress.cumulativeBytesLoaded / total,
              );
            },
            errorBuilder: (context, error, stack) => Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l.imageLoadFailed,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: () => _retry(url),
                    child: Text(l.retry),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
