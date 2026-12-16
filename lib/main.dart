import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';

void main() => runApp(const MazayaApp());

// ================= MODEL - OPSI A =================
// qty ada di dalam Produk, jadi e.p.qty valid
class Produk {
  final String id;
  final String nama;
  final int harga;
  int qty; // qty keranjang, default 0
  int stok;
  bool unlimited;

  Produk({
    required this.id,
    required this.nama,
    required this.harga,
    this.qty = 0,
    this.stok = 100,
    this.unlimited = true,
  });

  String get inisial {
    final parts = nama.trim().split(' ');
    if (parts.length == 1) return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}

class CartItem {
  final Produk p;
  CartItem(this.p);
}

class Transaksi {
  final String id;
  final DateTime waktu;
  final List<Produk> items;
  final int total;
  final String metode; // Cash / QRIS
  final String kasir;
  Transaksi({required this.id, required this.waktu, required this.items, required this.total, required this.metode, required this.kasir});
}

// ================= APP =================
class MazayaApp extends StatelessWidget {
  const MazayaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mazaya Kitchen POS',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF8B1E2D)),
      home: const PilihPeranPage(),
    );
  }
}

// ================= 1. PILIH PERAN =================
class PilihPeranPage extends StatelessWidget {
  const PilihPeranPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.restaurant, size: 72, color: Color(0xFF8B1E2D)),
            const SizedBox(height: 8),
            const Text('MAZAYA KITCHEN', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            const Text('Pilih peran kamu', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 28),
            for (final r in ['Owner', 'Manager', 'Kasir'])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SizedBox(
                  width: 280,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PosPage(peran: r))),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B1E2D), foregroundColor: Colors.white),
                    child: Text(r, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ================= 2. POS UTAMA =================
class PosPage extends StatefulWidget {
  final String peran;
  const PosPage({super.key, required this.peran});
  @override
  State<PosPage> createState() => _PosPageState();
}

class _PosPageState extends State<PosPage> {
  String menuAktif = 'Kasir'; // Kasir | Dashboard | Laporan | Pengaturan
  String kategoriAktif = 'Semua';
  String search = '';
  String metode = 'Cash';
  Uint8List? logoBytes;
  final picker = ImagePicker();
  final printer = BlueThermalPrinter.instance;

  List<Produk> produk = [
    Produk(id: '1', nama: 'Cireng Rujak', harga: 5000),
    Produk(id: '2', nama: 'Cireng Original', harga: 5000),
    Produk(id: '3', nama: 'Seblak', harga: 12000),
    Produk(id: '4', nama: 'Dimsum', harga: 15000),
    Produk(id: '5', nama: 'Es Teh', harga: 5000),
    Produk(id: '6', nama: 'Kopi Susu', harga: 12000),
  ];

  List<Transaksi> riwayat = [];
  List<Map<String, dynamic>> expenses = [];
  final expenseCtrl = TextEditingController();
  final expenseNominalCtrl = TextEditingController();

  // Keranjang: list CartItem, tiap item bungkus Produk (p)
  List<CartItem> cart = [];

  // FIX OPSI A: p.qty sudah ada, hasil fold int
  int get cartTotal => cart.fold<int>(0, (s, e) => s + e.p.qty * e.p.harga);
  int get cartCount => cart.fold<int>(0, (s, e) => s + e.p.qty);

  List<Produk> get filtered {
    return produk.where((p) {
      final okKategori = kategoriAktif == 'Semua' || p.nama.toLowerCase().contains(kategoriAktif.toLowerCase());
      final okSearch = search.isEmpty || p.nama.toLowerCase().contains(search.toLowerCase());
      return okKategori && okSearch;
    }).toList();
  }

  void tambahKeCart(Produk p) {
    setState(() {
      final idx = cart.indexWhere((e) => e.p.id == p.id);
      if (idx == -1) {
        // copy agar qty keranjang tidak campur dengan stok master
        final copy = Produk(id: p.id, nama: p.nama, harga: p.harga, qty: 1, stok: p.stok, unlimited: p.unlimited);
        cart.add(CartItem(copy));
      } else {
        cart[idx].p.qty++;
      }
    });
  }

  void ubahQty(CartItem item, int delta) {
    setState(() {
      item.p.qty += delta;
      if (item.p.qty <= 0) cart.remove(item);
    });
  }

  Future<void> pickLogo() async {
    final x = await picker.pickImage(source: ImageSource.gallery);
    if (x != null) {
      final b = await x.readAsBytes();
      setState(() => logoBytes = b);
    }
  }

  Future<void> checkout() async {
    if (cart.isEmpty) return;
    final items = cart.map((e) => Produk(id: e.p.id, nama: e.p.nama, harga: e.p.harga, qty: e.p.qty)).toList();
    setState(() {
      riwayat.add(Transaksi(
        id: 'TRX${DateTime.now().millisecondsSinceEpoch}',
        waktu: DateTime.now(),
        items: items,
        total: cartTotal,
        metode: metode,
        kasir: widget.peran,
      ));
      cart.clear();
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transaksi tersimpan')));
  }

  Future<void> cetakStruk() async {
    // Format struk: Cireng rujak 2x5000 Rp10.000
    final buffer = StringBuffer();
    buffer.writeln('MAZAYA KITCHEN');
    buffer.writeln('----------------');
    for (final e in cart) {
      buffer.writeln('${e.p.nama} ${e.p.qty}x${e.p.harga} Rp${e.p.qty * e.p.harga}');
    }
    buffer.writeln('----------------');
    buffer.writeln('TOTAL Rp$cartTotal');
    try {
      final devices = await printer.getBondedDevices();
      if (devices.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada printer Bluetooth terpair. Pair dulu di setting HP.')));
        return;
      }
      // Ambil printer pertama yang terpair
      final d = devices.first;
      await printer.connect(d);
      // Logo dicetak hitam-putih: kirim sebagai teks header dulu, gambar opsional
      printer.printNewLine();
      printer.printCustom('MAZAYA KITCHEN', 2, 1);
      for (final e in cart) {
        printer.printCustom('${e.p.nama} ${e.p.qty}x${e.p.harga} Rp${e.p.qty * e.p.harga}', 0, 0);
      }
      printer.printCustom('TOTAL Rp$cartTotal', 1, 0);
      printer.printNewLine();
      printer.paperCut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal print: $e')));
    }
  }

  String rp(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final pos = s.length - i;
      buf.write(s[i]);
      if (pos > 1 && pos % 3 == 1) buf.write('.');
    }
    return 'Rp${buf.toString()}';
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    return Scaffold(
      body: Row(
        children: [
          // ===== TOMBOL KIRI =====
          Container(
            width: 96,
            color: const Color(0xFF8B1E2D),
            child: Column(
              children: [
                const SizedBox(height: 16),
                if (logoBytes != null)
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(logoBytes!, width: 64, height: 64, fit: BoxFit.cover))
                else
                  const CircleAvatar(radius: 32, backgroundColor: Colors.white, child: Text('MK', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF8B1E2D)))),
                const SizedBox(height: 6),
                Text(widget.peran, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                for (final m in ['Kasir', 'Dashboard', 'Laporan', 'Pengaturan'])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => setState(() => menuAktif = m),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: menuAktif == m ? Colors.white : Colors.white24,
                          foregroundColor: menuAktif == m ? const Color(0xFF8B1E2D) : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(m, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // ===== KONTEN TENGAH + KANAN =====
          Expanded(
            child: menuAktif == 'Kasir' ? _buildKasir(isLandscape) : menuAktif == 'Pengaturan' ? _buildPengaturan() : menuAktif == 'Laporan' ? _buildLaporan() : _buildDashboard(),
          ),
        ],
      ),
    );
  }

  Widget _buildKasir(bool isLandscape) {
    return Row(
      children: [
        // MENU - scroll sendiri
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari menu...', border: OutlineInputBorder()),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: ['Semua', 'Cireng', 'Seblak', 'Dimsum', 'Minuman'].map((k) {
                    final aktif = kategoriAktif == k;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: Text(k), selected: aktif, onSelected: (_) => setState(() => kategoriAktif = k)),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: isLandscape ? 4 : 2, childAspectRatio: 0.95, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final p = filtered[i];
                    final inCart = cart.where((e) => e.p.id == p.id).fold<int>(0, (s, e) => s + e.p.qty);
                    return InkWell(
                      onTap: () => tambahKeCart(p),
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(radius: 26, backgroundColor: const Color(0xFFFFE8CC), child: Text(p.inisial, style: const TextStyle(fontWeight: FontWeight.w900))),
                                const Spacer(),
                                Text(p.nama, style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                                Text(rp(p.harga), style: const TextStyle(color: Color(0xFF8B1E2D), fontWeight: FontWeight.bold)),
                                Text(p.unlimited ? 'Stok: Unlimited' : 'Stok: ${p.stok}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                          if (inCart > 0)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: CircleAvatar(radius: 14, backgroundColor: const Color(0xFF8B1E2D), child: Text('$inCart', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        // CART - scroll sendiri
        Container(
          width: isLandscape ? 340 : 260,
          color: Colors.white,
          child: Column(
            children: [
              const Padding(padding: EdgeInsets.all(12), child: Text('Keranjang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
              Expanded(
                child: cart.isEmpty
                    ? const Center(child: Text('Keranjang kosong'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: cart.length,
                        itemBuilder: (_, i) {
                          final e = cart[i];
                          return Card(
                            child: ListTile(
                              title: Text(e.p.nama, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${e.p.qty}x${e.p.harga} = ${rp(e.p.qty * e.p.harga)}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(icon: const Icon(Icons.remove), onPressed: () => ubahQty(e, -1)),
                                  Text('${e.p.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  IconButton(icon: const Icon(Icons.add), onPressed: () => ubahQty(e, 1)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total'), Text(rp(cartTotal), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: ChoiceChip(label: const Text('Cash'), selected: metode == 'Cash', onSelected: (_) => setState(() => metode = 'Cash'))),
                      const SizedBox(width: 8),
                      Expanded(child: ChoiceChip(label: const Text('QRIS'), selected: metode == 'QRIS', onSelected: (_) => setState(() => metode = 'QRIS'))),
                    ]),
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, child: ElevatedButton(onPressed: checkout, child: const Text('BAYAR'))),
                    const SizedBox(height: 6),
                    SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: cetakStruk, icon: const Icon(Icons.print), label: const Text('Print Struk'))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final totalCash = riwayat.where((t) => t.metode == 'Cash').fold<int>(0, (s, t) => s + t.total);
    final totalQris = riwayat.where((t) => t.metode == 'QRIS').fold<int>(0, (s, t) => s + t.total);
    final totalExp = expenses.fold<int>(0, (s, e) => s + (e['nominal'] as int));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Dashboard', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Row(children: [
          _stat('Omzet', rp(totalCash + totalQris)),
          _stat('Cash', rp(totalCash)),
          _stat('QRIS', rp(totalQris)),
          _stat('Pengeluaran', rp(totalExp)),
        ]),
        const SizedBox(height: 12),
        Text('Transaksi: ${riwayat.length}  |  Item terjual: ${cartCount + riwayat.fold<int>(0, (s, t) => s + t.items.fold<int>(0, (a, p) => a + p.qty))}'),
      ],
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: Colors.grey)), Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))]))));
  }

  Widget _buildLaporan() {
    final totalCash = riwayat.where((t) => t.metode == 'Cash').fold<int>(0, (s, t) => s + t.total);
    final totalQris = riwayat.where((t) => t.metode == 'QRIS').fold<int>(0, (s, t) => s + t.total);
    final totalExp = expenses.fold<int>(0, (s, e) => s + (e['nominal'] as int));
    final setoran = totalCash - totalExp;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Laporan / Settle & Setoran', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Cash Masuk: ${rp(totalCash)}'),
          Text('QRIS Masuk: ${rp(totalQris)}'),
          Text('Pengeluaran: ${rp(totalExp)}'),
          const Divider(),
          Text('SETORAN (Cash - Pengeluaran): ${rp(setoran)}', style: const TextStyle(fontWeight: FontWeight.w900)),
        ]))),
        const SizedBox(height: 12),
        const Text('Input Pengeluaran (Kasir)', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: expenseCtrl, decoration: const InputDecoration(labelText: 'Keterangan, cth: Beli gas', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: expenseNominalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: () {
            final nom = int.tryParse(expenseNominalCtrl.text) ?? 0;
            if (expenseCtrl.text.isEmpty || nom <= 0) return;
            setState(() {
              expenses.add({'ket': expenseCtrl.text, 'nominal': nom});
              expenseCtrl.clear();
              expenseNominalCtrl.clear();
            });
          },
          child: const Text('Tambah Pengeluaran'),
        ),
        const SizedBox(height: 12),
        const Text('Riwayat Pengeluaran', style: TextStyle(fontWeight: FontWeight.bold)),
        ...expenses.map((e) => ListTile(title: Text(e['ket']), trailing: Text(rp(e['nominal'])))),
        const SizedBox(height: 12),
        const Text('Riwayat Transaksi', style: TextStyle(fontWeight: FontWeight.bold)),
        ...riwayat.map((t) => Card(child: ListTile(title: Text('${t.id} - ${t.metode}'), subtitle: Text(t.items.map((p) => '${p.nama} ${p.qty}x${p.harga} Rp${p.qty * p.harga}').join(' | ')), trailing: Text(rp(t.total), style: const TextStyle(fontWeight: FontWeight.bold))))),
      ],
    );
  }

  Widget _buildPengaturan() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Pengaturan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        ListTile(
          title: const Text('Logo Struk (PNG, dicetak hitam-putih)'),
          subtitle: const Text('Upload logo untuk tampil di struk & halaman utama'),
          trailing: ElevatedButton(onPressed: pickLogo, child: const Text('Pilih File')),
        ),
        if (logoBytes != null) Padding(padding: const EdgeInsets.all(8), child: Image.memory(logoBytes!, height: 100)),
        const Divider(),
        const Text('Stok Produk (toggle Stocked / Unlimited)', style: TextStyle(fontWeight: FontWeight.bold)),
        ...produk.map((p) => SwitchListTile(
              title: Text(p.nama),
              subtitle: Text(p.unlimited ? 'Unlimited' : 'Stocked - Stok: ${p.stok}'),
              value: p.unlimited,
              onChanged: (v) => setState(() => p.unlimited = v),
            )),
      ],
    );
  }
}
