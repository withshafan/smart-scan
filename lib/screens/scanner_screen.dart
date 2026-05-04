import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/document_provider.dart';
import '../models/document.dart';

enum CaptureMode { single, batch }

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  CaptureMode _mode = CaptureMode.single;
  bool _isProcessing = false;
  final List<String> _batchImages = [];
  String _selectedCategory = 'Others';
  // selected indices for the batch gallery
  final Set<int> _selectedIndexes = {};

  final List<String> _categories = [
    'Certificates',
    'Tests',
    'Receipts',
    'Notes',
    'IDs',
    'Others',
  ];

  // ───────── Single capture ─────────
  Future<void> _captureSingle() async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (photo != null) {
      final accepted = await _showSinglePreview(photo.path);
      if (accepted == true) {
        final metadata = await _showMetadataDialog();
        if (metadata != null) {
          await _saveSingle(
            imagePath: photo.path,
            title: metadata['title'] ?? 'Untitled',
            category: metadata['category'] ?? 'Others',
          );
        }
      }
    }
  }

  // ───────── Batch: capture one photo, then return to gallery ─────────
  Future<void> _captureOneBatchPhoto() async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (photo != null) {
      _batchImages.add(photo.path);
      _selectedIndexes.add(_batchImages.length - 1);
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Page ${_batchImages.length} captured'),
            duration: const Duration(milliseconds: 400),
          ),
        );
      }
    }
  }

  Future<void> _openCameraForBatch() async {
    await _captureOneBatchPhoto();
  }

  // ───────── Done ─────────
  Future<void> _finishBatch() async {
    if (_batchImages.isEmpty) return;

    final selectedPaths = _selectedIndexes.map((i) => _batchImages[i]).toList();
    if (selectedPaths.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No pages selected')));
      return;
    }

    final metadata = await _showMetadataDialog();
    if (metadata != null) {
      await _saveBatch(
        selectedImages: selectedPaths,
        title: metadata['title'] ?? 'Untitled',
        category: metadata['category'] ?? 'Others',
      );
    }
  }

  // ───────── Save batch (with error handling) ─────────
  Future<void> _saveBatch({
    required List<String> selectedImages,
    required String title,
    required String category,
  }) async {
    setState(() => _isProcessing = true);
    try {
      String combinedText = '';
      for (final path in selectedImages) {
        try {
          final recognizer = TextRecognizer(
            script: TextRecognitionScript.latin,
          );
          final inputImage = InputImage.fromFile(File(path));
          final result = await recognizer.processImage(inputImage);
          if (result.text.isNotEmpty) {
            combinedText += (combinedText.isEmpty ? '' : '\n') + result.text;
          }
          await recognizer.close();
        } catch (_) {}
      }

      final docProvider = Provider.of<DocumentProvider>(context, listen: false);
      final doc = Document(
        title: title,
        extractedText: combinedText,
        category: category,
        images: selectedImages,
        pageCount: selectedImages.length,
      );
      await docProvider.saveDocument(doc);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Document saved with ${selectedImages.length} pages'),
          ),
        );
        Navigator.pop(context); // success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ───────── Save single (with error handling) ─────────
  Future<void> _saveSingle({
    required String imagePath,
    required String title,
    required String category,
  }) async {
    setState(() => _isProcessing = true);
    try {
      String text = '';
      try {
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        final inputImage = InputImage.fromFile(File(imagePath));
        final result = await recognizer.processImage(inputImage);
        text = result.text;
        await recognizer.close();
      } catch (_) {}

      final docProvider = Provider.of<DocumentProvider>(context, listen: false);
      final doc = Document(
        title: title,
        extractedText: text,
        category: category,
        images: [imagePath],
      );
      await docProvider.saveDocument(doc);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Document saved!')));
        Navigator.pop(context); // success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ───────── Single preview ─────────
  Future<bool?> _showSinglePreview(String imagePath) async {
    if (!File(imagePath).existsSync()) return null;
    return showModalBottomSheet<bool?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.75,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: Image.file(File(imagePath), fit: BoxFit.contain)),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _actionButton(
                      'Retake',
                      Icons.refresh,
                      Colors.red,
                      () => Navigator.pop(ctx, null),
                    ),
                    _actionButton(
                      'Accept',
                      Icons.check,
                      Colors.green,
                      () => Navigator.pop(ctx, true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ───────── Metadata dialog ─────────
  Future<Map<String, String>?> _showMetadataDialog() async {
    String title = 'Untitled';
    String category = _selectedCategory;

    return showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Document Info'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => title = val,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) => category = val ?? 'Others',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, {'title': title, 'category': category}),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // ───────── Gallery import ─────────
  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage();
    if (images.isEmpty) return;

    for (final image in images) {
      if (_mode == CaptureMode.single) {
        final metadata = await _showMetadataDialog();
        if (metadata != null) {
          await _saveSingle(
            imagePath: image.path,
            title: metadata['title'] ?? 'Untitled',
            category: metadata['category'] ?? 'Others',
          );
        }
      } else {
        _batchImages.add(image.path);
        _selectedIndexes.add(_batchImages.length - 1);
      }
    }
    setState(() {});
  }

  // ───────── UI ─────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _mode == CaptureMode.batch && _batchImages.isNotEmpty
              ? 'Batch'
              : 'Scan Document',
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: _mode == CaptureMode.batch && _batchImages.isNotEmpty
            ? [
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove selected',
                  onPressed: _selectedIndexes.isNotEmpty
                      ? () {
                          setState(() {
                            final toRemove = _selectedIndexes.toList()
                              ..sort((a, b) => b.compareTo(a));
                            for (final i in toRemove) {
                              _batchImages.removeAt(i);
                            }
                            _selectedIndexes.clear();
                          });
                        }
                      : null,
                ),
                TextButton.icon(
                  onPressed: _finishBatch,
                  icon: const Icon(Icons.done),
                  label: const Text('Done'),
                ),
              ]
            : null,
      ),
      body: _isProcessing
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _modeChip('Single', CaptureMode.single),
                        const SizedBox(width: 12),
                        _modeChip('Batch', CaptureMode.batch),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _mode == CaptureMode.batch && _batchImages.isNotEmpty
                        ? _buildBatchGallery()
                        : _buildCapturePrompt(),
                  ),
                ],
              ),
            ),
    );
  }

  // ───────── Batch gallery with green border, no tick ─────────
  Widget _buildBatchGallery() {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: _batchImages.length,
              itemBuilder: (context, index) {
                final isSelected = _selectedIndexes.contains(index);
                return GestureDetector(
                  onTap: () => _previewBatchImage(index),
                  onLongPress: () {
                    setState(() {
                      if (isSelected) {
                        _selectedIndexes.remove(index);
                      } else {
                        _selectedIndexes.add(index);
                      }
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? Colors.green : Colors.grey.shade300,
                        width: isSelected ? 3 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.file(
                        File(_batchImages[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              FilledButton.icon(
                onPressed: _openCameraForBatch,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Camera'),
              ),
              OutlinedButton.icon(
                onPressed: _pickFromGallery,
                icon: const Icon(Icons.photo_library),
                label: const Text('Gallery'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────── Preview a single batch image ─────────
  Future<void> _previewBatchImage(int index) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _BatchImagePreview(imagePath: _batchImages[index], index: index),
      ),
    );

    if (result == true) {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (photo != null) {
        setState(() {
          _batchImages[index] = photo.path;
          _selectedIndexes.add(index);
        });
      }
    }
  }

  Widget _buildCapturePrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.primaryContainer,
              ),
              child: Icon(
                Icons.document_scanner,
                size: 48,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _mode == CaptureMode.single
                  ? 'Single Document'
                  : 'Batch Scanning',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              _mode == CaptureMode.single
                  ? 'Take one photo, review, and save.'
                  : 'Take as many photos as you like. Close the camera when done.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () {
                if (_mode == CaptureMode.single) {
                  _captureSingle();
                } else {
                  _openCameraForBatch();
                }
              },
              icon: const Icon(Icons.camera_alt),
              label: const Text('Open Camera'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(200, 48),
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickFromGallery,
              icon: const Icon(Icons.photo_library),
              label: const Text('Gallery'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeChip(String label, CaptureMode mode) {
    final active = _mode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) => setState(() => _mode = mode),
      selectedColor: Theme.of(context).colorScheme.primaryContainer,
      backgroundColor: Colors.grey.shade100,
    );
  }
}

// ───────── Full‑screen batch image preview ─────────
class _BatchImagePreview extends StatelessWidget {
  final String imagePath;
  final int index;

  const _BatchImagePreview({required this.imagePath, required this.index});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Page ${index + 1}'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Retake',
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          child: Image.file(File(imagePath), fit: BoxFit.contain),
        ),
      ),
    );
  }
}
