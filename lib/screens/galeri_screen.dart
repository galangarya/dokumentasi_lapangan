import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

enum UrutanFoto { terbaru, terlama, judulAZ, judulZA }

class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _idTerpilih = {};
  final TextEditingController _pencarianController = TextEditingController();
  String _kataKunci = '';
  UrutanFoto _urutan = UrutanFoto.terbaru;
  bool get _modeSeleksi => _idTerpilih.isNotEmpty;
  @override
  void dispose() {
    _pencarianController.dispose();
    super.dispose();
  }

  List<FotoDokumentasi> _filterDanUrutkan(List<FotoDokumentasi> sumber) {
    final salinan = sumber.where((foto) {
      if (_kataKunci.isEmpty) return true;
      return foto.judul.toLowerCase().contains(_kataKunci.toLowerCase());
    }).toList();
    salinan.sort((a, b) {
      switch (_urutan) {
        case UrutanFoto.terbaru:
          return b.waktuAmbil.compareTo(a.waktuAmbil);
        case UrutanFoto.terlama:
          return a.waktuAmbil.compareTo(b.waktuAmbil);
        case UrutanFoto.judulAZ:
          return a.judul.toLowerCase().compareTo(b.judul.toLowerCase());
        case UrutanFoto.judulZA:
          return b.judul.toLowerCase().compareTo(a.judul.toLowerCase());
      }
    });
    return salinan;
  }

  void _alihSeleksi(String id) {
    setState(() {
      if (_idTerpilih.contains(id)) {
        _idTerpilih.remove(id);
      } else {
        _idTerpilih.add(id);
      }
    });
  }

  void _batalSeleksi() {
    setState(() => _idTerpilih.clear());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DokumentasiProvider>();
    final sedangMemuat = provider.sedangMemuat;
    final hasilFoto = _filterDanUrutkan(provider.daftarFoto);

    return Scaffold(
      appBar: _modeSeleksi
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _batalSeleksi,
              ),
              title: Text('${_idTerpilih.length} terpilih'),
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              actions: [
                if (_idTerpilih.length == 1)
                  IconButton(
                    tooltip: 'Ubah Judul',
                    icon: const Icon(Icons.edit),
                    onPressed: () {
                      final foto = provider.daftarFoto.firstWhere(
                        (item) => item.id == _idTerpilih.first,
                      );
                      _tampilkanDialogUbahJudul(context, foto);
                    },
                  ),
                IconButton(
                  tooltip: 'Hapus terpilih',
                  icon: const Icon(Icons.delete),
                  onPressed: () async {
                    final jumlah = _idTerpilih.length;
                    final yakin = await _konfirmasiHapusBanyak(context, jumlah);
                    if (!yakin) return;
                    provider.hapusBanyak(Set<String>.from(_idTerpilih));
                    _batalSeleksi();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('$jumlah foto dihapus')),
                    );
                  },
                ),
              ],
            )
          : AppBar(
              title: const Text('Dokumentasi Lapangan'),
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              actions: [
                PopupMenuButton<UrutanFoto>(
                  tooltip: 'Urutkan foto',
                  icon: const Icon(Icons.sort),
                  initialValue: _urutan,
                  onSelected: (nilai) => setState(() => _urutan = nilai),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: UrutanFoto.terbaru,
                      child: Text('Terbaru'),
                    ),
                    PopupMenuItem(
                      value: UrutanFoto.terlama,
                      child: Text('Terlama'),
                    ),
                    PopupMenuItem(
                      value: UrutanFoto.judulAZ,
                      child: Text('Judul A–Z'),
                    ),
                    PopupMenuItem(
                      value: UrutanFoto.judulZA,
                      child: Text('Judul Z–A'),
                    ),
                  ],
                ),
              ],
            ),
      body: Column(
        children: [
          if (!provider.kosong)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _pencarianController,
                decoration: InputDecoration(
                  hintText: 'Cari judul foto...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _kataKunci.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _pencarianController.clear();
                            setState(() => _kataKunci = '');
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (nilai) {
                  setState(() => _kataKunci = nilai.trim());
                },
              ),
            ),
          Expanded(
            child: provider.kosong
                ? const EmptyState()
                : hasilFoto.isEmpty
                    ? const Center(
                        child: Text(
                          'Tidak ada foto yang cocok dengan pencarian.',
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.85,
                        ),
                        itemCount: hasilFoto.length,
                        itemBuilder: (context, indeks) {
                          final foto = hasilFoto[indeks];
                          return _itemGaleri(context, provider, foto);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: _modeSeleksi
          ? null
          : FloatingActionButton(
              onPressed: sedangMemuat
                  ? null
                  : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  Widget _itemGaleri(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    final terpilih = _idTerpilih.contains(foto.id);
    return Dismissible(
      key: ValueKey(foto.id),
      direction:
          _modeSeleksi ? DismissDirection.none : DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _konfirmasiHapus(context, foto),
      onDismissed: (_) {
        provider.hapusFoto(foto.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Foto "${foto.judul}" dihapus')),
        );
      },
      child: FotoCard(
        foto: foto,
        modeSeleksi: _modeSeleksi,
        terpilih: terpilih,
        onTap: () {
          if (_modeSeleksi) {
            _alihSeleksi(foto.id);
          } else {
            _bukaDetail(context, foto);
          }
        },
        onLongPress: () => _alihSeleksi(foto.id),
      ),
    );
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathFoto),
      ),
    );
  }

  Future<void> _tampilkanDialogUbahJudul(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final controller = TextEditingController(text: foto.judul);
    String? pesanError;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Ubah Judul Foto'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Judul baru',
              errorText: pesanError,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                final judulBaru = controller.text.trim();
                if (judulBaru.isEmpty) {
                  setStateDialog(() => pesanError = 'Judul tidak boleh kosong');
                  return;
                }
                context
                    .read<DokumentasiProvider>()
                    .ubahJudul(foto.id, judulBaru);
                Navigator.of(dialogContext).pop();
                _batalSeleksi();
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  Future<bool> _konfirmasiHapusBanyak(
    BuildContext context,
    int jumlah,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam),
              title: const Text('Kamera Langsung (Live Preview)'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const KameraPreviewScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    final status =
        dariKamera ? await mintaIzinKamera() : await mintaIzinGaleri();
    if (!context.mounted) return;
    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin ditolak. Aktifkan izin untuk melanjutkan.'),
        ),
      );
      return;
    }
    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }
    final provider = context.read<DokumentasiProvider>();
    if (dariKamera) {
      await provider.tambahDariKamera();
    } else {
      await provider.tambahDariGaleri();
    }
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}