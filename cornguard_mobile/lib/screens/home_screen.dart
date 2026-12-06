import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:cornguard_mobile/screens/crop_photo_screen.dart';
import 'package:cornguard_mobile/models/disease_info.dart';
import 'package:cornguard_mobile/models/history_entry.dart';
import 'package:cornguard_mobile/services/api_services.dart';
import 'package:cornguard_mobile/theme/app_theme.dart';
import 'package:cornguard_mobile/widgets/cornguard_logo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _latestDiagnosis;
  bool _loadingDiagnosis = true;

  String _username = 'Pengguna';
  String? _email;
  Uint8List? _photo;

  String get _initials {
    final n = _username.trim();
    if (n.isEmpty) return '?';
    return n.substring(0, n.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> _loadProfile() async {
    final name = await ApiServices.getSavedUsername();
    final email = await ApiServices.getSavedEmail();
    final photo = await ApiServices.getProfilePhoto(name);
    if (!mounted) return;
    setState(() {
      _username = name;
      _email = email;
      _photo = photo;
    });
  }

  // Foto hasil crop dikecilkan ke maks. 400x400 (JPEG) supaya ringan disimpan.
  Uint8List _prepareAvatar(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    final size = decoded.width > 400 ? 400 : decoded.width;
    final resized = img.copyResize(decoded, width: size, height: size);
    return Uint8List.fromList(img.encodeJpg(resized, quality: 85));
  }

  Future<void> _pickPhoto(void Function(void Function()) setDialog) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 90,
    );
    if (picked == null) return;
    final original = await picked.readAsBytes();
    if (!mounted) return;

    // Buka layar crop; hasilnya null jika pengguna membatalkan.
    final cropped = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(builder: (_) => CropPhotoScreen(image: original)),
    );
    if (cropped == null) return;

    final bytes = _prepareAvatar(cropped);
    await ApiServices.setProfilePhoto(_username, bytes);
    if (!mounted) return;
    setState(() => _photo = bytes);
    setDialog(() {});
  }

  Future<void> _removePhoto(void Function(void Function()) setDialog) async {
    await ApiServices.setProfilePhoto(_username, null);
    if (!mounted) return;
    setState(() => _photo = null);
    setDialog(() {});
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _fetchLatestDiagnosis();
  }

  // Mengambil diagnosa paling baru dari backend API
  Future<void> _fetchLatestDiagnosis() async {
    try {
      final historyList = await ApiServices.getHistory();
      if (!mounted) return;

      setState(() {
        if (historyList.isNotEmpty) {
          _latestDiagnosis = historyList.first as Map<String, dynamic>;
        }
        _loadingDiagnosis = false;
      });
    } catch (_) {
      if (!mounted) return;
      // Sesi berakhir (refresh token ditolak) -> kembali ke halaman login.
      if (!await ApiServices.isLoggedIn()) {
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        return;
      }
      setState(() => _loadingDiagnosis = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    await ApiServices.logout();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ringkasan dari riwayat diagnosis akun yang sedang login.
  Widget _statsSection(Future<List<dynamic>> future) {
    return FutureBuilder<List<dynamic>>(
      future: future,
      builder: (context, snap) {
        const pad = EdgeInsets.only(top: 16);
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: pad,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        if (snap.hasError || snap.data == null) {
          return const Padding(
            padding: pad,
            child: Text(
              'Ringkasan tidak dapat dimuat.',
              style: TextStyle(fontSize: 14, color: AppColors.inkSoft),
            ),
          );
        }
        final items = snap.data!
            .map(
              (e) =>
                  HistoryEntry.fromHistory(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
        if (items.isEmpty) {
          return const Padding(
            padding: pad,
            child: Text(
              'Belum ada diagnosis.',
              style: TextStyle(fontSize: 14, color: AppColors.inkSoft),
            ),
          );
        }

        final sehat = items
            .where((e) => DiseaseInfo.bucket(e.disease) == 'Healthy')
            .length;
        final counts = <String, int>{};
        for (final e in items) {
          final label = DiseaseInfo.bucket(e.disease);
          if (label == 'Healthy') continue;
          counts[label] = (counts[label] ?? 0) + 1;
        }
        String? paling;
        if (counts.isNotEmpty) {
          paling = counts.entries
              .reduce((a, b) => b.value > a.value ? b : a)
              .key;
        }
        final terakhir = items
            .map((e) => e.createdAt)
            .reduce((a, b) => b.isAfter(a) ? b : a);

        return Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 1),
              _statRow('Total diagnosis', '${items.length}'),
              _statRow('Daun sehat', '$sehat'),
              _statRow('Daun terindikasi penyakit', '${items.length - sehat}'),
              if (paling != null)
                _statRow('Penyakit tersering', DiseaseInfo.of(paling).name),
              _statRow('Pemeriksaan terakhir', formatTanggalJam(terakhir)),
            ],
          ),
        );
      },
    );
  }

  void _showProfileDialog(BuildContext context) {
    final statsFuture = ApiServices.getHistory();
    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: _fontTheme(context),
        child: StatefulBuilder(
          builder: (ctx, setDialog) => Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 20,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 440,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.76,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Profil Pengguna',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: MediaQuery.sizeOf(ctx).width < 380
                                ? 34
                                : 40,
                            backgroundColor: AppColors.greenSoft,
                            backgroundImage: _photo != null
                                ? MemoryImage(_photo!)
                                : null,
                            child: _photo == null
                                ? Text(
                                    _initials,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      color: AppColors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Material(
                              color: AppColors.green,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => _pickPhoto(setDialog),
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(
                                    Icons.camera_alt_outlined,
                                    size: 17,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _username,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (_email != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        _email!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                    if (_photo != null)
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _removePhoto(setDialog),
                          icon: const Icon(Icons.delete_outline, size: 17),
                          label: const Text('Hapus foto'),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFB91C1C),
                            backgroundColor: Colors.transparent,
                            overlayColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    const Divider(height: 1),
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Ringkasan diagnosis',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _statsSection(statsFuture),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _logout(context);
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text('Keluar / Ganti Akun'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  void _openCamera() => Navigator.pushNamed(
    context,
    '/camera',
  ).then((_) => _fetchLatestDiagnosis());

  void _openHistory() => Navigator.pushNamed(
    context,
    '/history',
  ).then((_) => _fetchLatestDiagnosis());

  void _openReferences() => Navigator.pushNamed(context, '/referensi');

  /// Tema global sudah memakai font Inter (lihat AppTheme), jadi cukup pakai tema yang ada.
  ThemeData _fontTheme(BuildContext context) => Theme.of(context);

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 390;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          onRefresh: _fetchLatestDiagnosis,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              compact ? 12 : 16,
              compact ? 14 : 20,
              compact ? 18 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 20),
                _buildHero(),
                SizedBox(height: compact ? 20 : 28),
                const Text(
                  'Cara kerja',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 340 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.15;
                    final gap = compact ? 6.0 : 10.0;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _StepCard(
                            icon: Icons.photo_camera_outlined,
                            title: 'Foto daun',
                            caption: 'Ambil dari dekat',
                            compact: compact,
                          ),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: _StepCard(
                            icon: Icons.auto_awesome,
                            title: 'Analisis AI',
                            caption: 'Hasil dalam detik',
                            compact: compact,
                          ),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: _StepCard(
                            icon: Icons.task_alt,
                            title: 'Penanganan',
                            caption: 'Saran perawatan',
                            compact: compact,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                SizedBox(height: compact ? 20 : 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Diagnosis terakhir',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextButton(
                      onPressed: _openHistory,
                      child: const Text('Lihat semua'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildLatestDiagnosisCard(),
                SizedBox(height: compact ? 20 : 28),
                _buildDiseaseClasses(compact: compact),
                SizedBox(height: compact ? 20 : 28),
                _buildPhotoTips(compact: compact),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {
          if (i == 1) _openCamera();
          if (i == 2) _openHistory();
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

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A14201A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const CornGuardLogo(size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  style: const TextStyle(fontSize: 14, color: AppColors.inkSoft),
                ),
                Text(
                  _username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu akun',
            onSelected: (value) async {
              if (value == 'profile') {
                _showProfileDialog(context);
              } else if (value == 'logout') {
                await _logout(context);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'profile',
                height: 52,
                child: Row(
                  children: [
                    Icon(Icons.person_outline, color: AppColors.green, size: 24),
                    SizedBox(width: 10),
                    Text('Profil Saya'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                height: 52,
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red, size: 24),
                    SizedBox(width: 10),
                    Text('Keluar', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
            child: CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.greenSoft,
              backgroundImage: _photo != null ? MemoryImage(_photo!) : null,
              child: _photo == null
                  ? Text(
                      _initials,
                      style: const TextStyle(
                        fontSize: 18,
                        color: AppColors.green,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.greenDark,
        borderRadius: BorderRadius.circular(28),
        image: const DecorationImage(
          image: AssetImage('assets/images/banner_bg.jpeg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Color(0xB8064E3B), BlendMode.srcOver),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330F7A4D),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TUMBUH SEHAT, PANEN HEBAT',
            style: TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Kenali gejalanya.\nJaga panennya.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Foto daun jagung, dapatkan hasil dan cara penanganannya dalam hitungan detik.',
            style: TextStyle(
              color: Color(0xE6FFFFFF),
              fontSize: 16,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _openCamera,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.greenDark,
              minimumSize: const Size.fromHeight(62),
              textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            icon: const Icon(Icons.photo_camera_rounded, size: 28),
            label: const Text('Mulai Diagnosis'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openReferences,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0x99FFFFFF)),
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Jelajahi Referensi'),
          ),
          const SizedBox(height: 10),
          const Text(
            'Bisa dari kamera atau galeri',
            style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoTips({required bool compact}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF9C3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lightbulb_outline, color: Color(0xFF854D0E), size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Foto tepat, hasil lebih akurat',
                  style: TextStyle(
                    fontSize: compact ? 15 : 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF854D0E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _TipItem(
                        icon: Icons.center_focus_strong,
                        label: 'Jarak dekat',
                        compact: compact,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TipItem(
                        icon: Icons.wb_sunny_outlined,
                        label: 'Cahaya cukup',
                        compact: compact,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TipItem(
                        icon: Icons.crop_free,
                        label: 'Fokus gejala',
                        compact: compact,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDiseaseClasses({required bool compact}) {
    final classes = DiseaseInfo.all
        .where((d) => d.label != DiseaseInfo.anomali.label)
        .toList();

    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Penyakit yang dikenali',
                  style: TextStyle(
                    fontSize: compact ? 16 : 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '5 kelas AI',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Nama kelas AI beserta artinya dalam bahasa Indonesia.',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: compact ? 12 : 13,
              height: 1.4,
            ),
          ),
          SizedBox(height: compact ? 10 : 14),
          for (var i = 0; i < classes.length; i++) ...[
            _diseaseClassTile(classes[i], compact: compact),
            if (i < classes.length - 1) SizedBox(height: compact ? 6 : 8),
          ],
        ],
      ),
    );
  }

  Widget _diseaseClassTile(DiseaseInfo disease, {required bool compact}) {
    final names = disease.name.split(' / ');
    final englishName = names.first;
    final indonesianName = names.length > 1 ? names.last : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 36 : 40,
            height: compact ? 36 : 40,
            decoration: BoxDecoration(
              color: disease.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(disease.icon, color: disease.color, size: 22),
          ),
          SizedBox(width: compact ? 10 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  englishName,
                  style: TextStyle(
                    color: disease.color,
                    fontSize: compact ? 13 : 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (indonesianName != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    indonesianName,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: compact ? 12 : 13,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: AppColors.line),
    boxShadow: const [
      BoxShadow(color: Color(0x0A14201A), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  Widget _buildLatestDiagnosisCard() {
    if (_loadingDiagnosis) {
      return Container(
        height: 100,
        decoration: _cardDecoration,
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.green),
        ),
      );
    }

    if (_latestDiagnosis == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration,
        child: const Row(
          children: [
            Icon(Icons.eco_outlined, size: 36, color: AppColors.green),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Belum ada riwayat diagnosis.\nMulai dengan memotret daun jagung.',
                style: TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: AppColors.inkSoft,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final entry = HistoryEntry.fromHistory(_latestDiagnosis!);
    final info = DiseaseInfo.of(entry.disease);
    final double confidence = entry.confidence * 100;
    final String dateStr = formatTanggalJam(entry.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _openHistory,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration,
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: info.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(info.icon, color: info.color, size: 27),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateStr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      info.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: info.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Keyakinan ${confidence.toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: info.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: AppColors.inkSoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String caption;
  final bool compact;
  const _StepCard({
    required this.icon,
    required this.title,
    required this.caption,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 4 : 8,
        vertical: compact ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Container(
            width: compact ? 44 : 52,
            height: compact ? 44 : 52,
            decoration: const BoxDecoration(
              color: AppColors.greenSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.green, size: compact ? 24 : 28),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: compact ? 12 : 14,
              color: AppColors.inkSoft,
              height: compact ? 1.25 : 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _TipItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool compact;
  const _TipItem({
    required this.icon,
    required this.label,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 6, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFF854D0E), size: compact ? 28 : 30),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11 : 13,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF854D0E),
            ),
          ),
        ],
      ),
    );
  }
}
