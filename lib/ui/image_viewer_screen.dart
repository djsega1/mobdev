import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../logic/home_cubit.dart';
import 'cached_image.dart';

/// Полная картинка из `/img/` (или из кэша) с увеличением жестом.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.path});

  final String path;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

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
          child: CachedImageView(
            kind: ImageKind.full,
            path: widget.path,
            semanticLabel: widget.path.split('/').last,
            placeholder: const CircularProgressIndicator(color: Colors.white),
            errorBuilder: (context, error, retry) => Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isOffline(error)
                        ? Icons.cloud_off
                        : Icons.broken_image_outlined,
                    color: Colors.white,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    // Полной картинки на устройстве нет: объясняем, что нужна сеть.
                    isOffline(error) ? l.imageNeedsInternet : l.imageLoadFailed,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(onPressed: retry, child: Text(l.retry)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
