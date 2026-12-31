import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({super.key, required this.bytes});
  final Uint8List bytes;

  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  ui.Image? _image;
  bool _failed = false;
  bool _exporting = false;
  int _turns = 0;
  double _zoom = 1;
  double _startZoom = 1;
  // Pan is measured in fractions of the crop width, independent of screen size.
  Offset _pan = Offset.zero;
  Offset _anchor = Offset.zero;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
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

  void _move(double zoom, Offset pan) {
    final image = _image!;
    final width = _turns.isEven ? image.width : image.height;
    final height = _turns.isEven ? image.height : image.width;
    final scale = zoom / math.min(width, height);
    final x = math.max(0.0, (width * scale - 1) / 2);
    final y = math.max(0.0, (height * scale - 1) / 2);
    setState(() {
      _zoom = zoom;
      _pan = Offset(
        pan.dx.clamp(-x, x).toDouble(),
        pan.dy.clamp(-y, y).toDouble(),
      );
    });
  }

  void _rotate(int step) {
    _turns = (_turns + step) % 4;
    _move(_zoom, Offset(-step * _pan.dy, step * _pan.dx));
  }

  _PhotoPainter get _painter => _PhotoPainter(_image!, _turns, _zoom, _pan);

  Future<void> _done() async {
    if (_exporting || _image == null) return;
    setState(() => _exporting = true);
    try {
      final recorder = ui.PictureRecorder();
      // Render the same square as the preview, without the circular guide.
      _painter.paint(Canvas(recorder), const Size.square(512));
      final picture = recorder.endRecording();
      try {
        final output = await picture.toImage(512, 512);
        try {
          final data = await output.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw const FormatException();
          if (mounted) {
            Navigator.pop(
              context,
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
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
          content: Text('Could not crop photo. Please try again.'),
        ),
      );
    }
  }

  Widget _preview(double side) {
    final center = Offset(side / 2, side / 2);
    return Center(
      child: SizedBox.square(
        dimension: side,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _startZoom = _zoom;
            _anchor =
                ((details.localFocalPoint - center) / side - _pan) / _zoom;
          },
          onScaleUpdate: (details) {
            final z = (_startZoom * details.scale).clamp(1.0, 6.0).toDouble();
            _move(z, (details.localFocalPoint - center) / side - _anchor * z);
          },
          child: ClipRect(
            child: CustomPaint(
              painter: _painter,
              foregroundPainter: const _AvatarGuide(),
            ),
          ),
        ),
      ),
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
          actions: [
            TextButton(
              onPressed: _exporting || _image == null ? null : _done,
              child: const Text('Done'),
            ),
          ],
        ),
        body: SafeArea(
          child: _failed
              ? const Center(
                  child: Text('Cannot open this photo. Choose another image.'),
                )
              : _image == null || _exporting
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) => _preview(
                            math.min(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Drag to move. Pinch to zoom.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.zoom_out),
                          Expanded(
                            child: Slider(
                              min: 1,
                              max: 6,
                              value: _zoom,
                              semanticFormatterCallback: (v) =>
                                  '${v.toStringAsFixed(1)} times',
                              onChanged: (v) => _move(v, _pan * (v / _zoom)),
                            ),
                          ),
                          const Icon(Icons.zoom_in),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: 'Rotate left',
                            onPressed: () => _rotate(-1),
                            icon: const Icon(
                              Icons.rotate_left,
                              color: AppColors.accent,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              _turns = 0;
                              _move(1, Offset.zero);
                            },
                            child: const Text('Reset'),
                          ),
                          IconButton(
                            tooltip: 'Rotate right',
                            onPressed: () => _rotate(1),
                            icon: const Icon(
                              Icons.rotate_right,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.image, this.turns, this.zoom, this.pan);
  final ui.Image image;
  final int turns;
  final double zoom;
  final Offset pan;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final scale = side * zoom / math.min(image.width, image.height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((.5 + pan.dx) * side, (.5 + pan.dy) * side);
    canvas.rotate(turns * math.pi / 2);
    canvas.scale(scale);
    canvas.drawImage(
      image,
      Offset(-image.width / 2, -image.height / 2),
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoPainter old) =>
      image != old.image ||
      turns != old.turns ||
      zoom != old.zoom ||
      pan != old.pan;
}

class _AvatarGuide extends CustomPainter {
  const _AvatarGuide();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addOval(rect);
    canvas.drawPath(mask, Paint()..color = const Color(0x99000000));
    canvas.drawOval(
      rect.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_AvatarGuide old) => false;
}
