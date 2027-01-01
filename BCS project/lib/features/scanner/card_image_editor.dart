import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// A null route result means cancel. A null PNG means use the original file.
class CardEdit {
  const CardEdit([this.png]);
  final Uint8List? png;
}

class CardImageEditor extends StatefulWidget {
  const CardImageEditor({super.key, required this.imagePath});
  final String imagePath;

  @override
  State<CardImageEditor> createState() => _CardImageEditorState();
}

class _CardImageEditorState extends State<CardImageEditor> {
  static const _full = Rect.fromLTRB(0, 0, 1, 1);
  ui.Image? _image;
  bool _failed = false;
  bool _exporting = false;
  int _turns = 0;
  // Fractions of the rotated photo, so resizing the screen preserves the crop.
  Rect _crop = _full;
  Alignment? _handle;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      if (!mounted) return;
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        setState(() => _image = frame.image);
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Size get _pixels {
    final image = _image!;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    return _turns.isEven ? size : size.flipped;
  }

  Rect _selection(Rect bounds) => Rect.fromLTRB(
    bounds.left + _crop.left * bounds.width,
    bounds.top + _crop.top * bounds.height,
    bounds.left + _crop.right * bounds.width,
    bounds.top + _crop.bottom * bounds.height,
  );

  void _rotate(int step) {
    setState(() {
      final r = _crop;
      _turns = (_turns + step) % 4;
      _crop = step == 1
          ? Rect.fromLTRB(1 - r.bottom, r.left, 1 - r.top, r.right)
          : Rect.fromLTRB(r.top, 1 - r.right, r.bottom, 1 - r.left);
      _handle = null;
    });
  }

  void _startDrag(Offset point, Rect selected) {
    _handle = null;
    if (!selected.inflate(22).contains(point)) return;
    double axis(double value, double start, double end) {
      final tolerance = math.min(22.0, (end - start) * .33);
      if (value <= start + tolerance) return -1;
      if (value >= end - tolerance) return 1;
      return 0;
    }

    _handle = Alignment(
      axis(point.dx, selected.left, selected.right),
      axis(point.dy, selected.top, selected.bottom),
    );
  }

  void _drag(Offset delta, Rect photo) {
    final handle = _handle;
    if (handle == null || photo.isEmpty) return;
    final dx = delta.dx / photo.width;
    final dy = delta.dy / photo.height;
    final r = _crop;
    if (handle == Alignment.center) {
      final x = (r.left + dx).clamp(0.0, math.max(0.0, 1 - r.width)).toDouble();
      final y = (r.top + dy).clamp(0.0, math.max(0.0, 1 - r.height)).toDouble();
      setState(() => _crop = Rect.fromLTWH(x, y, r.width, r.height));
      return;
    }
    final minWidth = math.min(r.width, math.min(.4, 54 / photo.width));
    final minHeight = math.min(r.height, math.min(.4, 54 / photo.height));
    setState(() {
      _crop = Rect.fromLTRB(
        handle.x < 0
            ? (r.left + dx)
                  .clamp(0.0, math.max(0.0, r.right - minWidth))
                  .toDouble()
            : r.left,
        handle.y < 0
            ? (r.top + dy)
                  .clamp(0.0, math.max(0.0, r.bottom - minHeight))
                  .toDouble()
            : r.top,
        handle.x > 0
            ? (r.right + dx)
                  .clamp(math.min(1.0, r.left + minWidth), 1.0)
                  .toDouble()
            : r.right,
        handle.y > 0
            ? (r.bottom + dy)
                  .clamp(math.min(1.0, r.top + minHeight), 1.0)
                  .toDouble()
            : r.bottom,
      );
    });
  }

  Future<void> _scan() async {
    if (_exporting || _image == null) return;
    if (_crop == _full && _turns == 0) {
      Navigator.pop(context, const CardEdit());
      return;
    }
    setState(() => _exporting = true);
    try {
      // Render at input resolution, independently of the preview size.
      final size = _pixels;
      final crop = _selection(Offset.zero & size);
      final left = crop.left.round();
      final top = crop.top.round();
      final width = math.max(1, crop.right.round() - left);
      final height = math.max(1, crop.bottom.round() - top);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.translate(-left.toDouble(), -top.toDouble());
      _paintPhoto(canvas, _image!, _turns, Offset.zero & size);
      final picture = recorder.endRecording();
      try {
        final output = await picture.toImage(width, height);
        try {
          final bytes = await output.toByteData(format: ui.ImageByteFormat.png);
          if (bytes == null) throw const FormatException();
          if (mounted) {
            Navigator.pop(
              context,
              CardEdit(
                bytes.buffer.asUint8List(
                  bytes.offsetInBytes,
                  bytes.lengthInBytes,
                ),
              ),
            );
          }
        } finally {
          output.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not prepare the crop. Try again or use the original.',
          ),
        ),
      );
    }
  }

  Widget _preview() {
    if (_failed) {
      return const Center(
        child: Text(
          'Preview unavailable. Try scanning the original photo.',
          textAlign: TextAlign.center,
        ),
      );
    }
    if (_image == null) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        final area = (Offset.zero & viewport).deflate(18);
        if (area.isEmpty) return const SizedBox.shrink();
        final size = applyBoxFit(
          BoxFit.contain,
          _pixels,
          area.size,
        ).destination;
        final photo = Rect.fromCenter(
          center: area.center,
          width: size.width,
          height: size.height,
        );
        final selected = _selection(photo);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (details) => _startDrag(details.localPosition, selected),
          onPanUpdate: (details) => _drag(details.delta, photo),
          onPanEnd: (_) => _handle = null,
          onPanCancel: () => _handle = null,
          child: CustomPaint(
            size: viewport,
            painter: _CardPreview(_image!, _turns, photo, selected),
          ),
        );
      },
    );
  }

  Widget _controls() {
    final ready = _image != null && !_exporting;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Drag the yellow edges around the card. Drag inside to move.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: 'Rotate left',
              onPressed: ready ? () => _rotate(-1) : null,
              color: AppColors.accent,
              icon: const Icon(Icons.rotate_left_rounded, size: 28),
            ),
            TextButton.icon(
              onPressed: ready
                  ? () => setState(() {
                      _turns = 0;
                      _crop = _full;
                      _handle = null;
                    })
                  : null,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset'),
            ),
            IconButton(
              tooltip: 'Rotate right',
              onPressed: ready ? () => _rotate(1) : null,
              color: AppColors.accent,
              icon: const Icon(Icons.rotate_right_rounded, size: 28),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: ready ? _scan : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              minimumSize: const Size(0, 52),
              side: const BorderSide(color: AppColors.primary, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Scan card'),
          ),
        ),
        TextButton(
          onPressed: _exporting
              ? null
              : () => Navigator.pop(context, const CardEdit()),
          child: const Text(
            'Scan original',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_exporting,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Crop & Rotate'),
          leading: IconButton(
            tooltip: 'Cancel',
            onPressed: _exporting ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.backgroundGradient,
          ),
          child: SafeArea(
            child: _exporting
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final controls = Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        child: _controls(),
                      );
                      if (constraints.maxWidth > constraints.maxHeight &&
                          constraints.maxWidth >= 480) {
                        return Row(
                          children: [
                            Expanded(child: _preview()),
                            SizedBox(
                              width: 230,
                              child: SingleChildScrollView(child: controls),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          Expanded(child: _preview()),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: constraints.maxHeight * .52,
                            ),
                            child: SingleChildScrollView(child: controls),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

// Both preview and export use a clockwise rotation about the image center.
void _paintPhoto(Canvas canvas, ui.Image image, int turns, Rect bounds) {
  canvas.save();
  canvas.translate(bounds.center.dx, bounds.center.dy);
  canvas.rotate(turns * math.pi / 2);
  final size = turns.isEven ? bounds.size : bounds.size.flipped;
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromCenter(
      center: Offset.zero,
      width: size.width,
      height: size.height,
    ),
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}

class _CardPreview extends CustomPainter {
  const _CardPreview(this.image, this.turns, this.photo, this.selected);
  final ui.Image image;
  final int turns;
  final Rect photo;
  final Rect selected;

  @override
  void paint(Canvas canvas, Size size) {
    _paintPhoto(canvas, image, turns, photo);
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(photo)
      ..addRect(selected);
    canvas.drawPath(mask, Paint()..color = const Color(0xAE040B15));
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.accent
      ..strokeWidth = 2;
    canvas.drawRect(selected, border);
    final handle = Paint()..color = AppColors.accent;
    final outline = Paint()..color = AppColors.background;
    for (final point in [
      selected.topLeft,
      selected.topRight,
      selected.bottomLeft,
      selected.bottomRight,
    ]) {
      canvas.drawCircle(point, 8, outline);
      canvas.drawCircle(point, 6.5, handle);
    }
    for (final point in [
      selected.centerLeft,
      selected.centerRight,
      selected.topCenter,
      selected.bottomCenter,
    ]) {
      final horizontal = point.dx == selected.center.dx;
      final rect = Rect.fromCenter(
        center: point,
        width: horizontal ? 24 : 6,
        height: horizontal ? 6 : 24,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        handle,
      );
    }
  }

  @override
  bool shouldRepaint(_CardPreview old) =>
      old.image != image ||
      old.turns != turns ||
      old.photo != photo ||
      old.selected != selected;
}
