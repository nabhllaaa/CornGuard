import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cornguard_mobile/theme/app_theme.dart';

import 'result_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  // Aturan foto yang diterima aplikasi.
  static const List<String> _allowedExtensions = [
    'jpg',
    'jpeg',
    'png',
    'webp',
  ];
  static const int _maxFileBytes =
      10 * 1024 * 1024; // 10 MB, sama dengan backend
  static const String _formatHint =
      'Format JPG, JPEG, PNG, atau WEBP • Maks. 10 MB';

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  bool _isPickingImage = false;

  Future<void> _pickImage(ImageSource source) async {
    if (_isPickingImage) return;

    setState(() {
      _isPickingImage = true;
    });

    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
      );

      if (!mounted) return;

      if (image != null) {
        if (!_isAllowedFormat(image)) {
          _showMessage(
            'Format foto tidak didukung. Gunakan JPG, JPEG, PNG, atau WEBP.',
          );
          return;
        }

        final fileSizeInBytes = await image.length();

        if (!mounted) return;

        if (fileSizeInBytes > _maxFileBytes) {
          await _showFileTooLargeDialog(fileSizeInBytes);
          return;
        }

        final bytes = await image.readAsBytes();

        if (!mounted) return;

        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
        });
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak dapat mengambil foto: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImage = false;
        });
      }
    }
  }

  bool _isAllowedFormat(XFile file) {
    final name = file.name.toLowerCase();
    final mime = (file.mimeType ?? '').toLowerCase();
    final byExtension = _allowedExtensions.any((e) => name.endsWith('.$e'));
    final byMime =
        mime == 'image/jpeg' || mime == 'image/png' || mime == 'image/webp';
    return byExtension || byMime;
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showFileTooLargeDialog(int fileSizeInBytes) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.line),
        ),
        icon: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.greenSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.photo_size_select_large_outlined,
            color: AppColors.green,
            size: 30,
          ),
        ),
        title: const Text(
          'Ukuran foto terlalu besar',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Ukuran foto ${_formatSize(fileSizeInBytes)} melebihi batas 10 MB. '
          'Pilih foto yang lebih kecil.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: 14,
            height: 1.5,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              minimumSize: const Size(132, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _continueToResult() {
    if (_selectedImage == null ||
        _selectedImageBytes == null ||
        _isPickingImage) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResultScreen(image: _selectedImage!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Diagnosis tanaman'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Foto daun jagung untuk memeriksa kondisinya.',
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: _selectedImageBytes == null
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppColors.line),
                        )
                      : null,
                  child: _selectedImageBytes == null
                      ? Container(
                          color: Colors.white,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.image_outlined,
                                size: 64,
                                color: Color(0xFF0F7A4D),
                              ),
                              SizedBox(height: 12),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 20),
                                child: Text(
                                  'Ambil foto daun jagung atau pilih dari galeri',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  0,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F3EC),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        size: 18,
                                        color: Color(0xFF0F7A4D),
                                      ),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          _formatHint,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF0F7A4D),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.memory(
                              _selectedImageBytes!,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Text('Foto tidak dapat ditampilkan'),
                                );
                              },
                            ),
                          ),
                        ),
                ),
              ),

              if (_selectedImage != null && _selectedImageBytes != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${_selectedImage!.name} • ${_formatSize(_selectedImageBytes!.length)}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              OutlinedButton.icon(
                onPressed: _isPickingImage
                    ? null
                    : () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Pilih dari galeri'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F7A4D),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Color(0xFF0F7A4D)),
                ),
              ),

              const SizedBox(height: 8),

              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F7A4D),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _isPickingImage
                    ? null
                    : () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(
                  _selectedImage == null ? 'Ambil foto' : 'Ambil ulang',
                ),
              ),

              if (_isPickingImage) ...[
                const SizedBox(height: 16),
                const Center(
                  child: CircularProgressIndicator(color: Color(0xFF0F7A4D)),
                ),
              ],

              const SizedBox(height: 12),

              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F7A4D),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed:
                    _selectedImage == null ||
                        _selectedImageBytes == null ||
                        _isPickingImage
                    ? null
                    : _continueToResult,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Lanjutkan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
