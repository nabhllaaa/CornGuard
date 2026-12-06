import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/disease_info.dart';
import '../services/api_services.dart';
import '../theme/app_theme.dart';
import '../widgets/recommendation_view.dart';
import '../widgets/cornguard_logo.dart';

class ResultScreen extends StatefulWidget {
  final XFile image;

  const ResultScreen({super.key, required this.image});

  static const Color cream = AppColors.background;
  static const Color green = AppColors.green;
  static const Color darkGreen = AppColors.greenDark;
  static const Color brown = AppColors.inkSoft;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Map<String, dynamic>? result;
  bool isLoading = true;
  String? errorMessage;

  void _goHome() {
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  @override
  void initState() {
    super.initState();
    _runDiagnosis();
  }

  Future<void> _runDiagnosis() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
        result = null;
      });
    }

    try {
      final response = await ApiServices.diagnoseImage(widget.image);

      if (!mounted) return;

      setState(() {
        result = response;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  double? _confidence() {
    final value = result?['kepercayaan'];
    if (value is! num) return null;

    double confidence = value.toDouble();
    if (confidence <= 1) {
      confidence *= 100;
    }

    return confidence.clamp(0, 100).toDouble();
  }

  String _recommendationText() {
    final value = result?['rekomendasi'];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return 'Belum ada rekomendasi penanganan khusus untuk hasil ini.';
  }

  Color _toneFor(String? label) {
    return DiseaseInfo.of(label ?? '').color;
  }

  String _statusFor(String? label) {
    final value = DiseaseInfo.bucket(label ?? '').toLowerCase();
    if (value == 'healthy') return 'Tanaman sehat';
    if (value == 'anomali') return 'Perlu foto ulang';
    if (value == 'bulai') return 'Perlu tindakan segera';
    return 'Perlu penanganan';
  }

  // Helper untuk memilih gambar Bounding Box (Network) atau Foto Mentah (Memory)
  Widget _buildSampleImage() {
    final String? processedImageUrl = result?['image_url']?.toString();

    if (processedImageUrl != null && processedImageUrl.isNotEmpty) {
      return Image.network(
        processedImageUrl,
        fit: BoxFit.contain,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) {
          return _buildLocalImage();
        },
      );
    }

    return _buildLocalImage();
  }

  Widget _buildLocalImage() {
    return FutureBuilder<Uint8List>(
      future: widget.image.readAsBytes(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(40.0),
            child: Center(
              child: CircularProgressIndicator(color: ResultScreen.green),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(20.0),
            child: Center(child: Text('Foto tidak dapat ditampilkan.')),
          );
        }

        return Image.memory(
          snapshot.data!,
          fit: BoxFit.contain,
          width: double.infinity,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final penyakit = result?['penyakit']?.toString();
    final confidence = _confidence();
    final recommendationText = _recommendationText();
    final hasResult = result != null && penyakit != null;
    final resultTone = _toneFor(penyakit);

    return Scaffold(
      backgroundColor: ResultScreen.cream,
      appBar: AppBar(
        backgroundColor: ResultScreen.cream,
        foregroundColor: ResultScreen.brown,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          children: [
            CornGuardLogo(size: 30),
            SizedBox(width: 8),
            Text(
              'CornGuard',
              style: TextStyle(
                color: ResultScreen.darkGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            const Text(
              'HASIL PEMERIKSAAN',
              style: TextStyle(
                color: ResultScreen.green,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Hasil Deteksi',
              style: TextStyle(
                color: ResultScreen.darkGreen,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),

            // CARD FOTO SAMPEL
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('FOTO SAMPEL'),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      child: _buildSampleImage(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: ResultScreen.green,
                        size: 17,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Foto berhasil dianalisis',
                        style: TextStyle(
                          color: ResultScreen.green,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 15),

            // CARD HASIL IDENTIFIKASI
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasResult) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(child: _Label('HASIL IDENTIFIKASI')),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: resultTone.withValues(alpha: 0.08),
                            border: Border.all(
                              color: resultTone.withValues(alpha: 0.24),
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _statusFor(penyakit),
                            style: TextStyle(
                              color: resultTone,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else
                    const _Label('HASIL IDENTIFIKASI'),
                  const SizedBox(height: 12),
                  if (isLoading) ...[
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 22),
                        child: Column(
                          children: [
                            CircularProgressIndicator(
                              color: ResultScreen.green,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Sedang menganalisis daun jagung...',
                              style: TextStyle(
                                color: ResultScreen.brown,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (errorMessage != null) ...[
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 42,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Deteksi Belum Berhasil',
                      style: TextStyle(
                        color: ResultScreen.darkGreen,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: ResultScreen.brown,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _runDiagnosis,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba Deteksi Lagi'),
                    ),
                  ] else if (hasResult) ...[
                    Text(
                      DiseaseInfo.of(penyakit).name,
                      style: const TextStyle(
                        color: ResultScreen.darkGreen,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tingkat keyakinan model',
                          style: TextStyle(
                            color: ResultScreen.brown,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          confidence == null
                              ? 'Tidak tersedia'
                              : '${confidence.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: resultTone,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: confidence == null ? 0 : confidence / 100,
                        minHeight: 10,
                        backgroundColor: const Color(0xFFEAEFE4),
                        color: resultTone,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            const _SectionTitle(
              eyebrow: 'LANGKAH BERIKUTNYA',
              title: 'Rekomendasi Penanganan',
              icon: Icons.task_alt,
            ),
            const SizedBox(height: 12),

            // CARD REKOMENDASI UTUH
            if (isLoading || errorMessage != null)
              _card(
                child: Text(
                  isLoading
                      ? 'Menunggu hasil diagnosis...'
                      : 'Rekomendasi belum tersedia.',
                  style: const TextStyle(
                    color: ResultScreen.brown,
                    fontSize: 16,
                    height: 1.7,
                  ),
                ),
              )
            else
              RecommendationView(
                text: recommendationText,
                isHealthy: DiseaseInfo.bucket(penyakit ?? '') == 'Healthy',
              ),

            const SizedBox(height: 22),

            FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Periksa foto lain'),
              style: FilledButton.styleFrom(
                backgroundColor: ResultScreen.green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 1,
        onDestinationSelected: (index) {
          if (index == 0) _goHome();
          if (index == 1) Navigator.pop(context);
          if (index == 2) {
            Navigator.pushNamedAndRemoveUntil(
              context,
              '/history',
              (route) => route.isFirst,
            );
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_camera_outlined),
            selectedIcon: Icon(Icons.photo_camera_rounded),
            label: 'Diagnosis',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
        ],
      ),
    );
  }

  static Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE3D2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A514638),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: ResultScreen.green,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.3,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String eyebrow;
  final String title;
  final IconData icon;

  const _SectionTitle({
    required this.eyebrow,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: ResultScreen.green,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  color: ResultScreen.darkGreen,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFE8EDDB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: ResultScreen.green),
        ),
      ],
    );
  }
}
