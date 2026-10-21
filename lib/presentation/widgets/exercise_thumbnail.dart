import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/app_colors.dart';

/// Exercise media with placeholder when CDN file is missing (ExerciseDB 404s).
class ExerciseThumbnail extends StatelessWidget {
  const ExerciseThumbnail({
    required this.gifUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.iconSize = 32,
    this.animated = true,
    super.key,
  });

  final String gifUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final double iconSize;

  /// When false, shows only the first frame (static image) instead of GIF.
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(
      width: width,
      height: height,
      iconSize: iconSize,
      borderRadius: borderRadius,
    );

    if (gifUrl.isEmpty) return placeholder;

    if (!animated) {
      return _StaticExerciseImage(
        gifUrl: gifUrl,
        width: width,
        height: height,
        fit: fit,
        borderRadius: borderRadius,
        placeholder: placeholder,
      );
    }

    final image = CachedNetworkImage(
      imageUrl: gifUrl,
      width: width,
      height: height,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }

    return image;
  }
}

/// Loads the first frame of a GIF as a static image.
class _StaticExerciseImage extends StatefulWidget {
  const _StaticExerciseImage({
    required this.gifUrl,
    required this.placeholder,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final String gifUrl;
  final Widget placeholder;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  State<_StaticExerciseImage> createState() => _StaticExerciseImageState();
}

class _StaticExerciseImageState extends State<_StaticExerciseImage> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _loadFirstFrame();
  }

  @override
  void didUpdateWidget(_StaticExerciseImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gifUrl != widget.gifUrl) {
      _image?.dispose();
      _image = null;
      _loadFirstFrame();
    }
  }

  Future<void> _loadFirstFrame() async {
    try {
      final file = await DefaultCacheManager().getSingleFile(widget.gifUrl);
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = frame.image;
      });
    } catch (_) {
      if (mounted) setState(() => _image = null);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_image == null) return widget.placeholder;

    final image = RawImage(
      image: _image,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
    );

    if (widget.borderRadius != null) {
      return ClipRRect(borderRadius: widget.borderRadius!, child: image);
    }

    return image;
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    this.width,
    this.height,
    required this.iconSize,
    this.borderRadius,
  });

  final double? width;
  final double? height;
  final double iconSize;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Šrafovaná plocha jako v návrhu místo limetkového gradientu.
    final stripeA =
        isDark ? AppColors.surfaceVariant : const Color(0xFFE8EDE0);
    final stripeB = isDark ? AppColors.surface : const Color(0xFFF7F9F3);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: stripeB,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(-0.9, -0.9),
          colors: [stripeA, stripeA, stripeB, stripeB],
          stops: const [0, 0.5, 0.5, 1],
          tileMode: TileMode.repeated,
        ),
      ),
      child: Center(
        child: Icon(
          LucideIcons.dumbbell,
          size: iconSize,
          color: isDark ? AppColors.dim : AppColors.lightDim,
        ),
      ),
    );
  }
}
