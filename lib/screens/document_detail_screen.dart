import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../services/export_service.dart';

class DocumentDetailScreen extends StatefulWidget {
  final Document document;
  const DocumentDetailScreen({super.key, required this.document});

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  late Document _currentDocument;

  @override
  void initState() {
    super.initState();
    _currentDocument = widget.document;
  }

  @override
  Widget build(BuildContext context) {
    final docProvider = Provider.of<DocumentProvider>(context, listen: false);
    final exportService = ExportService();
    final images = _currentDocument.images;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(_currentDocument.title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'delete') {
                await docProvider.deleteDocument(_currentDocument.id);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Document deleted')),
                  );
                }
              } else if (value == 'pdf') {
                final fileName = _currentDocument.title.isEmpty
                    ? 'document'
                    : _currentDocument.title;
                final file = await exportService.generatePdf([
                  _currentDocument,
                ], fileName: fileName);
                await exportService.shareFile(file);
              } else if (value == 'jpg') {
                await _exportAsImage('jpg');
              } else if (value == 'jpeg') {
                await _exportAsImage('jpeg');
              } else if (value == 'png') {
                await _exportAsImage('png');
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'pdf', child: Text('Export as PDF')),
              const PopupMenuItem(value: 'jpg', child: Text('Export as JPG')),
              const PopupMenuItem(value: 'jpeg', child: Text('Export as JPEG')),
              const PopupMenuItem(value: 'png', child: Text('Export as PNG')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 16, 16, 16),
        child: Column(
          children: [
            SizedBox(
              height: 400,
              child: PageView.builder(
                itemCount: images.length,
                itemBuilder: (context, index) {
                  final imageFile = File(images[index]);
                  return Container(
                    key: UniqueKey(),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.5),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: imageFile.existsSync()
                          ? Image.file(imageFile, fit: BoxFit.contain)
                          : const Center(
                              child: Icon(Icons.broken_image, size: 64),
                            ),
                    ),
                  );
                },
              ),
            ),
            if (images.length > 1)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Page 1 / ${images.length}',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            // Crop and Compress buttons (no Edit)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showCropScreen(0),
                  icon: const Icon(Icons.crop),
                  label: const Text('Crop'),
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: () => _showCompressSheet(0),
                  icon: const Icon(Icons.compress),
                  label: const Text('Compress'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ───────── Export helpers ─────────
  Future<void> _exportAsImage(String format) async {
    try {
      final path = _currentDocument.images.first;
      final file = File(path);
      if (!file.existsSync()) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Image file not found')));
        }
        return;
      }

      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not decode image')),
          );
        }
        return;
      }

      final Uint8List encoded;
      final String ext;
      if (format == 'jpg' || format == 'jpeg') {
        encoded = img.encodeJpg(decoded, quality: 95);
        ext = 'jpg';
      } else {
        encoded = img.encodePng(decoded);
        ext = 'png';
      }

      final outFile = File('${Directory.systemTemp.path}/smartscan_export.$ext')
        ..writeAsBytesSync(encoded);

      await Share.shareXFiles([XFile(outFile.path)]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image exported as ${ext.toUpperCase()}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    }
  }

  // ───────── Crop ─────────
  Future<void> _showCropScreen(int pageIndex) async {
    final originalPath = _currentDocument.images[pageIndex];
    if (!File(originalPath).existsSync()) return;
    final croppedPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CropScreen(imagePath: originalPath)),
    );
    if (croppedPath != null && mounted) {
      final updatedImages = List<String>.from(_currentDocument.images);
      updatedImages[pageIndex] = croppedPath;
      final updatedDoc = _currentDocument.copyWith(images: updatedImages);
      await Provider.of<DocumentProvider>(
        context,
        listen: false,
      ).updateDocument(updatedDoc);
      setState(() => _currentDocument = updatedDoc);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Image cropped')));
    }
  }

  // ───────── Compress ─────────
  Future<void> _showCompressSheet(int pageIndex) async {
    final originalPath = _currentDocument.images[pageIndex];
    if (!File(originalPath).existsSync()) return;

    final newPath = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CompressSheet(imagePath: originalPath),
    );

    if (newPath != null && mounted) {
      final updatedImages = List<String>.from(_currentDocument.images);
      updatedImages[pageIndex] = newPath;
      final updatedDoc = _currentDocument.copyWith(images: updatedImages);
      await Provider.of<DocumentProvider>(
        context,
        listen: false,
      ).updateDocument(updatedDoc);
      setState(() => _currentDocument = updatedDoc);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Image compressed')));
    }
  }
}

// ====================================================================
//  USER‑FRIENDLY & THEME‑AWARE COMPRESS SHEET
// ====================================================================
class CompressSheet extends StatefulWidget {
  final String imagePath;
  const CompressSheet({super.key, required this.imagePath});

  @override
  State<CompressSheet> createState() => _CompressSheetState();
}

class _CompressSheetState extends State<CompressSheet> {
  double _quality = 80;
  double _scale = 1.0;

  double _targetKB = 0;
  bool _autoMode = false;

  img.Image? _originalImage;
  int _originalSizeBytes = 0;
  File? _previewFile;
  int _previewSizeBytes = 0;

  bool _processing = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _previewFile = File(widget.imagePath);
    _loadOriginal();
  }

  Future<void> _loadOriginal() async {
    final bytes = await _previewFile!.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded != null) {
      _originalImage = img.Image.from(decoded);
      _originalSizeBytes = bytes.length;
      _previewSizeBytes = bytes.length;
      _targetKB = _originalSizeBytes / 1024.0;
    }
    setState(() {});
    _applyCompress();
  }

  void _onSliderChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _applyCompress();
    });
  }

  Future<void> _applyCompress() async {
    if (_originalImage == null || _processing) return;
    _processing = true;

    int quality = _quality.toInt();

    if (_autoMode && _originalSizeBytes > 0) {
      final scaledImage = _scale < 1.0
          ? img.copyResize(
              _originalImage!,
              width: (_originalImage!.width * _scale).round(),
              height: (_originalImage!.height * _scale).round(),
            )
          : _originalImage!;
      final bytesAt95 = img.encodeJpg(scaledImage, quality: 95).length;
      final targetBytes = (_targetKB * 1024).round();
      quality = (95 * targetBytes / bytesAt95).round().clamp(10, 100);
    }

    img.Image adjusted = img.Image.from(_originalImage!);
    if (_scale < 1.0) {
      final newWidth = (adjusted.width * _scale).round();
      final newHeight = (adjusted.height * _scale).round();
      adjusted = img.copyResize(adjusted, width: newWidth, height: newHeight);
    }

    final bytes = img.encodeJpg(adjusted, quality: quality);
    final tempFile = File(
      '${Directory.systemTemp.path}/compress_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await tempFile.writeAsBytes(bytes);
    setState(() {
      _previewFile = tempFile;
      _previewSizeBytes = bytes.length;
      _processing = false;
    });
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext ctx) {
    final theme = Theme.of(ctx);
    final originalStr = _formatSize(_originalSizeBytes);
    final previewStr = _formatSize(_previewSizeBytes);
    final savedPercent = _originalSizeBytes > 0
        ? (100 - (_previewSizeBytes * 100 / _originalSizeBytes)).round()
        : 0;
    final qualityLabel = _autoMode
        ? 'Auto (≈ ${_quality.toInt()}%)'
        : '${_quality.toInt()}%';

    return Container(
      height: MediaQuery.of(ctx).size.height * 0.85,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor, // adapts to dark/light
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withOpacity(0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text('Compress Image', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),

          // Large live preview
          Expanded(
            flex: 5,
            child: _previewFile != null && _previewFile!.existsSync()
                ? Image.file(_previewFile!, fit: BoxFit.contain)
                : const Center(child: CircularProgressIndicator()),
          ),

          // Size information
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Original',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    Text(
                      originalStr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Compressed',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    Text(
                      previewStr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: savedPercent >= 0
                            ? Colors.green.shade700
                            : Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(
                  savedPercent >= 0 ? 'Saved $savedPercent%' : 'Size increased',
                  style: TextStyle(
                    fontSize: 12,
                    color: savedPercent >= 0
                        ? Colors.green.shade700
                        : Colors.red,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          SwitchListTile(
            title: const Text('Auto size (choose target KB)'),
            subtitle: Text(
              _autoMode
                  ? 'Quality is adjusted automatically'
                  : 'Manual quality & scale',
            ),
            value: _autoMode,
            onChanged: (v) {
              setState(() => _autoMode = v);
              if (v) _onSliderChanged();
            },
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          ),

          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (_autoMode) ...[
                    Row(
                      children: [
                        const Text(
                          'Target size',
                          style: TextStyle(fontSize: 12),
                        ),
                        Expanded(
                          child: Slider(
                            value: _targetKB,
                            min: 5,
                            max: (_originalSizeBytes / 1024).clamp(5, 50000),
                            divisions: ((_originalSizeBytes / 1024) - 5)
                                .round()
                                .clamp(1, 1000),
                            onChanged: (v) {
                              setState(() => _targetKB = v);
                              _onSliderChanged();
                            },
                          ),
                        ),
                        SizedBox(
                          width: 55,
                          child: Text(
                            '${_targetKB.toInt()} KB',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text(
                          'Est. quality',
                          style: TextStyle(fontSize: 12),
                        ),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: _quality / 100,
                            backgroundColor: theme.colorScheme.onSurface
                                .withOpacity(0.1),
                            color: theme.colorScheme.primary,
                            minHeight: 6,
                          ),
                        ),
                        SizedBox(
                          width: 55,
                          child: Text(
                            qualityLabel,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Quality', style: TextStyle(fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: _quality,
                            min: 10,
                            max: 100,
                            divisions: 90,
                            onChanged: (v) {
                              setState(() {
                                _quality = v;
                                _autoMode = false;
                              });
                              _onSliderChanged();
                            },
                          ),
                        ),
                        Text(
                          '${_quality.toInt()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        const Text('Quality', style: TextStyle(fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: _quality,
                            min: 10,
                            max: 100,
                            divisions: 90,
                            onChanged: (v) {
                              setState(() => _quality = v);
                              _onSliderChanged();
                            },
                          ),
                        ),
                        Text(
                          '${_quality.toInt()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Scale', style: TextStyle(fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: _scale,
                            min: 0.1,
                            max: 1.0,
                            divisions: 9,
                            onChanged: (v) {
                              setState(() => _scale = v);
                              _onSliderChanged();
                            },
                          ),
                        ),
                        Text(
                          '${(_scale * 100).toInt()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, _previewFile!.path),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ====================================================================
//  CROP SCREEN – unchanged
// ====================================================================
class CropScreen extends StatefulWidget {
  final String imagePath;
  const CropScreen({super.key, required this.imagePath});
  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  final GlobalKey _imageKey = GlobalKey();
  Rect _cropRect = Rect.zero;
  bool _initialized = false;
  _DragTarget? _dragTarget;
  Offset? _lastFocalPoint;
  Size? _imageDisplaySize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateInitialRect());
  }

  void _updateInitialRect() {
    final r = _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (r == null) return;
    final sz = r.size;
    setState(() {
      _imageDisplaySize = sz;
      final w = sz.width * 0.8, h = sz.height * 0.8;
      _cropRect = Rect.fromLTWH((sz.width - w) / 2, (sz.height - h) / 2, w, h);
      _initialized = true;
    });
  }

  void _moveRect(Offset d) {
    setState(() {
      _cropRect = _cropRect.shift(d);
      _clampRect();
    });
  }

  void _resizeCorner(_DragTarget t, Offset d) {
    setState(() {
      double l = _cropRect.left,
          tp = _cropRect.top,
          r = _cropRect.right,
          b = _cropRect.bottom;
      switch (t) {
        case _DragTarget.topLeft:
          l += d.dx;
          tp += d.dy;
          break;
        case _DragTarget.topRight:
          r += d.dx;
          tp += d.dy;
          break;
        case _DragTarget.bottomLeft:
          l += d.dx;
          b += d.dy;
          break;
        case _DragTarget.bottomRight:
          r += d.dx;
          b += d.dy;
          break;
        default:
          return;
      }
      if (l < r && tp < b) _cropRect = Rect.fromLTRB(l, tp, r, b);
      _clampRect();
    });
  }

  void _clampRect() {
    if (_imageDisplaySize == null) return;
    final w = _imageDisplaySize!.width, h = _imageDisplaySize!.height;
    if (_cropRect.left < 0)
      _cropRect = _cropRect.shift(Offset(-_cropRect.left, 0));
    if (_cropRect.top < 0)
      _cropRect = _cropRect.shift(Offset(0, -_cropRect.top));
    if (_cropRect.right > w)
      _cropRect = _cropRect.shift(Offset(w - _cropRect.right, 0));
    if (_cropRect.bottom > h)
      _cropRect = _cropRect.shift(Offset(0, h - _cropRect.bottom));
  }

  Future<void> _applyCrop() async {
    if (!_initialized) return;
    final rb = _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) return;
    final sz = rb.size;
    final orig = img.decodeImage(File(widget.imagePath).readAsBytesSync());
    if (orig == null) return;
    final sx = orig.width / sz.width, sy = orig.height / sz.height;
    final x = (_cropRect.left * sx).round(),
        y = (_cropRect.top * sy).round(),
        w = (_cropRect.width * sx).round(),
        h = (_cropRect.height * sy).round();
    final cropped = img.copyCrop(orig, x: x, y: y, width: w, height: h);
    final f = File(
      '${Directory.systemTemp.path}/crop_${DateTime.now().millisecondsSinceEpoch}.jpg',
    )..writeAsBytesSync(img.encodeJpg(cropped, quality: 95));
    if (mounted) Navigator.pop(context, f.path);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Drag corners to crop'),
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    body: GestureDetector(
      onPanStart: (_) {},
      onPanUpdate: (d) {
        final g = d.globalPosition;
        setState(() {
          if (_dragTarget == null) {
            _dragTarget = _hitTest(g);
            _lastFocalPoint = g;
          }
          final delta = g - (_lastFocalPoint ?? g);
          if (_dragTarget == _DragTarget.body)
            _moveRect(delta);
          else if (_dragTarget != null)
            _resizeCorner(_dragTarget!, delta);
          _lastFocalPoint = g;
        });
      },
      onPanEnd: (_) {
        _dragTarget = null;
        _lastFocalPoint = null;
      },
      child: Stack(
        key: _imageKey,
        children: [
          Image.file(
            File(widget.imagePath),
            fit: BoxFit.contain,
            width: MediaQuery.of(context).size.width,
          ),
          if (_initialized)
            Positioned.fill(
              child: IgnorePointer(
                child: ClipPath(
                  clipper: _CropClipper(cropRect: _cropRect),
                  child: Container(color: Colors.black54),
                ),
              ),
            ),
          if (_initialized)
            Positioned(
              left: _cropRect.left,
              top: _cropRect.top,
              width: _cropRect.width,
              height: _cropRect.height,
              child: IgnorePointer(child: CustomPaint(painter: _GridPainter())),
            ),
          if (_initialized) ...[
            _CornerHandle(rect: _cropRect, corner: _DragTarget.topLeft),
            _CornerHandle(rect: _cropRect, corner: _DragTarget.topRight),
            _CornerHandle(rect: _cropRect, corner: _DragTarget.bottomLeft),
            _CornerHandle(rect: _cropRect, corner: _DragTarget.bottomRight),
          ],
        ],
      ),
    ),
    persistentFooterButtons: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 24),
          FilledButton(onPressed: _applyCrop, child: const Text('Crop')),
        ],
      ),
    ],
  );

  _DragTarget? _hitTest(Offset g) {
    final rb = _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) return null;
    final loc = rb.globalToLocal(g);
    const hs = 30.0;
    if (_cropRect.contains(loc)) {
      if ((loc - Offset(_cropRect.left, _cropRect.top)).distance < hs)
        return _DragTarget.topLeft;
      if ((loc - Offset(_cropRect.right, _cropRect.top)).distance < hs)
        return _DragTarget.topRight;
      if ((loc - Offset(_cropRect.left, _cropRect.bottom)).distance < hs)
        return _DragTarget.bottomLeft;
      if ((loc - Offset(_cropRect.right, _cropRect.bottom)).distance < hs)
        return _DragTarget.bottomRight;
      return _DragTarget.body;
    }
    return null;
  }
}

enum _DragTarget { topLeft, topRight, bottomLeft, bottomRight, body }

class _CornerHandle extends StatelessWidget {
  final Rect rect;
  final _DragTarget corner;
  const _CornerHandle({required this.rect, required this.corner});
  @override
  Widget build(BuildContext c) {
    Offset p;
    switch (corner) {
      case _DragTarget.topLeft:
        p = Offset(rect.left, rect.top);
        break;
      case _DragTarget.topRight:
        p = Offset(rect.right, rect.top);
        break;
      case _DragTarget.bottomLeft:
        p = Offset(rect.left, rect.bottom);
        break;
      default:
        p = Offset(rect.right, rect.bottom);
    }
    return Positioned(
      left: p.dx - 12,
      top: p.dy - 12,
      child: Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _CropClipper extends CustomClipper<Path> {
  final Rect cropRect;
  _CropClipper({required this.cropRect});
  @override
  Path getClip(Size s) => Path()
    ..addRect(Offset.zero & s)
    ..addRRect(RRect.fromRectAndRadius(cropRect, Radius.zero))
    ..fillType = PathFillType.evenOdd;
  @override
  bool shouldReclip(covariant _CropClipper old) => old.cropRect != cropRect;
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    c.drawLine(Offset(s.width / 3, 0), Offset(s.width / 3, s.height), p);
    c.drawLine(
      Offset(2 * s.width / 3, 0),
      Offset(2 * s.width / 3, s.height),
      p,
    );
    c.drawLine(Offset(0, s.height / 3), Offset(s.width, s.height / 3), p);
    c.drawLine(
      Offset(0, 2 * s.height / 3),
      Offset(s.width, 2 * s.height / 3),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
