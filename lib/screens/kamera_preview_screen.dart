import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';  
import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen> {
  CameraController? _controller;
  bool _sedangMemuat = true;
  bool _sedangMengambil = false;
  String? _pesanError;
  bool _ditolakPermanen = false;

  @override
  void initState() {
    super.initState();
    _inisialisasiKamera();
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
      _ditolakPermanen = false;
    });

    final statusIzin = await mintaIzinKamera();
    if (!mounted) return;

    if (statusIzin != StatusIzin.diizinkan) {
      setState(() {
        _sedangMemuat = false;
        _ditolakPermanen = statusIzin == StatusIzin.ditolakPermanen;
        _pesanError = _ditolakPermanen
            ? 'Izin kamera ditolak permanen. Aktifkan melalui Pengaturan.'
            : 'Izin kamera ditolak. Berikan izin untuk menggunakan live preview.';
      });
      return;
    }

    try {
      final daftarKamera = await availableCameras();
      if (daftarKamera.isEmpty) {
        if (!mounted) return;
        setState(() {
          _sedangMemuat = false;
          _pesanError = 'Tidak ada kamera yang tersedia pada perangkat ini.';
        });
        return;
      }

      final kameraBelakang = daftarKamera.firstWhere(
        (kamera) => kamera.lensDirection == CameraLensDirection.back,
        orElse: () => daftarKamera.first,
      );

      final controller = CameraController(
        kameraBelakang,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _sedangMemuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sedangMemuat = false;
        _pesanError = 'Gagal menginisialisasi kamera: $e';
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMengambil) {
      return;
    }

    setState(() => _sedangMengambil = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;
      context
          .read<DokumentasiProvider>()
          .tambahFoto(FotoDokumentasi.dariPath(hasil.path));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _sedangMengambil = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kamera Langsung'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _buildIsi(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: (_controller != null &&
              _controller!.value.isInitialized)
          ? FloatingActionButton(
              onPressed: _sedangMengambil ? null : _ambilFoto,
              child: _sedangMengambil
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt),
            )
          : null,
    );
  }

  Widget _buildIsi() {
    if (_sedangMemuat) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pesanError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.videocam_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(_pesanError!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (_ditolakPermanen)
                ElevatedButton(
                  onPressed: bukaPengaturanAplikasi,
                  child: const Text('Buka Pengaturan'),
                )
              else
                ElevatedButton(
                  onPressed: _inisialisasiKamera,
                  child: const Text('Coba Lagi'),
                ),
            ],
          ),
        ),
      );
    }
    return Center(child: CameraPreview(_controller!));
  }
}