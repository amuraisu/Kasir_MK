
// Mazaya Kitchen POS v8.9 - Layout Portrait + Sidebar Lipat
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase gagal: $e');
  }
  runApp(const MazayaApp());
}

String rp(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-Rp' : 'Rp');
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}
String dkey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
String jam(DateTime d) => '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';

class Product {
  String id, nama, kategori, satuan, kode;
  int harga, stok;
  bool unlimited;
  Product({required this.id, required this.nama, this.kategori='Makanan', this.satuan='pcs', this.kode='', required this.harga, this.stok=0, this.unlimited=false});
  String get inisial {
    final w = nama.trim().split(RegExp(r'\s+'));
    if (w.length >= 2) return (w[0][0] + w[1][0]).toUpperCase();
    return nama.substring(0, nama.length >= 2 ? 2 : 1).toUpperCase();
  }
  Map<String,dynamic> toJson() => {'id':id,'nama':nama,'kategori':kategori,'satuan':satuan,'kode':kode,'harga':harga,'stok':stok,'unlimited':unlimited};
  factory Product.fromJson(Map<String,dynamic> j) => Product(id:j['id']??'', nama:j['nama']??'', kategori:j['kategori']??'Makanan', satuan:j['satuan']??'pcs', kode:j['kode']??'', harga:(j['harga']??0).toInt(), stok:(j['stok']??0).toInt(), unlimited:j['unlimited']??false);
}
class CartItem { Product p; int qty; CartItem(this.p, this.qty); }
class Tx {
  String id, kasir, metode; DateTime waktu; int total, diskon, bayar;
  List<Map<String,dynamic>> items;
  Tx({required this.id, required this.kasir, required this.metode, required this.waktu, required this.total, this.diskon=0, this.bayar=0, required this.items});
  Map<String,dynamic> toJson() => {'id':id,'kasir':kasir,'metode':metode,'waktu':waktu.toIso8601String(),'total':total,'diskon':diskon,'bayar':bayar,'items':items};
  factory Tx.fromJson(Map<String,dynamic> j) => Tx(id:j['id']??'', kasir:j['kasir']??'', metode:j['metode']??'Tunai', waktu:DateTime.tryParse(j['waktu']??'')??DateTime.now(), total:(j['total']??0).toInt(), diskon:(j['diskon']??0).toInt(), bayar:(j['bayar']??j['total']??0).toInt(), items:List<Map<String,dynamic>>.from((j['items']??[]).map((e)=>Map<String,dynamic>.from(e))));
}
class Expense {
  String id, ket; int jumlah; DateTime waktu;
  Expense({required this.id, required this.ket, required this.jumlah, required this.waktu});
  Map<String,dynamic> toJson() => {'id':id,'ket':ket,'jumlah':jumlah,'waktu':waktu.toIso8601String()};
  factory Expense.fromJson(Map<String,dynamic> j) => Expense(id:j['id']??'', ket:j['ket']??'', jumlah:(j['jumlah']??0).toInt(), waktu:DateTime.tryParse(j['waktu']??'')??DateTime.now());
}
class ShiftRec {
  String id; DateTime waktu; DateTime? mulai;
  List<String> personil;
  int modal, omset, nonTunai, pengeluaran, gajiPer, bonusPer, settle, txCount;
  Map<String,int> perPersonil;
  Map<String,List<int>> perItem, perKategori;
  ShiftRec({required this.id, required this.waktu, this.mulai, required this.personil, required this.modal, required this.omset, required this.nonTunai, required this.pengeluaran, required this.gajiPer, required this.bonusPer, required this.settle, this.txCount=0, this.perPersonil=const{}, this.perItem=const{}, this.perKategori=const{}});
  Map<String,dynamic> toJson() => {'id':id,'waktu':waktu.toIso8601String(),'mulai':mulai?.toIso8601String(),'personil':personil,'modal':modal,'omset':omset,'nonTunai':nonTunai,'pengeluaran':pengeluaran,'gajiPer':gajiPer,'bonusPer':bonusPer,'settle':settle,'txCount':txCount,'perPersonil':perPersonil,'perItem':perItem,'perKategori':perKategori};
  factory ShiftRec.fromJson(Map<String,dynamic> j) => ShiftRec(
    id:j['id']??'', waktu:DateTime.tryParse(j['waktu']??'')??DateTime.now(),
    mulai: j['mulai']==null?null:DateTime.tryParse(j['mulai']),
    personil:List<String>.from(j['personil']??[]),
    modal:(j['modal']??0).toInt(), omset:(j['omset']??0).toInt(), nonTunai:(j['nonTunai']??0).toInt(),
    pengeluaran:(j['pengeluaran']??0).toInt(), gajiPer:(j['gajiPer']??0).toInt(), bonusPer:(j['bonusPer']??0).toInt(),
    settle:(j['settle']??0).toInt(), txCount:(j['txCount']??0).toInt(),
    perPersonil: Map<String,int>.from((j['perPersonil']??{}).map((k,v)=>MapEntry(k.toString(),(v as num).toInt()))),
    perItem: Map<String,List<int>>.from((j['perItem']??{}).map((k,v)=>MapEntry(k.toString(), List<int>.from((v as List).map((e)=>(e as num).toInt()))))),
    perKategori: Map<String,List<int>>.from((j['perKategori']??{}).map((k,v)=>MapEntry(k.toString(), List<int>.from((v as List).map((e)=>(e as num).toInt()))))),
  );
}

class MazayaApp extends StatelessWidget {
  const MazayaApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'Mazaya Kitchen POS', debugShowCheckedModeBanner: false,
    theme: ThemeData(primarySwatch: Colors.red, scaffoldBackgroundColor: const Color(0xFFF6F6F6), useMaterial3: false),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _HomeState(); }

class _HomeState extends State<HomePage> {
  List<Product> products = [];
  List<Tx> txs = [];
  List<Expense> expenses = [];
  List<ShiftRec> shifts = [];
  List<CartItem> cart = [];
  List<String> personil = ['Owner'];
  Map<String,String> jabatan = {'Owner':'Owner'};
  String kasir = '';
  int page = 1;
  bool sidebarOpen = true;
  bool? _lastPortrait;
  String kategori = 'Semua';
  String metode = 'Tunai';
  final bayarC = TextEditingController();
  final diskonC = TextEditingController(text: '0');
  int modalAwal = 0, gajiPer = 0, bonusHarian = 0, targetHarian = 0;
  List<String> shiftPersonil = [];
  DateTime shiftMulai = DateTime.now();
  String templateStruk = 'Klasik';
  int lebarStruk = 58;
  String? logoB64;
  String cloudStatus = 'Cloud: belum tersinkron';
  Timer? _pushTimer;
  StreamSubscription? _sub;
  bool _applyingRemote = false;
  DateTime lapDari = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime lapSampai = DateTime.now();
  String lapMode = 'MTD';
  Map<int,int> pecahanQty = {};
  String ownerPin = '1234';
  String recoveryCode = '';
  String resetReqId = '', resetReqStatus = '';
  String? _seenResetReq;
  String waOwner = '';
  bool shiftAktif = false;
  String notifId = '', notifText = '';
  String? _seenNotifId;
  bool get isOwner => (jabatan[kasir] ?? '') == 'Owner';
  String lapGroup = 'Per Item';

  int get cartTotal => cart.fold<int>(0,(s,e)=>s+e.qty*e.p.harga);
  int get diskonRp => (cartTotal * (int.tryParse(diskonC.text) ?? 0) / 100).round();
  int get grandTotal => cartTotal - diskonRp;
  List<Tx> get txShift => txs.where((t)=>!t.waktu.isBefore(shiftMulai)).toList();
  int get omsetShift => txShift.fold<int>(0,(s,t)=>s+t.total);
  int get nonTunaiShift => txShift.where((t)=>t.metode!='Tunai').fold<int>(0,(s,t)=>s+t.total);
  int get pengeluaranShift => expenses.where((e)=>!e.waktu.isBefore(shiftMulai)).fold<int>(0,(s,e)=>s+e.jumlah);
  bool get targetHit => targetHarian > 0 && omsetShift >= targetHarian;
  int get insentifTotal => targetHit ? bonusHarian * shiftPersonil.length : 0;
  int get settleNow => modalAwal + omsetShift - nonTunaiShift - pengeluaranShift - gajiPer * shiftPersonil.length - insentifTotal;

  @override void initState() { super.initState(); _load(); _listenCloud(); }
  @override void dispose() { _sub?.cancel(); _pushTimer?.cancel(); super.dispose(); }

  Map<String,dynamic> dbJson() => {
    'products': products.map((e)=>e.toJson()).toList(),
    'txs': txs.map((e)=>e.toJson()).toList(),
    'expenses': expenses.map((e)=>e.toJson()).toList(),
    'shifts': shifts.map((e)=>e.toJson()).toList(),
    'personil': personil, 'jabatan': jabatan,
    'modalAwal': modalAwal, 'gajiPer': gajiPer, 'bonusHarian': bonusHarian, 'targetHarian': targetHarian,
    'shiftPersonil': shiftPersonil, 'shiftMulai': shiftMulai.toIso8601String(),
    'templateStruk': templateStruk, 'lebarStruk': lebarStruk, 'logoB64': logoB64,
    'ownerPin': ownerPin, 'recoveryCode': recoveryCode, 'resetReqId': resetReqId, 'resetReqStatus': resetReqStatus, 'waOwner': waOwner, 'shiftAktif': shiftAktif, 'notifId': notifId, 'notifText': notifText,
    'updatedAt': DateTime.now().toIso8601String(),
  };
  void applyDb(Map<String,dynamic> j) {
    products = List<Map<String,dynamic>>.from((j['products']??[]).map((e)=>Map<String,dynamic>.from(e))).map(Product.fromJson).toList();
    txs = List<Map<String,dynamic>>.from((j['txs']??[]).map((e)=>Map<String,dynamic>.from(e))).map(Tx.fromJson).toList();
    expenses = List<Map<String,dynamic>>.from((j['expenses']??[]).map((e)=>Map<String,dynamic>.from(e))).map(Expense.fromJson).toList();
    shifts = List<Map<String,dynamic>>.from((j['shifts']??[]).map((e)=>Map<String,dynamic>.from(e))).map(ShiftRec.fromJson).toList();
    personil = List<String>.from(j['personil'] ?? ['Owner']);
    jabatan = Map<String,String>.from(j['jabatan'] ?? {});
    modalAwal = (j['modalAwal']??0).toInt(); gajiPer = (j['gajiPer']??0).toInt();
    bonusHarian = (j['bonusHarian']??0).toInt(); targetHarian = (j['targetHarian']??0).toInt();
    shiftPersonil = List<String>.from(j['shiftPersonil'] ?? []);
    shiftMulai = DateTime.tryParse(j['shiftMulai']??'') ?? DateTime.now();
    templateStruk = j['templateStruk'] ?? 'Klasik'; lebarStruk = (j['lebarStruk']??58).toInt();
    logoB64 = j['logoB64'];
    ownerPin = j['ownerPin'] ?? '1234'; recoveryCode = j['recoveryCode'] ?? '';
    resetReqId = j['resetReqId'] ?? ''; resetReqStatus = j['resetReqStatus'] ?? '';
    if (resetReqStatus=='menunggu' && resetReqId.isNotEmpty && _seenResetReq != resetReqId && isOwner) {
      _seenResetReq = resetReqId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('Permintaan Reset PIN'),
          content: Text('Ada permintaan reset PIN Owner. Kode permintaan: $resetReqId\n\nSetujui hanya jika ini benar Anda.'),
          actions: [
            TextButton(onPressed: () async { resetReqStatus='ditolak'; await save(); await pushCloud(); if (mounted) Navigator.pop(context); }, child: const Text('Tolak')),
            ElevatedButton(onPressed: () async { resetReqStatus='disetujui'; await save(); await pushCloud(); if (mounted) Navigator.pop(context); toast('Reset PIN disetujui'); }, child: const Text('Setujui')),
          ]));
      });
    } waOwner = j['waOwner'] ?? '';
    shiftAktif = j['shiftAktif'] ?? false;
    final newNotif = j['notifId'] ?? '';
    if (newNotif.isNotEmpty && _seenNotifId != null && newNotif != _seenNotifId && isOwner) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('Notifikasi Tutup Shift'),
          content: Text(j['notifText'] ?? ''),
          actions: [ElevatedButton(onPressed: ()=>Navigator.pop(context), child: const Text('OK'))]));
      });
    }
    _seenNotifId = newNotif;
    notifId = newNotif; notifText = j['notifText'] ?? '';
    if (products.isEmpty) _seed();
  }
  void _seed() {
    products = [
      Product(id:'1', nama:'Cireng Rujak', harga:5000, stok:50),
      Product(id:'2', nama:'Seblak', harga:12000, stok:38),
      Product(id:'3', nama:'Dimsum', harga:15000, stok:30),
      Product(id:'4', nama:'Es Teh', kategori:'Minuman', harga:5000, stok:38),
      Product(id:'5', nama:'Es Jeruk', kategori:'Minuman', harga:7000, stok:78),
      Product(id:'6', nama:'Kerupuk', harga:3000, stok:36),
    ];
  }
  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('mazaya_db_v83') ?? sp.getString('mazaya_db_backup');
    if (raw != null) { try { applyDb(jsonDecode(raw)); } catch (_) { _seed(); } } else { _seed(); }
    if (mounted) setState((){});
  }
  Future<void> save({bool push = true}) async {
    final raw = jsonEncode(dbJson());
    final sp = await SharedPreferences.getInstance();
    await sp.setString('mazaya_db_v83', raw);
    await sp.setString('mazaya_db_backup', raw);
    if (push && !_applyingRemote) {
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(seconds: 2), pushCloud);
    }
    if (mounted) setState((){});
  }
  DocumentReference get cloudDoc => FirebaseFirestore.instance.collection('mazaya').doc('main');
  Future<void> pushCloud() async {
    try {
      await cloudDoc.set({'data': jsonEncode(dbJson()), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      cloudStatus = 'Cloud: ONLINE tersinkron ${jam(DateTime.now())}';
    } catch (e) {
      cloudStatus = 'Cloud: ERROR $e';
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(seconds: 15), pushCloud);
    }
    if (mounted) setState((){});
  }
  void _listenCloud() {
    try {
      _sub = cloudDoc.snapshots().listen((snap) async {
        if (!snap.exists) return;
        final data = (snap.data() as Map<String,dynamic>?)?['data'];
        if (data is! String) return;
        _applyingRemote = true;
        try { applyDb(jsonDecode(data)); } catch (_) {}
        _applyingRemote = false;
        cloudStatus = 'Cloud: ONLINE tersinkron ${jam(DateTime.now())}';
        await save(push: false);
      }, onError: (e) { cloudStatus = 'Cloud: ERROR $e'; if (mounted) setState((){}); });
    } catch (e) { cloudStatus = 'Cloud: ERROR $e'; }
  }

  void toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  Future<String?> inputDialog(String judul, String label, {String awal='', bool angka=false}) async {
    final c = TextEditingController(text: awal);
    return showDialog<String>(context: context, builder: (_) => AlertDialog(
      title: Text(judul),
      content: TextField(controller: c, keyboardType: angka ? TextInputType.number : TextInputType.text, decoration: InputDecoration(labelText: label)),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Batal')), ElevatedButton(onPressed: ()=>Navigator.pop(context, c.text.trim()), child: const Text('Simpan'))],
    ));
  }

  // ---------- PAGES ----------
  @override Widget build(BuildContext context) {
    if (kasir.isEmpty) return _rolePage();
    final pages = [_dashboard(), _kasirPage(), _produkPage(), _pengeluaranPage(), _settlePage(), _riwayatPage(), _laporanPage(), _omsetPersonilPage(), _sinkronPage(), _pengaturanPage()];
    final menu = [
      [Icons.dashboard,'Dashboard'],[Icons.point_of_sale,'Kasir'],[Icons.inventory,'Produk & Stok'],
      [Icons.money_off,'Pengeluaran'],[Icons.calculate,'Settle Shift'],[Icons.history,'Riwayat'],
      [Icons.bar_chart,'Laporan'],[Icons.people,'Omset Personil'],[Icons.cloud_sync,'Sinkron Online'],[Icons.settings,'Pengaturan'],
    ];
    final portrait = MediaQuery.of(context).size.height > MediaQuery.of(context).size.width;
    if (_lastPortrait != portrait) { _lastPortrait = portrait; sidebarOpen = !portrait; }
    return Scaffold(body: Row(children: [
      AnimatedContainer(duration: const Duration(milliseconds: 250), width: sidebarOpen ? 190 : 0,
        color: const Color(0xFFC62828),
        child: sidebarOpen ? Column(children: [
        const SizedBox(height: 24),
        CircleAvatar(radius: 34, backgroundColor: Colors.white, backgroundImage: logoB64!=null ? MemoryImage(base64Decode(logoB64!)) : null,
          child: logoB64==null ? const Text('MK', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 22)) : null),
        const SizedBox(height: 8),
        const Text('Mazaya Kitchen', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
        const Text('Surabaya', style: TextStyle(color: Colors.white70, fontSize: 12)),
        Chip(label: Text('$kasir \u2022 ${jabatan[kasir] ?? ''}', style: const TextStyle(fontSize: 11))),
        const SizedBox(height: 10),
        Expanded(child: ListView.builder(itemCount: menu.length, itemBuilder: (_,i)=>ListTile(
          leading: Icon(menu[i][0] as IconData, color: Colors.white),
          title: Text(menu[i][1] as String, style: TextStyle(color: Colors.white, fontWeight: page==i?FontWeight.bold:FontWeight.normal)),
          selected: page==i, selectedTileColor: Colors.black26,
          onTap: ()=>setState((){ page=i; if (portrait) sidebarOpen=false; }),
        ))),
        TextButton(onPressed: ()=>setState(()=>kasir=''), child: const Text('Ganti Personil', style: TextStyle(color: Colors.white))),
        const Padding(padding: EdgeInsets.all(8), child: Text('Mazaya Kitchen POS v8.9', style: TextStyle(color: Colors.white70, fontSize: 11))),
      ]) : const SizedBox.shrink()),
      Expanded(child: Column(children: [
        Container(height: 48, color: const Color(0xFFC62828), child: Row(children: [
          IconButton(icon: Icon(sidebarOpen ? Icons.menu_open : Icons.menu, color: Colors.white),
            onPressed: ()=>setState(()=>sidebarOpen=!sidebarOpen)),
          Text(menu[page][1] as String, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(icon: const Icon(Icons.warning, color: Colors.yellow), tooltip: 'Emergency hubungi owner',
            onPressed: () async {
              if (waOwner.isEmpty) { toast('Nomor WhatsApp owner belum diisi di Pengaturan'); return; }
              final nomor = waOwner.replaceAll(RegExp(r'[^0-9]'), '');
              await launchUrl(Uri.parse('https://wa.me/$nomor?text=${Uri.encodeComponent('EMERGENCY Mazaya Kitchen! Saya $kasir butuh bantuan segera.')}'), mode: LaunchMode.externalApplication);
            }),
          Padding(padding: const EdgeInsets.only(right: 12),
            child: Text('$kasir', style: const TextStyle(color: Colors.white))),
        ])),
        Expanded(child: pages[page]),
      ])),
    ]));
  }

  Future<String?> _pinDialog() async {
    final c = TextEditingController();
    return showDialog<String>(context: context, builder: (_) => AlertDialog(
      title: const Text('PIN Owner'),
      content: TextField(controller: c, obscureText: true, keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Masukkan PIN')),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context, '__LUPA__'), child: const Text('Lupa PIN')),
        TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Batal')),
        ElevatedButton(onPressed: ()=>Navigator.pop(context, c.text.trim()), child: const Text('Masuk'))],
    ));
  }
  Widget _rolePage() => Scaffold(body: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
    CircleAvatar(radius: 44, backgroundColor: Colors.red, backgroundImage: logoB64!=null ? MemoryImage(base64Decode(logoB64!)) : null,
      child: logoB64==null ? const Text('MK', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 28)) : null),
    const SizedBox(height: 12),
    const Text('Mazaya Kitchen POS v8.9', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const Text('Pencet nama untuk masuk sebagai personil itu'),
    const SizedBox(height: 20),
    Wrap(spacing: 12, runSpacing: 12, children: personil.map((n)=>ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18)),
      onPressed: () async {
        if ((jabatan[n] ?? '') == 'Owner') {
          final pin = await _pinDialog();
          if (pin == null) return;
          if (pin == '__LUPA__') {
            final cara = await showDialog<String>(context: context, builder: (_) => SimpleDialog(
              title: const Text('Lupa PIN, pilih cara verifikasi'),
              children: [
                SimpleDialogOption(child: const ListTile(leading: Icon(Icons.key), title: Text('Kode Pemulihan')),
                  onPressed: ()=>Navigator.pop(context,'kode')),
                SimpleDialogOption(child: const ListTile(leading: Icon(Icons.chat, color: Colors.green), title: Text('Verifikasi WhatsApp Owner'),
                  subtitle: Text('Minta persetujuan ke nomor WhatsApp owner')),
                  onPressed: ()=>Navigator.pop(context,'wa')),
              ]));
            if (cara == 'kode') {
              if (recoveryCode.isEmpty) { toast('Kode pemulihan belum diatur, pakai verifikasi WhatsApp'); return; }
              final kode = await inputDialog('Lupa PIN','Kode pemulihan owner');
              if (kode == null) return;
              if (kode != recoveryCode) { toast('Kode pemulihan salah'); return; }
              final baru = await inputDialog('PIN Baru','PIN owner baru', angka: true);
              if (baru == null || baru.isEmpty) return;
              ownerPin = baru; await save(); toast('PIN berhasil diganti, silakan masuk');
              return;
            }
            if (cara == 'wa') {
              if (waOwner.isEmpty) { toast('Nomor WhatsApp owner belum diisi di Pengaturan'); return; }
              resetReqId = (1000 + DateTime.now().millisecond).toString();
              resetReqStatus = 'menunggu'; _seenResetReq = resetReqId;
              await save(); await pushCloud();
              final nomor = waOwner.replaceAll(RegExp(r'[^0-9]'), '');
              final pesan = 'Mazaya Kitchen: permintaan reset PIN Owner. Kode permintaan: $resetReqId. '
                'Buka aplikasi Mazaya Kitchen di HP owner lalu pencet Setujui pada popup permintaan reset PIN.';
              await launchUrl(Uri.parse('https://wa.me/$nomor?text=${Uri.encodeComponent(pesan)}'), mode: LaunchMode.externalApplication);
              if (!mounted) return;
              await showDialog(context: context, builder: (_) => AlertDialog(
                title: const Text('Menunggu Persetujuan Owner'),
                content: Text('Permintaan terkirim ke WhatsApp owner.\nKode permintaan: $resetReqId\n\nOwner membuka aplikasi di HP-nya dan pencet Setujui, lalu pencet Cek Persetujuan di sini.'),
                actions: [
                  TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Batal')),
                  ElevatedButton(onPressed: () async {
                    // ambil status terbaru dari cloud
                    try {
                      final snap = await cloudDoc.get();
                      final data = (snap.data() as Map<String,dynamic>?)?['data'];
                      if (data is String) applyDb(jsonDecode(data));
                    } catch (_) {}
                    if (!mounted) return;
                    if (resetReqStatus == 'disetujui') {
                      Navigator.pop(context);
                      final baru = await inputDialog('PIN Baru','PIN owner baru', angka: true);
                      if (baru == null || baru.isEmpty) return;
                      ownerPin = baru; resetReqId=''; resetReqStatus='';
                      await save(); await pushCloud();
                      toast('PIN berhasil diganti, silakan masuk');
                    } else if (resetReqStatus == 'ditolak') {
                      Navigator.pop(context); toast('Permintaan ditolak owner');
                    } else {
                      toast('Belum disetujui, tunggu owner membuka aplikasi');
                    }
                  }, child: const Text('Cek Persetujuan')),
                ]));
              return;
            }
            return;
          }
          if (pin != ownerPin) { toast('PIN salah'); return; }
        }
        setState((){ kasir=n; if(!shiftAktif && !shiftPersonil.contains(n)) shiftPersonil.add(n); });
        save();
        if (isOwner && notifText.isNotEmpty && _seenNotifId != null && notifId.isNotEmpty) {
          // notifikasi shift terakhir untuk owner
        }
      },
      child: Text('$n\n${jabatan[n] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17)),
    )).toList()),
    const SizedBox(height: 16),
    TextButton.icon(icon: const Icon(Icons.person_add), label: const Text('Tambah Personil'), onPressed: () async {
      final nama = await inputDialog('Tambah Personil','Nama'); if (nama==null||nama.isEmpty) return;
      final jab = await inputDialog('Jabatan','Jabatan (Owner/Kasir/dll)', awal:'Kasir');
      personil.add(nama); jabatan[nama]=jab??'Kasir'; save();
    }),
    Text(cloudStatus, style: const TextStyle(color: Colors.grey)),
  ]))));

  Widget _card(String t, String v, IconData ic) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
    Icon(ic, color: Colors.red, size: 32), const SizedBox(height: 8), Text(t), Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
  ])));
  Widget _dashboard() {
    final hariIni = txs.where((t)=>dkey(t.waktu)==dkey(DateTime.now())).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Dashboard', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text(cloudStatus), const SizedBox(height: 12),
      Wrap(spacing: 12, runSpacing: 12, children: [
        _card('Omset Hari Ini', rp(hariIni.fold<int>(0,(s,t)=>s+t.total)), Icons.payments),
        _card('Transaksi Hari Ini', '${hariIni.length}', Icons.receipt),
        _card('Omset Shift', rp(omsetShift), Icons.point_of_sale),
        _card('Settle Sementara', rp(settleNow), Icons.calculate),
        _card('Personil Shift', '${shiftPersonil.length}', Icons.people),
        _card('Target Harian', targetHarian>0 ? '${rp(omsetShift)} / ${rp(targetHarian)}' : '-', Icons.flag),
      ]),
    ]);
  }

  Widget _menuGrid() {
    final kats = ['Semua', ...{for (var p in products) p.kategori}];
    final tampil = products.where((p)=>kategori=='Semua'||p.kategori==kategori).toList();
    final portrait = MediaQuery.of(context).size.height > MediaQuery.of(context).size.width;
    return Column(children: [
      SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8),
        child: Row(children: kats.map((k)=>Padding(padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(k), selected: kategori==k, onSelected: (_)=>setState(()=>kategori=k)))).toList())),
      Expanded(child: GridView.builder(padding: const EdgeInsets.all(10),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: portrait ? 4 : 3, childAspectRatio: 1.05, crossAxisSpacing: 10, mainAxisSpacing: 10),
        itemCount: tampil.length, itemBuilder: (_,i) {
          final p = tampil[i];
          final qty = cart.where((e)=>e.p.id==p.id).fold<int>(0,(s,e)=>s+e.qty);
          return InkWell(onTap: (){ setState((){ final ex = cart.where((e)=>e.p.id==p.id); if (ex.isEmpty) cart.add(CartItem(p,1)); else ex.first.qty++; }); },
            child: Card(child: Stack(children: [
              Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(backgroundColor: Colors.red.shade100, child: Text(p.inisial, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                const SizedBox(height: 6), Text(p.nama, style: const TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                Text(rp(p.harga)), Text(p.unlimited ? 'Stok: \u221e' : 'Stok: ${p.stok}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ])),
              if (qty>0) Positioned(right: 6, top: 6, child: CircleAvatar(radius: 14, backgroundColor: Colors.red, child: Text('$qty', style: const TextStyle(color: Colors.white, fontSize: 12)))),
            ])));
        })),
    ]);
  }
  Widget _cartPanel() => Container(color: Colors.white, padding: const EdgeInsets.all(12), child: Column(children: [
    const Text('Keranjang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    const Divider(),
    Expanded(child: cart.isEmpty
      ? const Center(child: Text('Keranjang kosong', style: TextStyle(color: Colors.grey)))
      : ListView.builder(itemCount: cart.length, itemBuilder: (_,i) {
          final e = cart[i];
          return ListTile(dense: true, contentPadding: EdgeInsets.zero,
            title: Text(e.p.nama), subtitle: Text('${e.qty} x ${rp(e.p.harga)} = ${rp(e.qty*e.p.harga)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.remove), onPressed: ()=>setState((){ e.qty--; if(e.qty<=0) cart.removeAt(i); })),
              Text('${e.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.add), onPressed: ()=>setState(()=>e.qty++)),
            ]));
        })),
  ]));
  Widget _paymentPanel() => Container(color: Colors.white, padding: const EdgeInsets.all(12),
    child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Text('Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
    const Divider(),
    Row(children: [const Text('Diskon % '), SizedBox(width: 70, child: TextField(controller: diskonC, keyboardType: TextInputType.number, onChanged: (_)=>setState((){})))]),
    Row(children: [const Text('Metode: '), Expanded(child: DropdownButton<String>(isExpanded: true, value: metode,
      items: ['Tunai','QRIS','Transfer','Debit'].map((m)=>DropdownMenuItem(value:m, child:Text(m))).toList(),
      onChanged: (v)=>setState((){ metode=v!; if (metode!='Tunai') bayarC.text='$grandTotal'; })))]),
    if (metode=='Tunai') ...[
      TextField(controller: bayarC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bayar (Rp)'), onChanged: (_)=>setState((){})),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [1000,2000,5000,10000,20000,50000,100000].map((n) {
        final q = pecahanQty[n] ?? 0;
        return ActionChip(
          backgroundColor: q>0 ? Colors.red.shade100 : null,
          label: Text(q>0 ? '${rp(n)} x$q' : rp(n), style: TextStyle(fontWeight: q>0?FontWeight.bold:FontWeight.normal)),
          onPressed: ()=>setState((){ pecahanQty[n]=q+1; bayarC.text='${(int.tryParse(bayarC.text)??0)+n}'; }));
      }).toList()
        ..add(ActionChip(label: const Text('Uang Pas'), onPressed: ()=>setState((){ pecahanQty.clear(); bayarC.text='$grandTotal'; })))
        ..add(ActionChip(label: const Text('Hapus'), onPressed: ()=>setState((){ pecahanQty.clear(); bayarC.clear(); })))),
    ],
    const SizedBox(height: 10),
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total', style: TextStyle(fontSize: 17)), Text(rp(grandTotal), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))]),
    if (metode=='Tunai') Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Kembali'), Text(rp((int.tryParse(bayarC.text)??0)-grandTotal))]),
    const SizedBox(height: 10),
    SizedBox(height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
      onPressed: cart.isEmpty ? null : _checkout, child: const Text('BAYAR + PRINT', style: TextStyle(color: Colors.white, fontSize: 16)))),
  ])));
  Widget _kasirPage() {
    final portrait = MediaQuery.of(context).size.height > MediaQuery.of(context).size.width;
    if (portrait) {
      // Portrait: menu di atas, keranjang kiri bawah, payment kanan bawah
      return Column(children: [
        Expanded(flex: 5, child: _menuGrid()),
        const Divider(height: 1, thickness: 1),
        Expanded(flex: 4, child: Row(children: [
          Expanded(child: _cartPanel()),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: _paymentPanel()),
        ])),
      ]);
    }
    // Landscape: menu kiri, keranjang+payment kanan
    return Row(children: [
      Expanded(flex: 3, child: _menuGrid()),
      SizedBox(width: 330, child: Column(children: [
        Expanded(child: _cartPanel()),
        _paymentPanel(),
      ])),
    ]);
  }

  Future<void> _checkout() async {
    final bayar = metode=='Tunai' ? (int.tryParse(bayarC.text)??0) : grandTotal;
    if (bayar < grandTotal) { toast('Uang bayar kurang'); return; }
    final tx = Tx(id: DateTime.now().millisecondsSinceEpoch.toString(), kasir: kasir, metode: metode, waktu: DateTime.now(),
      total: grandTotal, diskon: diskonRp, bayar: bayar,
      items: cart.map((e)=>{'nama':e.p.nama,'kategori':e.p.kategori,'qty':e.qty,'harga':e.p.harga}).toList());
    for (final e in cart) { if (!e.p.unlimited) e.p.stok -= e.qty; }
    txs.add(tx);
    await _printStruk(tx, bayar);
    setState((){ cart.clear(); bayarC.clear(); pecahanQty.clear(); diskonC.text='0'; });
    await save();
    toast('Transaksi tersimpan. Kembali ${rp(bayar-tx.total)}');
  }

  Future<void> _printStruk(Tx tx, int bayar) async {
    final lebar = lebarStruk==58 ? 32 : 48;
    String garis() => '-' * lebar;
    final lines = <String>[];
    if (templateStruk!='Hemat Kertas') { lines.add('MAZAYA KITCHEN'); lines.add('Surabaya'); }
    if (templateStruk=='Lengkap') { lines.add('${dkey(tx.waktu)} ${jam(tx.waktu)}'); lines.add('Kasir: ${tx.kasir} (${jabatan[tx.kasir] ?? ''})'); }
    lines.add(garis());
    for (final it in tx.items) {
      lines.add('${it['nama']} ${it['qty']}x${it['harga']} ${rp((it['qty'] as int)*(it['harga'] as int))}');
    }
    lines.add(garis());
    if (tx.diskon>0) lines.add('Diskon: -${rp(tx.diskon)}');
    lines.add('Total: ${rp(tx.total)}');
    lines.add('${tx.metode}: ${rp(bayar)}');
    if (tx.metode=='Tunai') lines.add('Kembali: ${rp(bayar-tx.total)}');
    if (templateStruk!='Hemat Kertas') lines.add('Terima kasih');
    try {
      final printer = BlueThermalPrinter.instance;
      if ((await printer.isConnected) ?? false) {
        for (final l in lines) { await printer.printCustom(l, 1, 0); }
        await printer.printNewLine(); await printer.printNewLine();
      } else { toast('Printer belum terhubung, struk dilewati'); }
    } catch (e) { toast('Print gagal: $e'); }
  }

  Widget _produkPage() => Scaffold(
    floatingActionButton: FloatingActionButton(backgroundColor: Colors.red, onPressed: ()=>_editProduk(null), child: const Icon(Icons.add)),
    body: ListView.builder(padding: const EdgeInsets.all(12), itemCount: products.length, itemBuilder: (_,i) {
      final p = products[i];
      return Card(child: ListTile(
        leading: CircleAvatar(backgroundColor: Colors.red.shade100, child: Text(p.inisial, style: const TextStyle(color: Colors.red))),
        title: Text('${p.nama}  ${p.kode.isEmpty?'':'(${p.kode})'}'),
        subtitle: Text('${p.kategori} • ${rp(p.harga)}/${p.satuan} • ${p.unlimited?'Stok ∞':'Stok ${p.stok}'}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.edit), onPressed: ()=>_editProduk(p)),
          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: (){ products.removeAt(i); save(); }),
        ]),
      ));
    }),
  );
  Future<void> _editProduk(Product? p) async {
    final nama = TextEditingController(text: p?.nama ?? '');
    final kat = TextEditingController(text: p?.kategori ?? 'Makanan');
    final harga = TextEditingController(text: '${p?.harga ?? ''}');
    final stok = TextEditingController(text: '${p?.stok ?? 0}');
    final satuan = TextEditingController(text: p?.satuan ?? 'pcs');
    final kode = TextEditingController(text: p?.kode ?? '');
    bool unlimited = p?.unlimited ?? false;
    final ok = await showDialog<bool>(context: context, builder: (_) => StatefulBuilder(builder: (_,setS)=>AlertDialog(
      title: Text(p==null?'Tambah Menu':'Edit Menu'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama')),
        TextField(controller: kat, decoration: const InputDecoration(labelText: 'Kategori')),
        TextField(controller: harga, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga jual')),
        TextField(controller: stok, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok')),
        TextField(controller: satuan, decoration: const InputDecoration(labelText: 'Satuan')),
        TextField(controller: kode, decoration: const InputDecoration(labelText: 'Kode produk')),
        SwitchListTile(title: const Text('Stok unlimited'), value: unlimited, onChanged: (v)=>setS(()=>unlimited=v)),
      ])),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context,false), child: const Text('Batal')),
        ElevatedButton(onPressed: ()=>Navigator.pop(context,true), child: const Text('Simpan'))],
    )));
    if (ok!=true || nama.text.trim().isEmpty) return;
    if (p==null) {
      products.add(Product(id: DateTime.now().millisecondsSinceEpoch.toString(), nama: nama.text.trim(), kategori: kat.text.trim(),
        harga: int.tryParse(harga.text)??0, stok: int.tryParse(stok.text)??0, satuan: satuan.text.trim(), kode: kode.text.trim(), unlimited: unlimited));
    } else {
      p.nama=nama.text.trim(); p.kategori=kat.text.trim(); p.harga=int.tryParse(harga.text)??0;
      p.stok=int.tryParse(stok.text)??0; p.satuan=satuan.text.trim(); p.kode=kode.text.trim(); p.unlimited=unlimited;
    }
    save();
  }

  Widget _pengeluaranPage() => Scaffold(
    floatingActionButton: FloatingActionButton(backgroundColor: Colors.red, onPressed: () async {
      final ket = await inputDialog('Pengeluaran','Keterangan'); if (ket==null||ket.isEmpty) return;
      final jml = await inputDialog('Pengeluaran','Jumlah (Rp)', angka: true); if (jml==null) return;
      expenses.add(Expense(id: DateTime.now().millisecondsSinceEpoch.toString(), ket: ket, jumlah: int.tryParse(jml)??0, waktu: DateTime.now()));
      save();
    }, child: const Icon(Icons.add)),
    body: ListView(padding: const EdgeInsets.all(12), children: [
      Text('Pengeluaran Shift: ${rp(pengeluaranShift)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(isOwner ? 'Anda Owner: pengeluaran bisa diedit/dihapus' : 'Login $kasir: edit pengeluaran hanya Owner, ganti personil ke Owner untuk edit', style: const TextStyle(color: Colors.grey)),
      ...expenses.reversed.map((e)=>Card(child: ListTile(title: Text(e.ket), subtitle: Text('${dkey(e.waktu)} ${jam(e.waktu)}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(rp(e.jumlah), style: const TextStyle(fontWeight: FontWeight.bold)),
          if (isOwner) IconButton(icon: const Icon(Icons.edit), onPressed: () async {
            final ket = await inputDialog('Edit Pengeluaran','Keterangan', awal: e.ket); if (ket==null||ket.isEmpty) return;
            final jml = await inputDialog('Edit Pengeluaran','Jumlah (Rp)', awal: '${e.jumlah}', angka: true); if (jml==null) return;
            e.ket = ket; e.jumlah = int.tryParse(jml) ?? e.jumlah; save(); toast('Pengeluaran direvisi');
          }),
          if (isOwner) IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: (){ expenses.remove(e); save(); }),
          if (!isOwner) const Icon(Icons.lock, color: Colors.grey),
        ])))),
    ]),
  );

  Widget _settlePage() {
    Widget row(String t, int v, {bool bold=false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(t, style: TextStyle(fontWeight: bold?FontWeight.bold:FontWeight.normal, fontSize: bold?18:15)),
        Text(rp(v), style: TextStyle(fontWeight: bold?FontWeight.bold:FontWeight.normal, fontSize: bold?18:15))]));
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Settle Shift', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text('Mulai: ${dkey(shiftMulai)} ${jam(shiftMulai)} • Personil: ${shiftPersonil.join(', ')}'),
      const SizedBox(height: 10),
      if (shiftAktif) const Chip(avatar: Icon(Icons.lock, size: 16), label: Text('Shift berjalan, personil terkunci sampai tutup shift')),
      Wrap(spacing: 8, children: personil.map((n)=>FilterChip(label: Text(n), selected: shiftPersonil.contains(n),
        onSelected: shiftAktif ? null : (v){ setState(()=> v ? shiftPersonil.add(n) : shiftPersonil.remove(n)); save(); })).toList()),
      const SizedBox(height: 10),
      if (!shiftAktif) SizedBox(height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
        onPressed: shiftPersonil.isEmpty ? null : () async {
          setState((){ shiftAktif = true; shiftMulai = DateTime.now(); });
          await save(); toast('Shift dimulai, personil terkunci');
        }, child: const Text('MULAI SHIFT', style: TextStyle(color: Colors.white, fontSize: 17)))),
      const Divider(),
      row('Modal awal', modalAwal), row('Omset shift', omsetShift), row('Non tunai', -nonTunaiShift),
      row('Pengeluaran', -pengeluaranShift), row('Gaji ${rp(gajiPer)} x ${shiftPersonil.length}', -gajiPer*shiftPersonil.length),
      row('Insentif harian ${targetHit?'(target tercapai)':'(target belum)'}', -insentifTotal),
      const Divider(), row('SETTLE (uang tunai disetor)', settleNow, bold: true),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ElevatedButton(onPressed: () async { final v=await inputDialog('Modal Awal','Modal (Rp)', awal:'$modalAwal', angka:true); if(v!=null){modalAwal=int.tryParse(v)??0; save();} }, child: const Text('Atur Modal')),
        ElevatedButton(onPressed: () async { final v=await inputDialog('Gaji','Gaji per personil (Rp)', awal:'$gajiPer', angka:true); if(v!=null){gajiPer=int.tryParse(v)??0; save();} }, child: const Text('Atur Gaji')),
        ElevatedButton(onPressed: () async { final v=await inputDialog('Bonus Harian','Bonus per personil (Rp)', awal:'$bonusHarian', angka:true); if(v!=null){bonusHarian=int.tryParse(v)??0; save();} }, child: const Text('Atur Bonus')),
        ElevatedButton(onPressed: () async { final v=await inputDialog('Target Harian','Target omset (Rp)', awal:'$targetHarian', angka:true); if(v!=null){targetHarian=int.tryParse(v)??0; save();} }, child: const Text('Atur Target')),
      ]),
      const SizedBox(height: 20),
      SizedBox(height: 52, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
        onPressed: !shiftAktif ? null : () async {
          // Record laporan per shift (snapshot permanen)
          final perP = <String,int>{};
          final perPersonilNow = shiftPersonil.isEmpty ? 0 : omsetShift ~/ shiftPersonil.length;
          for (final n in shiftPersonil) perP[n] = perPersonilNow;
          final perI = <String,List<int>>{}; final perK = <String,List<int>>{};
          for (final t in txShift) for (final it in t.items) {
            final q = it['qty'] as int; final v = q * (it['harga'] as int);
            perI.putIfAbsent(it['nama'], ()=>[0,0]); perI[it['nama']]![0]+=q; perI[it['nama']]![1]+=v;
            perK.putIfAbsent(it['kategori']??'-', ()=>[0,0]); perK[it['kategori']??'-']![0]+=q; perK[it['kategori']??'-']![1]+=v;
          }
          shifts.add(ShiftRec(id: DateTime.now().millisecondsSinceEpoch.toString(), waktu: DateTime.now(), mulai: shiftMulai,
            personil: List.from(shiftPersonil), modal: modalAwal, omset: omsetShift, nonTunai: nonTunaiShift,
            pengeluaran: pengeluaranShift, gajiPer: gajiPer, bonusPer: targetHit?bonusHarian:0, settle: settleNow,
            txCount: txShift.length, perPersonil: perP, perItem: perI, perKategori: perK));
          // Tutup shift TIDAK menghapus riwayat; shift baru personil mulai dari 0
          final laporanShift = 'LAPORAN TUTUP SHIFT MAZAYA KITCHEN\n'
            '${dkey(shiftMulai)} ${jam(shiftMulai)} s/d ${jam(DateTime.now())}\n'
            'Personil: ${perP.entries.map((e)=>'${e.key} ${rp(e.value)}').join(', ')}\n'
            'Omset: ${rp(omsetShift)} (${txShift.length} transaksi)\n'
            'Non tunai: ${rp(nonTunaiShift)}\nPengeluaran: ${rp(pengeluaranShift)}\n'
            'Settle disetor: ${rp(settleNow)}';
          notifId = DateTime.now().millisecondsSinceEpoch.toString();
          notifText = laporanShift; _seenNotifId = notifId;
          shiftMulai = DateTime.now(); modalAwal = 0; shiftPersonil = []; shiftAktif = false;
          await save(); await pushCloud();
          toast('Shift ditutup, notifikasi terkirim ke HP owner');
          if (waOwner.isNotEmpty) {
            final nomor = waOwner.replaceAll(RegExp(r'[^0-9]'), '');
            await launchUrl(Uri.parse('https://wa.me/$nomor?text=${Uri.encodeComponent(laporanShift)}'), mode: LaunchMode.externalApplication);
          } else { toast('Nomor WhatsApp owner belum diisi'); _wa(laporanShift); }
        }, child: Text(shiftAktif ? 'TUTUP SHIFT' : 'TUTUP SHIFT (mulai shift dulu)', style: TextStyle(color: Colors.white, fontSize: 17)))),
      const SizedBox(height: 16),
      const Text('Riwayat Settle', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ...shifts.reversed.map((s)=>Card(child: ListTile(
        title: Text('${dkey(s.waktu)} ${jam(s.waktu)} • ${s.personil.join(', ')}'),
        subtitle: Text('Omset ${rp(s.omset)} • Non tunai ${rp(s.nonTunai)} • Keluar ${rp(s.pengeluaran)}'),
        trailing: Text(rp(s.settle), style: const TextStyle(fontWeight: FontWeight.bold))))),
    ]);
  }

  Widget _riwayatPage() => ListView.builder(padding: const EdgeInsets.all(12), itemCount: txs.length, itemBuilder: (_,i) {
    final t = txs.reversed.toList()[i];
    return Card(child: ExpansionTile(
      title: Text('${dkey(t.waktu)} ${jam(t.waktu)} • ${t.metode} • ${t.kasir}'),
      trailing: Text(rp(t.total), style: const TextStyle(fontWeight: FontWeight.bold)),
      children: [
        ...t.items.map((it)=>ListTile(title: Text('${it['nama']}'), subtitle: Text('${it['qty']} x ${rp(it['harga'])}'))),
        Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, height: 46,
          child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            icon: const Icon(Icons.print, color: Colors.white),
            label: const Text('RESTRUK / CETAK ULANG', style: TextStyle(color: Colors.white)),
            onPressed: () async { await _printStruk(t, t.bayar==0 ? t.total : t.bayar); toast('Struk dicetak ulang'); }))),
      ],
    ));
  });

  List<Tx> get lapTxs => txs.where((t)=>!t.waktu.isBefore(DateTime(lapDari.year,lapDari.month,lapDari.day)) && t.waktu.isBefore(DateTime(lapSampai.year,lapSampai.month,lapSampai.day).add(const Duration(days:1)))).toList();
  String laporanText() {
    final perItem = <String,List<int>>{}; final perKat = <String,List<int>>{};
    for (final t in lapTxs) for (final it in t.items) {
      final q = it['qty'] as int; final v = q * (it['harga'] as int);
      perItem.putIfAbsent(it['nama'], ()=>[0,0]); perItem[it['nama']]![0]+=q; perItem[it['nama']]![1]+=v;
      perKat.putIfAbsent(it['kategori']??'-', ()=>[0,0]); perKat[it['kategori']??'-']![0]+=q; perKat[it['kategori']??'-']![1]+=v;
    }
    final b = StringBuffer('LAPORAN MAZAYA KITCHEN\n${dkey(lapDari)} s/d ${dkey(lapSampai)}\n');
    b.writeln('Total omset: ${rp(lapTxs.fold<int>(0,(s,t)=>s+t.total))} (${lapTxs.length} transaksi)\n\nPER ITEM');
    perItem.forEach((k,v)=>b.writeln('$k: qty ${v[0]} = ${rp(v[1])}'));
    b.writeln('\nPER KATEGORI');
    perKat.forEach((k,v)=>b.writeln('$k: qty ${v[0]} = ${rp(v[1])}'));
    return b.toString();
  }
  String laporanCsv() {
    final b = StringBuffer('tanggal,jam,kasir,metode,item,kategori,qty,harga,subtotal\n');
    for (final t in lapTxs) for (final it in t.items) {
      b.writeln('${dkey(t.waktu)},${jam(t.waktu)},${t.kasir},${t.metode},${it['nama']},${it['kategori']},${it['qty']},${it['harga']},${(it['qty'] as int)*(it['harga'] as int)}');
    }
    return b.toString();
  }
  Future<void> _wa(String text) async {
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) toast('WhatsApp tidak bisa dibuka');
  }
  void _setLapMode(String m) {
    final now = DateTime.now();
    setState(() {
      lapMode = m;
      if (m=='24 Jam') { lapDari = now.subtract(const Duration(hours: 24)); lapSampai = now; }
      if (m=='7 Hari') { lapDari = now.subtract(const Duration(days: 7)); lapSampai = now; }
      if (m=='MTD') { lapDari = DateTime(now.year, now.month, 1); lapSampai = now; }
      if (m=='YTD') { lapDari = DateTime(now.year, 1, 1); lapSampai = now; }
    });
  }
  Map<String,List<int>> _grouped() {
    final out = <String,List<int>>{};
    if (lapGroup=='Per Personil') {
      for (final sh in shifts.where((sh)=>!sh.waktu.isBefore(lapDari) && !sh.waktu.isAfter(lapSampai.add(const Duration(days:1))))) {
        final pp = sh.perPersonil.isNotEmpty ? sh.perPersonil
          : {for (final n in sh.personil) n: sh.personil.isEmpty?0:sh.omset~/sh.personil.length};
        pp.forEach((n,v){ out.putIfAbsent(n,()=>[0,0]); out[n]![0]+=1; out[n]![1]+=v; });
      }
      if (shiftPersonil.isNotEmpty && omsetShift>0) {
        final per = omsetShift ~/ shiftPersonil.length;
        for (final n in shiftPersonil) { out.putIfAbsent(n,()=>[0,0]); out[n]![1]+=per; }
      }
      return out;
    }
    for (final t in lapTxs) for (final it in t.items) {
      final key = lapGroup=='Per Kategori' ? (it['kategori']??'-') : it['nama'];
      out.putIfAbsent(key,()=>[0,0]);
      out[key]![0] += it['qty'] as int;
      out[key]![1] += (it['qty'] as int)*(it['harga'] as int);
    }
    return out;
  }
  Widget _laporanPage() {
    final grouped = _grouped();
    final maxV = grouped.values.fold<int>(1,(m,v)=>v[1]>m?v[1]:m);
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Laporan Owner', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('Berjalan terus 24 jam / 7 hari, tidak ikut reset saat tutup shift'),
      const SizedBox(height: 10),
      Wrap(spacing: 8, children: ['24 Jam','7 Hari','MTD','YTD','Tanggal'].map((m)=>
        ChoiceChip(label: Text(m), selected: lapMode==m, onSelected: (_)=>_setLapMode(m))).toList()),
      if (lapMode=='Tanggal') Wrap(spacing: 8, children: [
        ActionChip(label: Text('Dari: ${dkey(lapDari)}'), onPressed: () async { final d=await showDatePicker(context:context, initialDate:lapDari, firstDate:DateTime(2020), lastDate:DateTime.now()); if(d!=null) setState(()=>lapDari=d); }),
        ActionChip(label: Text('Sampai: ${dkey(lapSampai)}'), onPressed: () async { final d=await showDatePicker(context:context, initialDate:lapSampai, firstDate:DateTime(2020), lastDate:DateTime.now()); if(d!=null) setState(()=>lapSampai=d); }),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: ['Per Item','Per Kategori','Per Personil'].map((g)=>
        ChoiceChip(label: Text(g), selected: lapGroup==g, onSelected: (_)=>setState(()=>lapGroup=g))).toList()),
      const SizedBox(height: 10),
      Text('Omset: ${rp(lapTxs.fold<int>(0,(s,t)=>s+t.total))} - ${lapTxs.length} transaksi', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      ...grouped.entries.map((e)=>Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lapGroup=='Per Personil' ? '${e.key}: ${e.value[0]} shift = ${rp(e.value[1])}' : '${e.key}: qty ${e.value[0]} = ${rp(e.value[1])}'),
        LinearProgressIndicator(value: e.value[1]/maxV, color: Colors.red, minHeight: 10),
      ]))),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ElevatedButton.icon(icon: const Icon(Icons.share), label: const Text('BAGIKAN LAPORAN'), onPressed: () async {
          await Clipboard.setData(ClipboardData(text: '${laporanText()}\n\n---CSV---\n${laporanCsv()}'));
          toast('Laporan txt+csv tersalin');
          _wa(laporanText());
        }),
        ElevatedButton.icon(icon: const Icon(Icons.chat), label: const Text('Kirim WhatsApp'), onPressed: ()=>_wa(laporanText())),
        ElevatedButton.icon(icon: const Icon(Icons.storage), label: const Text('Kirim Database+CSV'), onPressed: () async {
          await Clipboard.setData(ClipboardData(text: jsonEncode(dbJson())));
          toast('Database tersalin ke clipboard');
          _wa('Database Mazaya Kitchen ${dkey(DateTime.now())}\n\n${laporanCsv()}');
        }),
      ]),
      const SizedBox(height: 24),
      const Text('Laporan Per Shift (terekam saat tutup shift)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Card(child: ListTile(
        title: Text('Shift BERJALAN sejak ${dkey(shiftMulai)} ${jam(shiftMulai)}'),
        subtitle: Text(shiftPersonil.isEmpty ? 'Belum ada personil dipilih'
          : shiftPersonil.map((n)=>'$n: ${rp(omsetShift~/shiftPersonil.length)}').join('\n')),
        trailing: Text(rp(omsetShift), style: const TextStyle(fontWeight: FontWeight.bold)),
      )),
      ...shifts.reversed.map((sh)=>Card(child: ExpansionTile(
        title: Text('Shift ${sh.mulai!=null?'${dkey(sh.mulai!)} ${jam(sh.mulai!)}':'-'} s/d ${dkey(sh.waktu)} ${jam(sh.waktu)}'),
        subtitle: Text('${sh.txCount} transaksi - settle ${rp(sh.settle)}'),
        trailing: Text(rp(sh.omset), style: const TextStyle(fontWeight: FontWeight.bold)),
        children: [
          const ListTile(title: Text('Omset per Personil', style: TextStyle(fontWeight: FontWeight.bold))),
          ...(sh.perPersonil.isNotEmpty ? sh.perPersonil.entries
              : sh.personil.map((n)=>MapEntry(n, sh.personil.isEmpty?0:sh.omset~/sh.personil.length)))
            .map((e)=>ListTile(title: Text(e.key), trailing: Text(rp(e.value)))),
          if (sh.perItem.isNotEmpty) const ListTile(title: Text('Per Item', style: TextStyle(fontWeight: FontWeight.bold))),
          ...sh.perItem.entries.map((e)=>ListTile(title: Text(e.key), subtitle: Text('qty ${e.value[0]}'), trailing: Text(rp(e.value[1])))),
          if (sh.perKategori.isNotEmpty) const ListTile(title: Text('Per Kategori', style: TextStyle(fontWeight: FontWeight.bold))),
          ...sh.perKategori.entries.map((e)=>ListTile(title: Text(e.key), subtitle: Text('qty ${e.value[0]}'), trailing: Text(rp(e.value[1])))),
        ],
      ))),
    ]);
  }


  Widget _omsetPersonilPage() {
    final now = DateTime.now();
    // Hari berjalan realtime dari shift aktif
    final perHariIni = shiftPersonil.isEmpty ? 0 : omsetShift ~/ shiftPersonil.length;
    // Akumulasi bulan ini dari riwayat settle + shift aktif
    final akum = <String,int>{};
    for (final s in shifts.where((s)=>s.waktu.year==now.year && s.waktu.month==now.month)) {
      if (s.personil.isEmpty) continue;
      final per = s.omset ~/ s.personil.length;
      for (final n in s.personil) akum[n] = (akum[n]??0) + per;
    }
    for (final n in shiftPersonil) akum[n] = (akum[n]??0) + perHariIni;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Omset Personil', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text('Hari ini: omset shift ${rp(omsetShift)} / ${shiftPersonil.length} personil = ${rp(perHariIni)} per personil (realtime)'),
      const SizedBox(height: 12),
      ...personil.map((n) {
        final total = akum[n] ?? 0;
        return Card(child: ListTile(
          leading: const CircleAvatar(backgroundColor: Colors.red, child: Icon(Icons.person, color: Colors.white)),
          title: Text('$n (${jabatan[n] ?? ''})'),
          subtitle: Text('Akumulasi bulan ini: ${rp(total)}\nBonus bulanan 1%: ${rp(total*0.01)}'),
          trailing: shiftPersonil.contains(n) ? Text(rp(perHariIni), style: const TextStyle(fontWeight: FontWeight.bold)) : null,
        ));
      }),
      const SizedBox(height: 16),
      const Text('Riwayat Harian per Personil', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ...shifts.reversed.map((s)=>Card(child: ListTile(
        title: Text(dkey(s.waktu)),
        subtitle: Text(s.personil.map((n)=>'$n: ${rp(s.personil.isEmpty?0:s.omset~/s.personil.length)}').join('\n')),
      ))),
    ]);
  }

  Widget _sinkronPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Sinkron Online', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    Text(cloudStatus, style: const TextStyle(fontSize: 17)),
    const Text('Penjualan HP kasir dan HP owner sinkron penuh semua menu, bukan mirroring.'),
    const SizedBox(height: 16),
    SizedBox(height: 52, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
      onPressed: pushCloud, child: const Text('KIRIM DATA KE CLOUD SEKARANG', style: TextStyle(color: Colors.white)))),
  ]);

  Widget _pengaturanPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Pengaturan', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    ListTile(title: const Text('Logo Mazaya Kitchen'), subtitle: const Text('Upload PNG, tampil di aplikasi & header struk hitam-putih'),
      trailing: ElevatedButton(onPressed: () async {
        final f = await ImagePicker().pickImage(source: ImageSource.gallery);
        if (f==null) return;
        logoB64 = base64Encode(await f.readAsBytes()); save();
      }, child: const Text('Pilih File'))),
    ListTile(title: const Text('Template Struk'), trailing: DropdownButton<String>(value: templateStruk,
      items: ['Klasik','Lengkap','Hemat Kertas'].map((t)=>DropdownMenuItem(value:t, child:Text(t))).toList(),
      onChanged: (v){ templateStruk=v!; save(); })),
    ListTile(title: const Text('Lebar Struk'), trailing: DropdownButton<int>(value: lebarStruk,
      items: [58,80].map((t)=>DropdownMenuItem(value:t, child:Text('${t}mm'))).toList(),
      onChanged: (v){ lebarStruk=v!; save(); })),
    ListTile(title: const Text('Hubungkan Printer Bluetooth'), trailing: ElevatedButton(onPressed: () async {
      try {
        final devices = await BlueThermalPrinter.instance.getBondedDevices();
        if (!mounted) return;
        showDialog(context: context, builder: (_) => SimpleDialog(title: const Text('Pilih Printer'),
          children: devices.map((d)=>SimpleDialogOption(child: Text('${d.name} (${d.address})'),
            onPressed: () async { Navigator.pop(context); await BlueThermalPrinter.instance.connect(d); toast('Printer terhubung'); })).toList()));
      } catch (e) { toast('Printer: $e'); }
    }, child: const Text('Hubungkan'))),
    const Divider(),
    const Divider(),
    ListTile(title: const Text('Nomor WhatsApp Owner'), subtitle: Text(waOwner.isEmpty ? 'Belum diisi, contoh 6281234567890' : waOwner),
      trailing: isOwner ? ElevatedButton(onPressed: () async {
        final v = await inputDialog('WhatsApp Owner','Nomor (628...)', awal: waOwner, angka: true);
        if (v!=null) { waOwner = v; save(); }
      }, child: const Text('Isi Nomor')) : const Icon(Icons.lock)),
    ListTile(title: const Text('PIN Owner'), subtitle: const Text('Diminta saat pencet nama Owner, awal 1234'),
      trailing: isOwner ? ElevatedButton(onPressed: () async {
        final v = await inputDialog('Ganti PIN Owner','PIN baru', angka: true);
        if (v!=null && v.isNotEmpty) { ownerPin = v; save(); toast('PIN diganti'); }
      }, child: const Text('Ganti PIN')) : const Icon(Icons.lock)),
    ListTile(title: const Text('Kode Pemulihan PIN'), subtitle: Text(recoveryCode.isEmpty ? 'Belum diatur, atur sebelum lupa PIN' : 'Sudah diatur'),
      trailing: isOwner ? ElevatedButton(onPressed: () async {
        final v = await inputDialog('Kode Pemulihan','Kode rahasia owner');
        if (v!=null && v.isNotEmpty) { recoveryCode = v; save(); toast('Kode pemulihan disimpan'); }
      }, child: const Text('Atur Kode')) : const Icon(Icons.lock)),
    SizedBox(height: 52, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
      icon: const Icon(Icons.warning, color: Colors.white),
      label: const Text('EMERGENCY - Hubungi Owner via WhatsApp', style: TextStyle(color: Colors.white)),
      onPressed: () async {
        if (waOwner.isEmpty) { toast('Nomor WhatsApp owner belum diisi'); return; }
        final nomor = waOwner.replaceAll(RegExp(r'[^0-9]'), '');
        await launchUrl(Uri.parse('https://wa.me/$nomor?text=${Uri.encodeComponent('EMERGENCY Mazaya Kitchen! Saya $kasir butuh bantuan segera.')}'), mode: LaunchMode.externalApplication);
      })),
    const Divider(),
    const Text('Personil & Jabatan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    ...personil.map((n)=>ListTile(title: Text(n), subtitle: Text(jabatan[n] ?? ''),
      trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () async {
        final j = await inputDialog('Jabatan $n','Jabatan', awal: jabatan[n] ?? '');
        if (j!=null) { jabatan[n]=j; save(); }
      }))),
  ]);
}
