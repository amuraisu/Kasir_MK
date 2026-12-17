
import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
void main() async{ WidgetsFlutterBinding.ensureInitialized(); try{ await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform); }catch(e){ print('FIREBASE INIT GAGAL: $e'); } runApp(MazayaApp()); }
class MazayaApp extends StatelessWidget{
  @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'Mazaya Kitchen POS',theme:ThemeData(primarySwatch:Colors.red,useMaterial3:false),home:HomePage());
}
String inisial2(String nama){
  var w=nama.trim().split(RegExp(r'\s+'));
  if(w.length>=2) return (w[0][0]+w[1][0]).toUpperCase();
  if(nama.length>=2) return nama.substring(0,2).toUpperCase();
  return nama.toUpperCase();
}
class Produk{
  String kode; String nama; String kategori; int harga; int stok; bool unlimited; String satuan;
  Produk({required this.kode,required this.nama,required this.kategori,required this.harga,required this.stok,this.unlimited=false,this.satuan='Porsi'});
}
class CartItem{ Produk p; int qty; CartItem(this.p,this.qty); }
class Usr{ String name; String role; Usr(this.name,this.role); }
class Transaksi{
  String items; int total; int bayar; String metode; DateTime waktu; String kategori;
  int totalQty; Map<String,int> qtyMap; Map<String,int> omsetMap; Map<String,String> katMap; String kasir;
  Transaksi(this.items,this.total,this.bayar,this.metode,this.waktu,this.kategori,{this.totalQty=0,Map<String,int>? qm,Map<String,int>? om,Map<String,String>? km,this.kasir=''}) : qtyMap = qm ?? {}, omsetMap = om ?? {}, katMap = km ?? {};
}
class HomePage extends StatefulWidget{ @override State<HomePage> createState()=>_HomeState(); }
class _HomeState extends State<HomePage>{
  int nav=1;
  bool _loaded=false; bool _saving=false;
  @override void initState(){ super.initState(); _loadData(); }
  @override void setState(VoidCallback fn){ super.setState(fn); if(_loaded) _saveData(); }
  Map<String,dynamic> _toMap(){
    return {
      'storeName':storeName,'cabang':cabang,'strukFormat':strukFormat,'logoOn':logoOn,'logoBW':logoBW,'printerOn':printerOn,'templateStruk':templateStruk,'lebarStruk':lebarStruk,'currentRole':currentRole,'kasirAktif':kasirAktif,
      'targetHarian':targetHarian,'bonusHarianPersen':bonusHarianPersen,'bonusHarianNominal':bonusHarianNominal,'gajiPerPersonil':gajiPerPersonil,
      'shiftAktif':shiftAktif,'shiftMulai':shiftMulai?.toIso8601String(),'shiftPersonil':shiftPersonil,'omsetAwalShift':omsetAwalShift,'trxAwalShift':trxAwalShift,'pengAwalShift':pengAwalShift,'modeMonitor':modeMonitor,'modalAwal':modalAwal,'settleTerakhir':settleTerakhir,
      'akumulasiBulanan':akumulasiBulanan,
      'users':users.map((u)=>{'name':u.name,'role':u.role}).toList(),
      'produk':produk.map((p)=>{'kode':p.kode,'nama':p.nama,'kategori':p.kategori,'harga':p.harga,'stok':p.stok,'unlimited':p.unlimited,'satuan':p.satuan}).toList(),
      'riwayat':riwayat.map((x)=>{'items':x.items,'total':x.total,'bayar':x.bayar,'metode':x.metode,'waktu':x.waktu.toIso8601String(),'kategori':x.kategori,'totalQty':x.totalQty,'qtyMap':x.qtyMap,'omsetMap':x.omsetMap,'katMap':x.katMap,'kasir':x.kasir}).toList(),
      'pengeluaran':pengeluaranList.map((e)=>{'nama':e['nama'],'nominal':e['nominal'],'waktu':(e['waktu'] as DateTime).toIso8601String()}).toList(),
      'historySettle':historySettle.map((h)=>{'waktu':(h['waktu'] as DateTime).toIso8601String(),'omzet':h['omzet'],'settle':h['settle'],'personil':h['personil'],'bonusHarian':h['bonusHarian'],'omsetPerPersonil':h['omsetPerPersonil']??0,'insentifPerPersonil':h['insentifPerPersonil']??0,'modal':h['modal'],'gaji':h['gaji']}).toList(),
    };
  }
  bool _savePending=false;
  Future<void> _saveData() async{
    if(_saving){ _savePending=true; return; }
    _saving=true;
    do{ _savePending=false;
      try{ String data=jsonEncode(_toMap());
        final sp=await SharedPreferences.getInstance();
        await sp.setString('mazaya_db_v1', data); await sp.setString('mazaya_db_backup', data);
        final dir=await getApplicationDocumentsDirectory();
        await File('${dir.path}/mazaya_database.json').writeAsString(data, flush:true);
        _uploadCloud(data);
      }catch(_){}
    }while(_savePending);
    _saving=false;
  }
  bool modeMonitor=false; String cloudStatus='Cloud: belum tersambung'; String _deviceId=''; String _lastData=''; int _lastTs=0; bool _applyingRemote=false; bool _pendingCloud=false; Timer? _retryTimer;
  Future<void> _uploadCloud(String data) async{
    if(_applyingRemote || data==_lastData) return;
    _lastData=data; _lastTs=DateTime.now().millisecondsSinceEpoch;
    try{ if(Firebase.apps.isEmpty) await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform); await FirebaseFirestore.instance.collection('mazaya').doc('main').set({'data':data,'deviceId':_deviceId,'clientTs':_lastTs,'updatedAt':FieldValue.serverTimestamp(),'cabang':cabang});
      if(mounted && cloudStatus!='Cloud: ONLINE tersinkron') super.setState(()=>cloudStatus='Cloud: ONLINE tersinkron ${DateTime.now().toString().substring(11,19)}');
      _pendingCloud=false;
    }catch(e){ _pendingCloud=true; _lastData=''; if(mounted) super.setState(()=>cloudStatus='Cloud GAGAL: $e'); }
  }
  void _applyMap(Map<String,dynamic> m){
    super.setState((){
          storeName=m['storeName']??storeName; cabang=m['cabang']??cabang; strukFormat=m['strukFormat']??strukFormat;
          logoOn=m['logoOn']??logoOn; logoBW=m['logoBW']??logoBW; printerOn=m['printerOn']??printerOn;
          templateStruk=m['templateStruk']??templateStruk; lebarStruk=m['lebarStruk']??lebarStruk;
          currentRole=m['currentRole']??currentRole; kasirAktif=m['kasirAktif']??kasirAktif;
          targetHarian=m['targetHarian']??targetHarian; bonusHarianPersen=(m['bonusHarianPersen']??bonusHarianPersen).toDouble(); bonusHarianNominal=m['bonusHarianNominal']??0; gajiPerPersonil=m['gajiPerPersonil']??gajiPerPersonil;
          shiftAktif=m['shiftAktif']??false; shiftMulai=m['shiftMulai']!=null?DateTime.tryParse(m['shiftMulai']):null;
          shiftPersonil=List<String>.from(m['shiftPersonil']??[]); omsetAwalShift=m['omsetAwalShift']??0; trxAwalShift=m['trxAwalShift']??0; pengAwalShift=m['pengAwalShift']??0; modalAwal=m['modalAwal']??0; settleTerakhir=m['settleTerakhir']??settleTerakhir;
          akumulasiBulanan=Map<String,int>.from((m['akumulasiBulanan']??{}).map((k,v)=>MapEntry(k, v as int)));
          if(m['users']!=null) users=(m['users'] as List).map((u)=>Usr(u['name'],u['role'])).toList();
          if(m['produk']!=null) produk=(m['produk'] as List).map((p)=>Produk(kode:p['kode'],nama:p['nama'],kategori:p['kategori'],harga:p['harga'],stok:p['stok'],unlimited:p['unlimited']??false,satuan:p['satuan']??'Porsi')).toList();
          if(m['riwayat']!=null) riwayat=(m['riwayat'] as List).map((x)=>Transaksi(x['items'],x['total'],x['bayar'],x['metode'],DateTime.parse(x['waktu']),x['kategori'],totalQty:x['totalQty']??0,qm:Map<String,int>.from(x['qtyMap']??{}),om:Map<String,int>.from(x['omsetMap']??{}),km:Map<String,String>.from(x['katMap']??{}),kasir:x['kasir']??'')).toList();
          if(m['pengeluaran']!=null) pengeluaranList=(m['pengeluaran'] as List).map((e)=>{'nama':e['nama'],'nominal':e['nominal'],'waktu':DateTime.parse(e['waktu'])}).toList();
          if(m['historySettle']!=null) historySettle=(m['historySettle'] as List).map((h)=>{'waktu':DateTime.parse(h['waktu']),'omzet':h['omzet'],'settle':h['settle'],'personil':List<String>.from(h['personil']??[]),'bonusHarian':h['bonusHarian'],'omsetPerPersonil':h['omsetPerPersonil']??0,'insentifPerPersonil':h['insentifPerPersonil']??0,'modal':h['modal'],'gaji':h['gaji']}).toList();
    });
  }
  Future<void> _loadData() async{
    try{
      final sp=await SharedPreferences.getInstance();
      _deviceId=sp.getString('device_id')??''; if(_deviceId.isEmpty){ _deviceId=DateTime.now().microsecondsSinceEpoch.toString(); await sp.setString('device_id',_deviceId); }
      String? s=sp.getString('mazaya_db_v1');
      if(s==null || s.isEmpty) s=sp.getString('mazaya_db_backup');
      if(s==null || s.isEmpty){ try{ final dir=await getApplicationDocumentsDirectory(); final f=File('${dir.path}/mazaya_database.json'); if(await f.exists()) s=await f.readAsString(); }catch(_){} }
      if(s!=null && s.isNotEmpty){
        final m=jsonDecode(s) as Map<String,dynamic>;
        _applyMap(m);
      }
    }catch(_){}
    _loaded=true;
    _listenCloud();
  }

  void _listenCloud(){
    _retryTimer?.cancel();
    _retryTimer=Timer.periodic(Duration(seconds:15),(timer){ if(_pendingCloud) _saveData(); });
    _pendingCloud=true; _saveData();
    try{
      FirebaseFirestore.instance.collection('mazaya').doc('main').snapshots().listen((snap){
        try{
          if(!snap.exists) return;
          var d=snap.data() as Map<String,dynamic>;
          if(d['deviceId']==_deviceId) return;
          int ts=(d['clientTs']??0) as int;
          String data=d['data']??'';
          if(data.isEmpty || data==_lastData) return;
          _lastData=data; _lastTs=ts; _applyingRemote=true;
          _applyMap(jsonDecode(data) as Map<String,dynamic>);
          _applyingRemote=false;
          _saveData();
          if(mounted) super.setState(()=>cloudStatus='Cloud: ONLINE tersinkron ${DateTime.now().toString().substring(11,16)}');
        }catch(e){ _applyingRemote=false; }
      },onError:(e){ if(mounted) super.setState(()=>cloudStatus='Cloud: belum tersambung ($e)'); });
    }catch(_){}
  }
  String _reportText(){
    int total=riwayat.fold<int>(0,(a,e)=>a+e.total);
    int qty=riwayat.fold<int>(0,(a,e)=>a+e.totalQty);
    StringBuffer b=StringBuffer();
    b.writeln('*LAPORAN $storeName - $cabang*');
    b.writeln('Tanggal: ${DateTime.now().toString().substring(0,16)}');
    b.writeln('Filter: ${lapDari.toString().substring(0,10)} s/d ${lapSampai.toString().substring(0,10)} | Kategori: $lapKategori | Item: $lapItem');
    b.writeln('Total Omset: Rp$total');
    b.writeln('Total Qty: $qty pcs');
    b.writeln('Total Transaksi: ${riwayat.length}x');
    b.writeln('Pengeluaran: Rp$totalPeng');
    b.writeln('Omset Shift: Rp$omsetShift | Non Tunai: Rp$nonTunaiShift');
    b.writeln('Settle: Rp$settleHitung');
    b.writeln('');
    b.writeln('*Transaksi:*');
    for(var x in riwayat.take(50)){ b.writeln('- ${x.waktu.toString().substring(0,16)} | ${x.kasir} | ${x.metode} | Rp${x.total} | ${x.items.replaceAll('\n',', ')}'); }
    return b.toString();
  }
  Future<void> _kirimWA(String text) async{
    final uri=Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    try{ if(await canLaunchUrl(uri)){ await launchUrl(uri,mode:LaunchMode.externalApplication); return; } }catch(_){}
    await Share.share(text);
  }
  Future<void> _kirimDatabaseWA() async{
    try{
      final dir=await getTemporaryDirectory();
      final stamp=DateTime.now().toIso8601String().substring(0,10);
      final jf=File('${dir.path}/mazaya_database_$stamp.json');
      await jf.writeAsString(jsonEncode(_toMap()));
      StringBuffer csv=StringBuffer('waktu,kasir,metode,total,qty,items\n');
      for(var x in riwayat){ csv.writeln('${x.waktu},${x.kasir},${x.metode},${x.total},${x.totalQty},"${x.items.replaceAll('\n','; ')}"'); }
      final cf=File('${dir.path}/mazaya_laporan_$stamp.csv');
      await cf.writeAsString(csv.toString());
      await Share.shareXFiles([XFile(jf.path),XFile(cf.path)],text:_reportText());
    }catch(e){ await _kirimWA(_reportText()); }
  }

  Future<void> _bagikanLaporan() async{
    try{ await _saveData(); final dir=await getTemporaryDirectory(); final stamp=DateTime.now().toIso8601String().substring(0,10);
      final tf=File('${dir.path}/mazaya_laporan_$stamp.txt'); await tf.writeAsString(_reportText());
      StringBuffer csv=StringBuffer('waktu,kasir,metode,total,qty,items\n');
      for(var x in riwayat){ csv.writeln('${x.waktu},${x.kasir},${x.metode},${x.total},${x.totalQty},"${x.items.replaceAll('\n','; ')}"'); }
      final cf=File('${dir.path}/mazaya_laporan_$stamp.csv'); await cf.writeAsString(csv.toString());
      await Share.shareXFiles([XFile(tf.path),XFile(cf.path)],text:_reportText(),subject:'Laporan $storeName $stamp');
    }catch(e){ await Share.share(_reportText()); }
  }
  String storeName='Mazaya Kitchen'; String cabang='Surabaya'; String strukFormat='Jl. Raya Surabaya\nTerima kasih sudah mampir';
  File? logoFile; bool logoOn=true; bool logoBW=true; bool printerOn=true;
  String templateStruk='Klasik';
  String lebarStruk='58mm';
  String printerStatus='Belum tersambung';
  BlueThermalPrinter printer=BlueThermalPrinter.instance;
  List<BluetoothDevice> printers=[]; BluetoothDevice? selectedPrinter; bool printerConnected=false;
  List<Usr> users=[Usr('Erwin','Owner'),Usr('Kasir 1','Kasir')];
  String currentRole='Kasir';
  String kasirAktif='Kasir 1';
  String roleKasirAktif(){ var f=users.where((u)=>u.name==kasirAktif); return f.isEmpty?'Kasir':f.first.role; }
  String roleOf(String nama){ var f=users.where((u)=>u.name==nama); return f.isEmpty?'-':f.first.role; }
  List<Produk> produk=[
    Produk(kode:'CR001',nama:'Cireng Rujak',kategori:'Makanan',harga:5000,stok:50,satuan:'Porsi'),
    Produk(kode:'SB001',nama:'Seblak',kategori:'Makanan',harga:12000,stok:40,satuan:'Porsi'),
    Produk(kode:'DM001',nama:'Dimsum',kategori:'Makanan',harga:15000,stok:30,satuan:'Porsi'),
    Produk(kode:'ET001',nama:'Es Teh',kategori:'Minuman',harga:5000,stok:100,satuan:'Gelas'),
    Produk(kode:'EJ001',nama:'Es Jeruk',kategori:'Minuman',harga:7000,stok:80,satuan:'Gelas'),
    Produk(kode:'KR001',nama:'Kerupuk',kategori:'Makanan',harga:3000,stok:100,satuan:'Bungkus'),
  ];
  List<CartItem> cart=[]; List<Transaksi> riwayat=[]; List<Map<String,dynamic>> pengeluaranList=[];
  String kategoriFilter='Semua'; String metodeBayar='Tunai'; double diskon=0;
  TextEditingController bayarCtrl=TextEditingController();
  TextEditingController pengNamaCtrl=TextEditingController(); TextEditingController pengNominalCtrl=TextEditingController();
  bool shiftAktif=false; DateTime? shiftMulai; List<String> shiftPersonil=[]; int omsetAwalShift=0; int trxAwalShift=0; int pengAwalShift=0; int modalAwal=0;
  TextEditingController modalCtrl=TextEditingController();
  int targetHarian=500000; double bonusHarianPersen=5; int bonusHarianNominal=0;
  int gajiPerPersonil=50000;
  Map<String,int> akumulasiBulanan={}; List<Map<String,dynamic>> historySettle=[]; String settleTerakhir='Belum ada settle hari ini';
  int get omsetShift=>riwayat.fold<int>(0,(a,e)=>a+e.total)-omsetAwalShift;
  int get omsetPerPersonil=>shiftPersonil.isEmpty?0:(omsetShift~/shiftPersonil.length);
  String kunciBulan(String nama,[DateTime? w]){ var d=w??DateTime.now(); return '${d.year}-${d.month.toString().padLeft(2,'0')}|$nama'; }
  int akumulasiBulanIni(String nama){ int v=akumulasiBulanan[kunciBulan(nama)]??0; v+=akumulasiBulanan[nama]??0; return v; }
  int omsetHariBerjalan(String nama)=>shiftPersonil.contains(nama)?omsetPerPersonil:0;
  int get nonTunaiShift=>riwayat.skip(trxAwalShift).where((t)=>t.metode!='Tunai').fold<int>(0,(a,e)=>a+e.total);
  int get totalPeng=>pengeluaranList.skip(pengAwalShift).fold<int>(0,(a,e)=>a+(e['nominal'] as int));
  DateTime lapDari=DateTime(DateTime.now().year,DateTime.now().month,1);
  DateTime lapSampai=DateTime.now();
  String lapKategori='Semua'; String lapItem='Semua';
  int get cartTotal=>cart.fold<int>(0,(s,e)=>s+e.qty*e.p.harga);
  int get totalSetelahDiskon=>(cartTotal*(1-diskon/100)).round();
  int get bonusPerPersonil{ bool t=omsetShift>=targetHarian; if(!t) return 0; if(bonusHarianNominal>0) return bonusHarianNominal; return (omsetShift*bonusHarianPersen/100).round(); }
  int get bonusHarianHitung=>bonusPerPersonil*shiftPersonil.length;
  int get totalGajiHitung=>gajiPerPersonil*shiftPersonil.length;
  int get settleHitung=>(modalAwal+omsetShift)-nonTunaiShift-totalPeng-totalGajiHitung-bonusHarianHitung;
  Future<void> pickLogo() async{ final XFile? x=await ImagePicker().pickImage(source:ImageSource.gallery); if(x!=null) setState(()=>logoFile=File(x.path)); }
  Future<void> scanPrinter() async{ try{ final list=await printer.getBondedDevices(); setState((){ printers=list; printerStatus=list.isEmpty?'Tidak ada printer ter-pair. Pair dulu di Setting Bluetooth HP.':'Ditemukan ${list.length} printer. Pilih lalu Sambung.'; }); }catch(e){ setState(()=>printerStatus='Gagal scan: $e'); } }
  Future<void> connectPrinter(BluetoothDevice d) async{ try{ await printer.connect(d); setState((){ selectedPrinter=d; printerConnected=true; printerStatus='Tersambung ke ${d.name}'; }); }catch(e){ setState(()=>printerStatus='Gagal sambung: $e'); } }
  void _onMetodeChanged(String? v){
    if(v==null) return;
    setState((){
      metodeBayar=v;
      if(metodeBayar!='Tunai'){ bayarCtrl.text=totalSetelahDiskon.toString(); }
    });
  }
  Future<void> printStruk(String isi,int total,{int bayar=0,String metode='Tunai'}) async{
    if(!printerOn) return;
    int sHeader = lebarStruk=='58mm' ? 1 : 2;
    int sBody = lebarStruk=='58mm' ? 0 : 1;
    try{
      bool? connected=await printer.isConnected;
      if(connected!=true){ setState(()=>printerStatus='Printer belum tersambung'); return; }
      printer.printNewLine();
      if(templateStruk=='Hemat Kertas'){
        printer.printCustom(storeName,sBody,1);
        printer.printCustom(isi,sBody,0);
        printer.printCustom('Total: Rp$total',sBody,0);
        printer.printCustom('Kasir: $kasirAktif (${roleKasirAktif()})',sBody,0);
        printer.paperCut();
        return;
      }
      if(logoOn && logoFile!=null){
        try{ printer.printImage(logoFile!.path); }catch(_){ printer.printCustom(storeName,sHeader,1); }
      } else {
        printer.printCustom(storeName,sHeader,1);
      }
      if(templateStruk=='Lengkap'){
        printer.printCustom(storeName,sHeader,1);
        printer.printCustom(cabang,sBody,1);
        printer.printCustom(DateTime.now().toString().substring(0,16),sBody,1);
        printer.printCustom('Kasir: $kasirAktif (${roleKasirAktif()})',sBody,0);
        printer.printCustom('Metode: $metode',sBody,0);
      } else {
        printer.printCustom(storeName,sHeader,1);
        printer.printCustom(cabang,sBody,1);
        printer.printCustom('Kasir: $kasirAktif (${roleKasirAktif()})',sBody,0);
      }
      printer.printNewLine();
      printer.printCustom(isi,sBody,0);
      printer.printCustom('Total: Rp$total',sBody,0);
      if(templateStruk=='Lengkap'){
        printer.printCustom('Bayar: Rp$bayar',sBody,0);
        printer.printCustom('Kembali: Rp${bayar-total}',sBody,0);
      }
      printer.printCustom(strukFormat,sBody,1);
      printer.printNewLine(); printer.printNewLine(); printer.paperCut();
    }catch(e){ setState(()=>printerStatus='Gagal print: $e'); }
  }
  void addToCart(Produk p){ setState((){ var f=cart.where((e)=>e.p==p); if(f.isEmpty) cart.add(CartItem(p,1)); else f.first.qty++; if(!p.unlimited && p.stok>0) p.stok--; if(metodeBayar!='Tunai'){ bayarCtrl.text=totalSetelahDiskon.toString(); } }); }
  void _changeQty(CartItem e,int delta){
    setState((){
      e.qty+=delta;
      if(e.qty<=0){ cart.remove(e); }
      if(metodeBayar!='Tunai'){ bayarCtrl.text=totalSetelahDiskon.toString(); }
    });
  }
  void checkout(){
    if(cart.isEmpty) return;
    String isi=cart.map((e)=>'${e.p.nama} ${e.qty}x${e.p.harga} Rp${e.qty*e.p.harga}').join('\n');
    String kat=cart.map((e)=>e.p.kategori).join(',');
    int totalSimpan=totalSetelahDiskon;
    int bayar = metodeBayar=='Tunai' ? (int.tryParse(bayarCtrl.text.replaceAll('.',''))??totalSimpan) : totalSimpan;
    Map<String,int> qm={}; Map<String,int> om={}; Map<String,String> km={}; int tq=0;
    for(var e in cart){ qm[e.p.nama]=(qm[e.p.nama]??0)+e.qty; om[e.p.nama]=(om[e.p.nama]??0)+e.qty*e.p.harga; km[e.p.nama]=e.p.kategori; tq+=e.qty; }
    String metodeSimpan=metodeBayar;
    String kasirSimpan='$kasirAktif (${roleKasirAktif()})';
    setState((){ riwayat.insert(0,Transaksi(isi,totalSimpan,bayar,metodeSimpan,DateTime.now(),kat,totalQty:tq,qm:qm,om:om,km:km,kasir:kasirSimpan)); cart.clear(); bayarCtrl.clear(); diskon=0; });
    printStruk(isi,totalSimpan,bayar:bayar,metode:metodeSimpan);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Transaksi berhasil & struk dikirim ke printer')));
  }
  void _addUser(){ String n=''; String r='Kasir'; showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Pengguna'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),DropdownButton<String>(value:r,items:['Owner','Manager','Kasir'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v){ if(v!=null) r=v; })]),actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>users.add(Usr(n,r))); Navigator.pop(context); },child:Text('Simpan'))])); }
  void _produkDialog({Produk? edit}){
    String kode=edit?.kode??''; String n=edit?.nama??''; String k=edit?.kategori??'Makanan'; String h=edit?.harga.toString()??''; String stk=edit?.stok.toString()??'0'; String satuan=edit?.satuan??'Porsi'; bool unl=edit?.unlimited??false;
    TextEditingController kodeC=TextEditingController(text:kode);
    TextEditingController namaC=TextEditingController(text:n);
    TextEditingController katC=TextEditingController(text:k);
    TextEditingController hargaC=TextEditingController(text:h);
    TextEditingController stokC=TextEditingController(text:stk);
    showDialog(context:context,builder:(_)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(
      title:Text(edit==null?'Tambah Menu':'Edit Menu: ${edit.nama}'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(decoration:InputDecoration(labelText:'Kode Produk (cth CR001)'),controller:kodeC,onChanged:(v)=>kode=v),
        TextField(decoration:InputDecoration(labelText:'Nama Menu'),controller:namaC,onChanged:(v)=>setD(()=>n=v)),
        SizedBox(height:8),
        TextField(decoration:InputDecoration(labelText:'Kategori - ketik bebas, cth: Makanan / Minuman / Gorengan',border:OutlineInputBorder()),controller:katC,onChanged:(v)=>setD(()=>k=v)),
        SizedBox(height:6),
        Wrap(spacing:6,runSpacing:4,children:['Makanan','Minuman','Snack','Gorengan','Lainnya'].map((c)=>ActionChip(label:Text(c),onPressed:(){ katC.text=c; setD(()=>k=c); })).toList()),
        SizedBox(height:8),
        DropdownButton<String>(value:satuan,isExpanded:true,items:['Porsi','Pcs','Gelas','Bungkus','Kg','Box'].map((e)=>DropdownMenuItem(value:e,child:Text('Satuan: $e'))).toList(),onChanged:(v)=>setD(()=>satuan=v!)),
        TextField(decoration:InputDecoration(labelText:'Harga Jual (Rp)'),keyboardType:TextInputType.number,controller:hargaC,onChanged:(v)=>h=v),
        TextField(decoration:InputDecoration(labelText:'Stok'),keyboardType:TextInputType.number,controller:stokC,onChanged:(v)=>stk=v),
        SwitchListTile(title:Text('Stok Unlimited'),value:unl,onChanged:(v)=>setD(()=>unl=v)),
        SizedBox(height:6), Text('Kategori terpilih: $k',style:TextStyle(fontWeight:FontWeight.bold)),
        Text('Inisial otomatis: ${inisial2(n.isEmpty?'--':n)}',style:TextStyle(fontWeight:FontWeight.bold)),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text('Batal')),ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState((){ String kodeFinal=kode.isEmpty?'P'+(produk.length+1).toString().padLeft(3,'0'):kode; if(edit==null){ produk.add(Produk(kode:kodeFinal,nama:n,kategori:k,harga:int.tryParse(h)??0,stok:int.tryParse(stk)??0,unlimited:unl,satuan:satuan)); } else { edit.kode=kodeFinal; edit.nama=n; edit.kategori=k; edit.harga=int.tryParse(h)??edit.harga; edit.satuan=satuan; edit.stok=int.tryParse(stk)??edit.stok; edit.unlimited=unl; } }); Navigator.pop(context); },child:Text('Simpan'))],
    )));
  }
  Future<void> _pickDate(bool dari) async{
    DateTime? d=await showDatePicker(context:context,initialDate:dari?lapDari:lapSampai,firstDate:DateTime(2024),lastDate:DateTime(2030));
    if(d!=null){ setState((){ if(dari){ lapDari=d; } else { lapSampai=d; } }); }
  }
  void _onPersonilChanged(bool? v, Usr u){
    setState((){
      if(v==true){ shiftPersonil.add(u.name); kasirAktif=u.name; } else { shiftPersonil.remove(u.name); }
    });
  }
  Widget logoPreviewBW({double w=90,double h=90}){
    if(logoFile==null) return CircleAvatar(radius:35,backgroundColor:Colors.orange,child:Text('MK',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)));
    if(logoBW){
      return Container(width:w,height:h,decoration:BoxDecoration(border:Border.all(color:Colors.black)),child:ColorFiltered(colorFilter:ColorFilter.matrix([0.2126,0.7152,0.0722,0,0,0.2126,0.7152,0.0722,0,0,0.2126,0.7152,0.0722,0,0,0,0,0,1,0]),child:Image.file(logoFile!,fit:BoxFit.cover)));
    }
    return Container(width:w,height:h,child:Image.file(logoFile!,fit:BoxFit.cover));
  }
  @override Widget build(BuildContext context){
    return Scaffold(body:Row(children:[
      Container(width:210,color:Color(0xFFB71C1C),child:Column(children:[
        SizedBox(height:28),
        logoFile!=null?ClipOval(child:Image.file(logoFile!,width:70,height:70,fit:BoxFit.cover)):CircleAvatar(radius:35,backgroundColor:Colors.white,child:Text('MK',style:TextStyle(color:Color(0xFFB71C1C),fontWeight:FontWeight.w900,fontSize:22))),
        SizedBox(height:8), Text(storeName,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:17)), Text(cabang,style:TextStyle(color:Colors.white70,fontSize:12)), SizedBox(height:6),
        Container(padding:EdgeInsets.symmetric(horizontal:10,vertical:4),decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(20)),child:Text('Role: $currentRole',style:TextStyle(color:Colors.white,fontSize:12))),
        SizedBox(height:16),
        Expanded(child:ListView(children:[sideBtn(0,'Dashboard',Icons.dashboard),sideBtn(1,'Kasir',Icons.point_of_sale),sideBtn(2,'Produk & Stok',Icons.inventory_2),sideBtn(3,'Pengeluaran',Icons.money_off),sideBtn(4,'Settle Shift',Icons.calculate),sideBtn(5,'Riwayat',Icons.history),sideBtn(6,'Laporan',Icons.bar_chart),sideBtn(7,'Pengguna',Icons.people),sideBtn(8,'Pengaturan',Icons.settings),sideBtn(9,'Target & Bonus Owner',Icons.emoji_events),sideBtn(10,'Sinkron Online',Icons.sync),sideBtn(11,'Omset Personil',Icons.person)])),
        Padding(padding:EdgeInsets.all(12),child:Text('Mazaya Kitchen POS v8.3 - Omset Personil',style:TextStyle(color:Colors.white54,fontSize:11))),
      ])),
      Expanded(child:Container(color:Color(0xFFF5F5F5),child: nav==0?dashboardPage():nav==1?kasirPage():nav==2?produkPage():nav==3?pengeluaranPage():nav==4?settlePage():nav==5?riwayatPage():nav==6?laporanPage():nav==7?penggunaPage():nav==8?pengaturanPage():nav==10?sinkronPage():nav==11?personilPage():ownerPage())),
    ]));
  }
  Widget sideBtn(int i,String label,IconData icon){ bool aktif=nav==i; return Padding(padding:EdgeInsets.symmetric(horizontal:10,vertical:3),child:ListTile(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),tileColor:aktif?Colors.white:Colors.transparent,leading:Icon(icon,color:aktif?Color(0xFFB71C1C):Colors.white),title:Text(label,style:TextStyle(color:aktif?Color(0xFFB71C1C):Colors.white,fontWeight:FontWeight.bold)),onTap:()=>setState(()=>nav=i))); }
  Widget dashboardPage(){
    int hariIni=riwayat.where((t)=>t.waktu.day==DateTime.now().day).fold<int>(0,(s,e)=>s+e.total);
    int qtyHariIni=riwayat.where((t)=>t.waktu.day==DateTime.now().day).fold<int>(0,(s,e)=>s+e.totalQty);
    return Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Text('Dashboard',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),DropdownButton<String>(value:currentRole,items:['Owner','Manager','Kasir'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>currentRole=v!))]),
      SizedBox(height:14),
      Row(children:[infoCard('Omzet Hari Ini','Rp$hariIni',Colors.green),SizedBox(width:12),infoCard('Qty Terjual Hari Ini','$qtyHariIni pcs',Colors.purple),SizedBox(width:12),infoCard('Total Transaksi','${riwayat.length}x',Colors.blue),SizedBox(width:12),infoCard('Shift',shiftAktif?'Berjalan':'Belum Mulai',shiftAktif?Colors.green:Colors.red),SizedBox(width:12),infoCard('Total Produk','${produk.length} item',Colors.orange)]),
      SizedBox(height:16), Text('Produk / Stok',style:TextStyle(fontWeight:FontWeight.bold)),
      Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(leading:CircleAvatar(child:Text(inisial2(p.nama))),title:Text(p.nama),subtitle:Text('${p.kode} - ${p.kategori} - ${p.satuan} - Stok: ${p.unlimited?'Unlimited':p.stok}'),trailing:Text('Rp${p.harga}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
    ]));
  }
  Widget infoCard(String l,String v,Color c)=>Expanded(child:Card(child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(l,style:TextStyle(color:Colors.grey,fontSize:12)),SizedBox(height:6),Text(v,style:TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:c))]))));
  Widget kasirPage(){
    List<String> kats=['Semua','Makanan','Minuman','Snack','Lainnya'];
    List<Produk> tampil=kategoriFilter=='Semua'?produk:produk.where((p)=>p.kategori==kategoriFilter).toList();
    Widget kiri = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:kats.map((k)=>Padding(padding:EdgeInsets.only(right:8),child:ChoiceChip(label:Text(k),selected:kategoriFilter==k,onSelected:(_)=>setState(()=>kategoriFilter=k)))).toList())),
        SizedBox(height:12),
        Expanded(child:GridView.count(crossAxisCount:3,crossAxisSpacing:10,mainAxisSpacing:10,children:tampil.map((p)=>InkWell(onTap:()=>addToCart(p),child:Card(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[CircleAvatar(radius:24,backgroundColor:Colors.red.shade100,child:Text(inisial2(p.nama),style:TextStyle(fontWeight:FontWeight.w900))),SizedBox(height:8),Text(p.nama,textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold)),Text('${p.kode} - ${p.satuan}'),Text('Rp${p.harga}'),Text('Stok: ${p.unlimited?'x':p.stok}',style:TextStyle(color:Colors.grey,fontSize:12))])))).toList())),
      ],
    );
    return Padding(
      padding: EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: kiri),
          SizedBox(width: 12),
          Container(width: 320, child: keranjangWidget()),
        ],
      ),
    );
  }
  Widget keranjangWidget(){
    int bayar = metodeBayar=='Tunai' ? (int.tryParse(bayarCtrl.text.replaceAll('.',''))??0) : totalSetelahDiskon;
    int kembali=bayar-totalSetelahDiskon;
    List<Widget> isiKeranjang = [];
    if(cart.isEmpty){
      isiKeranjang.add(Center(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.shopping_cart_outlined,size:40,color:Colors.grey),Text('Keranjang kosong')])));
    } else {
      for(var e in cart){
        isiKeranjang.add(Card(child:Padding(padding:EdgeInsets.all(8),child:Row(children:[CircleAvatar(radius:18,backgroundColor:Colors.red.shade100,child:Text(inisial2(e.p.nama),style:TextStyle(fontSize:11,fontWeight:FontWeight.bold))),SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(e.p.nama,style:TextStyle(fontWeight:FontWeight.bold)),Text('${e.qty} x Rp${e.p.harga} = Rp${e.qty*e.p.harga}',style:TextStyle(fontSize:12))])),IconButton(icon:Icon(Icons.remove_circle_outline),onPressed:()=>_changeQty(e,-1)),Text('${e.qty}',style:TextStyle(fontWeight:FontWeight.bold)),IconButton(icon:Icon(Icons.add_circle_outline),onPressed:()=>_changeQty(e,1)),IconButton(icon:Icon(Icons.delete_outline,color:Colors.red),onPressed:()=>setState(()=>cart.remove(e)))]))));
      }
    }
    List<Widget> tombolPecahan = [];
    for(var n in [5000,10000,20000,50000,100000]){
      tombolPecahan.add(ElevatedButton(onPressed:()=>setState(()=>bayarCtrl.text=n.toString()),child:Text('Rp$n'),style:ElevatedButton.styleFrom(backgroundColor:Colors.white,foregroundColor:Colors.black)));
    }
    tombolPecahan.add(ElevatedButton(onPressed:()=>setState(()=>bayarCtrl.text=totalSetelahDiskon.toString()),child:Text('UANG PAS'),style:ElevatedButton.styleFrom(backgroundColor:Colors.green,foregroundColor:Colors.white)));
    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              Text('Keranjang',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
              Text('Kasir: $kasirAktif (${roleKasirAktif()})',style:TextStyle(fontSize:12,color:Colors.grey)),
              Divider(),
              SizedBox(height:150,child:ListView(children: isiKeranjang)),
              if(cart.isNotEmpty) TextButton.icon(icon:Icon(Icons.delete_sweep),label:Text('Kosongkan'),onPressed:()=>setState(()=>cart.clear())),
              Divider(),
              Row(children:[Text('Diskon %'),SizedBox(width:8),Expanded(child:TextField(keyboardType:TextInputType.number,decoration:InputDecoration(hintText:'0',border:OutlineInputBorder()),onChanged:(v){ setState(()=>diskon=double.tryParse(v)??0); if(metodeBayar!='Tunai'){ bayarCtrl.text=totalSetelahDiskon.toString(); } }))]),
              SizedBox(height:8),
              Row(children:[Text('Metode:'),SizedBox(width:8),Expanded(child:DropdownButton<String>(value:metodeBayar,isExpanded:true,items:['Tunai','QRIS','Debit','Transfer','E-Wallet'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:_onMetodeChanged))]),
              SizedBox(height:10),
              if(metodeBayar=='Tunai') Container(width:double.infinity,padding:EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.orange.shade50,borderRadius:BorderRadius.circular(10),border:Border.all(color:Colors.orange.shade200)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('PECahan UANG - Klik untuk isi Bayar',style:TextStyle(fontWeight:FontWeight.w900,fontSize:13,color:Color(0xFFB71C1C))),SizedBox(height:8),Wrap(spacing:6,runSpacing:6,children:tombolPecahan)])),
              if(metodeBayar!='Tunai') Container(width:double.infinity,padding:EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.blue.shade50,borderRadius:BorderRadius.circular(10),border:Border.all(color:Colors.blue.shade200)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('NON TUNAI - $metodeBayar',style:TextStyle(fontWeight:FontWeight.w900,color:Colors.blue)),SizedBox(height:4),Text('Bayar otomatis UANG PAS: Rp$totalSetelahDiskon. Tidak ada kembalian. Tombol pecahan uang disembunyikan.',style:TextStyle(fontSize:12))])),
              SizedBox(height:10),
              if(metodeBayar=='Tunai') TextField(controller:bayarCtrl,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Bayar (Rp)',border:OutlineInputBorder()),onChanged:(_)=>setState((){})),
              if(metodeBayar!='Tunai') Container(width:double.infinity,padding:EdgeInsets.all(10),decoration:BoxDecoration(border:Border.all(color:Colors.grey)),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Bayar (otomatis)'),Text('Rp$totalSetelahDiskon',style:TextStyle(fontWeight:FontWeight.bold))])),
              SizedBox(height:6),
              Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Kembalian:'),Text(metodeBayar!='Tunai'?'Rp0 (Uang Pas)':(kembali<0?'Kurang Rp${-kembali}':'Rp$kembali'),style:TextStyle(fontWeight:FontWeight.bold,color:(metodeBayar!='Tunai'||kembali>=0)?Colors.green:Colors.red))]),
              SizedBox(height:8),
              Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total'),Text('Rp$totalSetelahDiskon',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16))]),
              SizedBox(height:10),
              SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:checkout,child:Text('BAYAR + PRINT'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
              SizedBox(height:20),
            ],
          ),
        ),
      ),
    );
  }
  Widget produkPage(){
    return Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Text('Produk & Stok',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.add),label:Text('Tambah Produk'),onPressed:()=>_produkDialog(),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
      SizedBox(height:12),
      Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(leading:CircleAvatar(child:Text(inisial2(p.nama))),title:Text(p.nama),subtitle:Text('${p.kode} - ${p.kategori} - Harga Jual Rp${p.harga} - Satuan: ${p.satuan}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[Text('Stok: ${p.unlimited?'x':p.stok}'),IconButton(icon:Icon(Icons.remove),onPressed:()=>setState(()=>p.stok>0?p.stok--:null)),IconButton(icon:Icon(Icons.add),onPressed:()=>setState(()=>p.stok++)),IconButton(icon:Icon(Icons.edit,color:Colors.blue),onPressed:()=>_produkDialog(edit:p)),IconButton(icon:Icon(Icons.delete,color:Colors.red),onPressed:()=>setState(()=>produk.remove(p)))])))).toList())),
    ]));
  }
  Widget pengeluaranPage(){
    return Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Pengeluaran',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)), SizedBox(height:12),
      Row(children:[Expanded(child:TextField(controller:pengNamaCtrl,decoration:InputDecoration(labelText:'Nama Pengeluaran'))),SizedBox(width:10),Expanded(child:TextField(controller:pengNominalCtrl,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Nominal Rp'))),SizedBox(width:10),ElevatedButton(onPressed:(){ if(pengNamaCtrl.text.isEmpty) return; setState(()=>pengeluaranList.add({'nama':pengNamaCtrl.text,'nominal':int.tryParse(pengNominalCtrl.text)??0,'waktu':DateTime.now()})); pengNamaCtrl.clear(); pengNominalCtrl.clear(); },child:Text('Tambah'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
      SizedBox(height:12), Expanded(child:ListView(children:pengeluaranList.map((e)=>Card(child:ListTile(title:Text(e['nama']),subtitle:Text(e['waktu'].toString()),trailing:Text('Rp${e['nominal']}',style:TextStyle(fontWeight:FontWeight.bold,color:Colors.red))))).toList())),
    ]));
  }
  Widget settlePage(){
    int omzet=omsetShift; int peng=totalPeng;
    bool tembus=omzet>=targetHarian;
    int bonusHarian=bonusHarianHitung;
    int totalGaji=totalGajiHitung;
    int settle=settleHitung;
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Mulai Shift & Settle Shift',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)), SizedBox(height:8),
      Text('Status: ${shiftAktif?'SHIFT BERJALAN sejak ${shiftMulai.toString().substring(0,16)}':'BELUM MULAI'}',style:TextStyle(fontWeight:FontWeight.bold,color:shiftAktif?Colors.green:Colors.red)),
      Text('Kasir aktif untuk struk: $kasirAktif (${roleKasirAktif()}) - ganti di Pengaturan',style:TextStyle(fontSize:12,color:Colors.grey)),
      SizedBox(height:12),
      if(!shiftAktif) Card(child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('1. Isi Nama Personil Shift - Nama + Jabatan / Role',style:TextStyle(fontWeight:FontWeight.bold)),
        ...users.map((u)=>CheckboxListTile(title:Text(u.name,style:TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('Jabatan: ${u.role}'),secondary:CircleAvatar(child:Text(inisial2(u.name))),value:shiftPersonil.contains(u.name),onChanged:(v)=>_onPersonilChanged(v,u))).toList(),
        SizedBox(height:8), Text('2. Modal Awal Shift (Rp)',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(controller:modalCtrl,keyboardType:TextInputType.number,decoration:InputDecoration(prefixText:'Rp ',border:OutlineInputBorder(),hintText:'cth 200000'),onChanged:(v)=>modalAwal=int.tryParse(v)??0),
        SizedBox(height:12),
        Row(children:[Expanded(child:TextField(keyboardType:TextInputType.number,controller:TextEditingController(text:gajiPerPersonil.toString()),decoration:InputDecoration(labelText:'Gaji per Personil (Rp)',prefixText:'Rp ',border:OutlineInputBorder()),onChanged:(v)=>setState(()=>gajiPerPersonil=int.tryParse(v)??gajiPerPersonil))),SizedBox(width:8),Container(padding:EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.orange.shade50,borderRadius:BorderRadius.circular(8)),child:Text('Total Gaji: Rp${gajiPerPersonil} x ${shiftPersonil.length} = Rp$totalGaji',style:TextStyle(fontWeight:FontWeight.bold)))]),
        Text('Gaji bisa diubah di sini atau di menu Target & Bonus Owner. Jika personil 2, total gaji otomatis x2.',style:TextStyle(fontSize:12,color:Colors.grey)),
        SizedBox(height:12),
        SizedBox(width:double.infinity,height:48,child:ElevatedButton.icon(icon:Icon(Icons.play_arrow),label:Text('MULAI SHIFT'),onPressed:shiftPersonil.isEmpty?null:(){ setState((){ shiftAktif=true; shiftMulai=DateTime.now(); omsetAwalShift=riwayat.fold<int>(0,(a,e)=>a+e.total); trxAwalShift=riwayat.length; pengAwalShift=pengeluaranList.length; modalAwal=int.tryParse(modalCtrl.text)??0; }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift dimulai. Personil: ${shiftPersonil.join(', ')} Modal Rp$modalAwal'))); },style:ElevatedButton.styleFrom(backgroundColor:Colors.green,foregroundColor:Colors.white))),
      ]))),
      if(shiftAktif) Card(color:Colors.green.shade50,child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Personil: ${shiftPersonil.map((n)=>'$n (${roleOf(n)})').join(', ')}'),Text('Kasir struk: $kasirAktif (${roleKasirAktif()})'),Text('Modal Awal: Rp$modalAwal'),Text('Gaji per Personil: Rp$gajiPerPersonil x ${shiftPersonil.length} = Rp$totalGaji'),Text('Target Harian: Rp$targetHarian'),SizedBox(height:6),LinearProgressIndicator(value:(omzet/targetHarian).clamp(0,1)),Text(tembus?'TARGET TEMBUS! Bonus harian aktif (dikurangi di settle)':'Progress: Rp$omzet / Rp$targetHarian')]))),
      SizedBox(height:12),
      Card(child:Padding(padding:EdgeInsets.all(16),child:Column(children:[
        Text('RUMUS SETTLE BARU',style:TextStyle(fontWeight:FontWeight.w900)),
        Text('Modal + Omset Shift - Non Tunai - Pengeluaran - Gaji per Personil - Bonus Harian (jika tembus)',style:TextStyle(fontWeight:FontWeight.bold,fontSize:12),textAlign:TextAlign.center),
        Divider(),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Modal Awal'),Text('+ Rp$modalAwal')]),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Omset Shift'),Text('+ Rp$omzet')]),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Non Tunai (QRIS/Debit/Transfer/E-Wallet)'),Text('- Rp$nonTunaiShift')]),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Pengeluaran'),Text('- Rp$peng')]),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Gaji: Rp$gajiPerPersonil x ${shiftPersonil.length} personil'),Text('- Rp$totalGaji')]),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Insentif Harian Rp$bonusPerPersonil x ${shiftPersonil.length} personil'),Text('- Rp$bonusHarian')]),
        Divider(),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('SETEL / UANG DI LACI',style:TextStyle(fontWeight:FontWeight.w900)),Text('Rp$settle',style:TextStyle(fontWeight:FontWeight.w900,fontSize:20,color:Colors.green))]),
        Text('Hitung: ($modalAwal + $omzet) - $nonTunaiShift - $peng - $totalGaji - $bonusHarian = Rp$settle',style:TextStyle(fontSize:12,color:Colors.grey)),
        SizedBox(height:10), Divider(),
        Text('Per Personil: Omset Shift dibagi jumlah personil',style:TextStyle(fontWeight:FontWeight.bold)),
        ...shiftPersonil.map((nama)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('$nama (${roleOf(nama)})'),Text('Hari ini Rp$omsetPerPersonil | Bulan ini Rp${akumulasiBulanIni(nama)+omsetPerPersonil} | Gaji Rp$gajiPerPersonil')])).toList(),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Insentif Harian: Rp$bonusPerPersonil x ${shiftPersonil.length} personil'),Text(tembus?'Rp$bonusHarian':'Rp0 - belum tembus')]),
      ]))),
      SizedBox(height:12), Text(settleTerakhir,style:TextStyle(color:Colors.grey,fontSize:12)), SizedBox(height:8),
      SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:!shiftAktif?null:(){ for(var nama in shiftPersonil){ akumulasiBulanan[kunciBulan(nama)]=(akumulasiBulanan[kunciBulan(nama)]??0)+omsetPerPersonil; } historySettle.add({'waktu':DateTime.now(),'omzet':omzet,'settle':settle,'personil':List<String>.from(shiftPersonil),'bonusHarian':bonusHarian,'omsetPerPersonil':omsetPerPersonil,'insentifPerPersonil':bonusPerPersonil,'modal':modalAwal,'gaji':totalGaji}); setState((){ settleTerakhir='Settle terakhir: Rp$settle | Modal Rp$modalAwal | Personil: ${shiftPersonil.join(', ')} | Gaji Rp$totalGaji | Bonus Rp$bonusHarian'; shiftAktif=false; shiftPersonil=[]; modalAwal=0; modalCtrl.clear(); trxAwalShift=riwayat.length; pengAwalShift=pengeluaranList.length; omsetAwalShift=riwayat.fold<int>(0,(a,e)=>a+e.total); }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift ditutup. Settle Rp$settle'))); },child:Text('TUTUP SHIFT & SETTLE'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
    ]));
  }
  Widget riwayatPage(){
    return Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Riwayat Transaksi',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),SizedBox(height:12),Expanded(child:riwayat.isEmpty?Center(child:Text('Belum ada transaksi')):ListView(children:riwayat.map((t)=>Card(child:ListTile(title:Text(t.items),subtitle:Text('Kasir: ${t.kasir} - ${t.metode} - ${t.waktu} - Qty: ${t.totalQty} pcs'),trailing:Text('Rp${t.total}',style:TextStyle(fontWeight:FontWeight.bold))))).toList()))]));
  }

  Widget sinkronPage(){
    String hariIni=DateTime.now().toIso8601String().substring(0,10);
    var hariIniList=riwayat.where((x)=>x.waktu.toIso8601String().startsWith(hariIni)).toList();
    int omsetHari=hariIniList.fold<int>(0,(a,x)=>a+x.total);
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Sinkron Online Kasir - Owner',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
      SizedBox(height:6), Text(cloudStatus,style:TextStyle(color:Colors.green,fontWeight:FontWeight.bold,fontSize:16)),
      Text('Penjualan di HP kasir otomatis masuk ke HP owner, dan sebaliknya. Semua menu ikut sinkron: Dashboard, Riwayat, Laporan, Pengeluaran, Settle, Produk.',style:TextStyle(color:Colors.grey)),
      SizedBox(height:12),
      Wrap(spacing:10,runSpacing:10,children:[
        Card(color:Colors.green.shade50,child:Padding(padding:EdgeInsets.all(14),child:Text('Omset Hari Ini\nRp$omsetHari\n${hariIniList.length} transaksi',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)))),
        Card(color:Colors.blue.shade50,child:Padding(padding:EdgeInsets.all(14),child:Text('Total Transaksi\n${riwayat.length}x',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)))),
        Card(color:Colors.orange.shade50,child:Padding(padding:EdgeInsets.all(14),child:Text('Shift\n${shiftAktif?'BERJALAN':'belum mulai'}\n${shiftPersonil.join(', ')}',style:TextStyle(fontSize:16,fontWeight:FontWeight.w900)))),
      ]),
      SizedBox(height:12),
      SizedBox(width:double.infinity,height:50,child:ElevatedButton.icon(icon:Icon(Icons.cloud_upload),label:Text('KIRIM DATA KE CLOUD SEKARANG'),onPressed:()async{ _lastData=''; await _saveData(); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(cloudStatus))); },style:ElevatedButton.styleFrom(backgroundColor:Colors.green,foregroundColor:Colors.white))),
      Divider(), Text('Transaksi Terakhir',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
      if(riwayat.isEmpty) Text('Belum ada transaksi. Buat transaksi di HP kasir, di sini akan muncul sendiri.'),
      ...riwayat.reversed.take(10).map((x)=>ListTile(leading:Icon(Icons.receipt_long,color:Colors.green),title:Text('Rp${x.total} - ${x.metode} - ${x.kasir}',style:TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${x.waktu.toString().substring(0,16)}\n${x.items}'))).toList(),
    ]));
  }

  Widget personilPage(){
    var now=DateTime.now();
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Omset Personil - ${now.month}/${now.year}',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
      Text('Pencet nama untuk masuk sebagai personil itu. Role mengikuti nama. Omset harian = omset shift dibagi jumlah personil, diakumulasi per bulan.',style:TextStyle(color:Colors.grey)),
      SizedBox(height:12),
      ...users.map((u){
        int hariIni=omsetHariBerjalan(u.name);
        int bulanIni=akumulasiBulanIni(u.name)+hariIni;
        bool aktif=kasirAktif==u.name;
        return Card(color:aktif?Colors.green.shade50:null,child:ListTile(
          leading:CircleAvatar(child:Text(inisial2(u.name))),
          title:Text('${u.name} (${u.role})${aktif?' - SEDANG AKTIF':''}',style:TextStyle(fontWeight:FontWeight.w900)),
          subtitle:Text('Hari berjalan: Rp$hariIni\nAkumulasi bulan ini: Rp$bulanIni\nBonus bulanan 1%: Rp${(bulanIni*0.01).round()}'),
          trailing:Icon(Icons.login),
          onTap:()=>setState((){ kasirAktif=u.name; currentRole=u.role; }),
        ));
      }).toList(),
      Divider(), Text('Riwayat Harian per Personil',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
      if(historySettle.isEmpty) Text('Belum ada settle. Setelah tutup shift, omset harian tiap personil tercatat di sini.'),
      ...historySettle.reversed.map((h){
        var personil=List<String>.from(h['personil']??[]);
        int per=(h['omsetPerPersonil']??(personil.isEmpty?0:((h['omzet']??0)~/personil.length))) as int;
        return ListTile(leading:Icon(Icons.calendar_month,color:Colors.blue),
          title:Text('${h['waktu'].toString().substring(0,10)} - Omset shift Rp${h['omzet']}'),
          subtitle:Text(personil.map((n)=>'$n (${roleOf(n)}): Rp$per').join('\n')));
      }).toList(),
    ]));
  }
  Widget laporanPage(){
    DateTime lapSampaiFull=lapSampai.add(Duration(days:1));
    List<Transaksi> filt=riwayat.where((t)=>!t.waktu.isBefore(lapDari) && t.waktu.isBefore(lapSampaiFull)).toList();
    if(lapKategori!='Semua'){
      filt=filt.where((t)=>t.katMap.values.contains(lapKategori) || t.kategori.split(',').contains(lapKategori)).toList();
    }
    if(lapItem!='Semua'){
      filt=filt.where((t)=>t.qtyMap.containsKey(lapItem) || t.items.contains(lapItem)).toList();
    }
    int total=filt.fold<int>(0,(a,e)=>a+e.total);
    int totalQty=filt.fold<int>(0,(a,e)=>a+e.totalQty);
    Map<String,int> perKatOmset={}; Map<String,int> perKatQty={};
    Map<String,int> perItemOmset={}; Map<String,int> perItemQty={};
    for(var t in filt){
      if(t.qtyMap.isNotEmpty){
        t.qtyMap.forEach((nama,qty){
          int om=t.omsetMap[nama]??0;
          perItemQty[nama]=(perItemQty[nama]??0)+qty;
          perItemOmset[nama]=(perItemOmset[nama]??0)+om;
          String kat=t.katMap[nama]??'Lainnya';
          perKatQty[kat]=(perKatQty[kat]??0)+qty;
          perKatOmset[kat]=(perKatOmset[kat]??0)+om;
        });
      } else {
        String kat=t.kategori.split(',').first;
        perKatQty[kat]=(perKatQty[kat]??0)+t.totalQty;
        perKatOmset[kat]=(perKatOmset[kat]??0)+t.total;
      }
    }
    if(lapKategori!='Semua'){
      perItemOmset.removeWhere((k,v){ var p=produk.where((x)=>x.nama==k); if(p.isEmpty) return false; return p.first.kategori!=lapKategori; });
      perItemQty.removeWhere((k,v)=>!perItemOmset.containsKey(k));
    }
    int maxVal=perItemOmset.values.isEmpty?1:perItemOmset.values.reduce((a,b)=>a>b?a:b);
    List<String> katList=['Semua',...{for(var p in produk) p.kategori}];
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Laporan MTD / YTD / Tanggal',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
      SizedBox(height:6), Text('Filter aktif: ${lapDari.toString().substring(0,10)} s/d ${lapSampai.toString().substring(0,10)} | Kategori: $lapKategori | Item: $lapItem | Data: ${filt.length} transaksi',style:TextStyle(fontSize:12,color:Colors.blue,fontWeight:FontWeight.bold)),
      SizedBox(height:10),
      Wrap(spacing:8,children:[ElevatedButton(onPressed:(){ setState((){ lapDari=DateTime(DateTime.now().year,DateTime.now().month,1); lapSampai=DateTime.now(); }); },child:Text('MTD (Bulan Ini)'),style:ElevatedButton.styleFrom(backgroundColor:Colors.blue)),ElevatedButton(onPressed:(){ setState((){ lapDari=DateTime(DateTime.now().year,1,1); lapSampai=DateTime.now(); }); },child:Text('YTD (Tahun Ini)'),style:ElevatedButton.styleFrom(backgroundColor:Colors.green)),ElevatedButton(onPressed:(){ setState((){ lapDari=DateTime.now(); lapSampai=DateTime.now(); }); },child:Text('Hari Ini')),ElevatedButton(onPressed:(){ setState((){ lapKategori='Semua'; lapItem='Semua'; lapDari=DateTime(DateTime.now().year,DateTime.now().month,1); lapSampai=DateTime.now(); }); },child:Text('Reset Filter'))]),
      SizedBox(height:10),
      SizedBox(width:double.infinity,height:54,child:ElevatedButton.icon(icon:Icon(Icons.share),label:Text('BAGIKAN LAPORAN',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900)),onPressed:_bagikanLaporan,style:ElevatedButton.styleFrom(backgroundColor:Colors.deepOrange,foregroundColor:Colors.white))),
      SizedBox(height:8),
      Row(children:[Expanded(child:ElevatedButton.icon(icon:Icon(Icons.chat),label:Text('KIRIM LAPORAN KE WHATSAPP'),onPressed:()=>_kirimWA(_reportText()),style:ElevatedButton.styleFrom(backgroundColor:Colors.green,foregroundColor:Colors.white))),SizedBox(width:8),Expanded(child:ElevatedButton.icon(icon:Icon(Icons.folder_zip),label:Text('KIRIM DATABASE + CSV'),onPressed:_kirimDatabaseWA,style:ElevatedButton.styleFrom(backgroundColor:Colors.teal,foregroundColor:Colors.white)))]),
      Text('Tombol hijau: kirim teks laporan ke WhatsApp. Tombol database: kirim file JSON database + CSV laporan, pilih WhatsApp di menu share.',style:TextStyle(fontSize:12,color:Colors.grey)),
      SizedBox(height:10),
      Row(children:[Expanded(child:OutlinedButton.icon(icon:Icon(Icons.date_range),label:Text('Dari: ${lapDari.toString().substring(0,10)}'),onPressed:()=>_pickDate(true))),SizedBox(width:8),Expanded(child:OutlinedButton.icon(icon:Icon(Icons.date_range),label:Text('Sampai: ${lapSampai.toString().substring(0,10)}'),onPressed:()=>_pickDate(false)))]),
      SizedBox(height:10),
      Row(children:[Expanded(child:DropdownButton<String>(value:katList.contains(lapKategori)?lapKategori:'Semua',isExpanded:true,items:katList.map((e)=>DropdownMenuItem(value:e,child:Text('Kategori: $e'))).toList(),onChanged:(v){ if(v!=null) setState(()=>lapKategori=v); })),SizedBox(width:8),Expanded(child:DropdownButton<String>(value:lapItem,isExpanded:true,items:['Semua',...produk.map((p)=>p.nama)].map((e)=>DropdownMenuItem(value:e,child:Text('Item: $e'))).toList(),onChanged:(v){ if(v!=null) setState(()=>lapItem=v); }))]),
      SizedBox(height:12),
      Card(child:Padding(padding:EdgeInsets.all(16),child:Column(children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Penjualan Periode Ini',style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp$total',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18))]),SizedBox(height:6),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Quantity Terjual'),Text('$totalQty pcs',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16,color:Colors.purple))]),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Transaksi'),Text('${filt.length}x',style:TextStyle(fontWeight:FontWeight.bold))])]))),
      SizedBox(height:12), Text('KURVA PENJUALAN PER ITEM',style:TextStyle(fontWeight:FontWeight.bold)),
      SizedBox(height:6),
      Container(height:170,padding:EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(10)),child:perItemOmset.isEmpty?Center(child:Text('Belum ada data di periode / filter ini. Coba Reset Filter.')):Row(crossAxisAlignment:CrossAxisAlignment.end,children:perItemOmset.entries.map((e)=>Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[Text('Rp${e.value}',style:TextStyle(fontSize:9)),Text('${perItemQty[e.key]??0} pcs',style:TextStyle(fontSize:9,fontWeight:FontWeight.bold,color:Colors.purple)),SizedBox(height:4),Container(height:(e.value/maxVal*80).clamp(5,80),margin:EdgeInsets.symmetric(horizontal:4),color:Color(0xFFB71C1C)),Text(e.key,style:TextStyle(fontSize:9),overflow:TextOverflow.ellipsis)]))).toList())),
      SizedBox(height:12), Text('Per Kategori - Omset + Quantity',style:TextStyle(fontWeight:FontWeight.bold)),
      ...perKatOmset.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text('Qty: ${perKatQty[e.key]??0} pcs'),trailing:Text('Rp${e.value}',style:TextStyle(fontWeight:FontWeight.bold))))).toList(),
      SizedBox(height:8), Text('Per Item - Omset + Quantity',style:TextStyle(fontWeight:FontWeight.bold)),
      ...perItemOmset.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text('Qty: ${perItemQty[e.key]??0} pcs'),trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[Text('Rp${e.value}',style:TextStyle(fontWeight:FontWeight.bold)),Text('${perItemQty[e.key]??0} pcs',style:TextStyle(fontSize:12,color:Colors.purple))])))).toList(),
      SizedBox(height:8), Text('Per Metode Bayar',style:TextStyle(fontWeight:FontWeight.bold)),
      ...{'Tunai':0,'QRIS':0,'Debit':0,'Transfer':0,'E-Wallet':0}.entries.map((m){ int s=filt.where((t)=>t.metode==m.key).fold<int>(0,(a,e)=>a+e.total); int q=filt.where((t)=>t.metode==m.key).fold<int>(0,(a,e)=>a+e.totalQty); return Card(child:ListTile(title:Text(m.key),subtitle:Text('Qty: $q pcs'),trailing:Text('Rp$s'))); }).toList(),
      SizedBox(height:8), Text('Per Kasir',style:TextStyle(fontWeight:FontWeight.bold)),
      ...{for(var t in filt) t.kasir}.map((k){ int s=filt.where((t)=>t.kasir==k).fold<int>(0,(a,e)=>a+e.total); int q=filt.where((t)=>t.kasir==k).fold<int>(0,(a,e)=>a+e.totalQty); return Card(child:ListTile(title:Text(k.isEmpty?'Tanpa Kasir':k),subtitle:Text('Qty: $q pcs - Transaksi: ${filt.where((t)=>t.kasir==k).length}x'),trailing:Text('Rp$s',style:TextStyle(fontWeight:FontWeight.bold)))); }).toList(),
    ]));
  }
  Widget penggunaPage(){
    return Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Text('Pengguna',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.person_add),label:Text('Tambah'),onPressed:_addUser,style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),SizedBox(height:12),Expanded(child:ListView(children:users.map((u)=>Card(child:ListTile(leading:CircleAvatar(child:Text(inisial2(u.name))),title:Text(u.name),subtitle:Text('Jabatan: ${u.role}'),trailing:IconButton(icon:Icon(Icons.delete,color:Colors.red),onPressed:()=>setState(()=>users.remove(u)))))).toList()))]));
  }
  Widget pengaturanPage(){
    String descTemplate = templateStruk=='Klasik' ? 'Klasik: Logo + Nama + Isi + Total + Kasir' : templateStruk=='Lengkap' ? 'Lengkap: + Tanggal + Metode + Bayar + Kembalian' : 'Hemat Kertas: Nama + Isi + Total + Kasir saja, tanpa logo & tanpa baris kosong';
    double previewW = lebarStruk=='58mm' ? 220 : 300;
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Pengaturan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)), SizedBox(height:14),
      Text('Template Struk',style:TextStyle(fontWeight:FontWeight.bold)), SizedBox(height:6),
      DropdownButton<String>(value:templateStruk,isExpanded:true,items:['Klasik','Lengkap','Hemat Kertas'].map((e)=>DropdownMenuItem(value:e,child:Text('Template: $e'))).toList(),onChanged:(v)=>setState(()=>templateStruk=v!)),
      SizedBox(height:4), Text(descTemplate,style:TextStyle(fontSize:12,color:Colors.grey)),
      SizedBox(height:12),
      Wrap(spacing:8,children:['Klasik','Lengkap','Hemat Kertas'].map((t)=>ChoiceChip(label:Text(t),selected:templateStruk==t,onSelected:(_)=>setState(()=>templateStruk=t))).toList()),
      SizedBox(height:16),
      Text('Lebar Struk / Lebar Kertas Printer',style:TextStyle(fontWeight:FontWeight.bold)), SizedBox(height:6),
      DropdownButton<String>(value:lebarStruk,isExpanded:true,items:['58mm','80mm'].map((e)=>DropdownMenuItem(value:e,child:Text('Lebar Struk: $e'))).toList(),onChanged:(v){ if(v!=null) setState(()=>lebarStruk=v); }),
      SizedBox(height:4), Text(lebarStruk=='58mm'?'58mm = printer thermal kecil / portable (yang paling umum, kertas kecil). Huruf otomatis lebih kecil biar muat.':'80mm = printer kasir besar (kertas lebar). Huruf otomatis lebih besar, lebih lega.',style:TextStyle(fontSize:12,color:Colors.grey)),
      SizedBox(height:8),
      Wrap(spacing:8,children:['58mm','80mm'].map((t)=>ChoiceChip(label:Text(t),selected:lebarStruk==t,onSelected:(_)=>setState(()=>lebarStruk=t))).toList()),
      SizedBox(height:16),
      Text('Nama Kasir untuk Struk',style:TextStyle(fontWeight:FontWeight.bold)), SizedBox(height:6),
      DropdownButton<String>(value:users.any((u)=>u.name==kasirAktif)?kasirAktif:users.first.name,isExpanded:true,items:users.map((u)=>DropdownMenuItem(value:u.name,child:Text('${u.name} - Jabatan: ${u.role}'))).toList(),onChanged:(v)=>setState(()=>kasirAktif=v!)),
      Text('Kasir terpilih: $kasirAktif (${roleKasirAktif()}) - akan tercetak di struk & tercatat di Laporan Per Kasir',style:TextStyle(fontSize:12,color:Colors.grey)),
      SizedBox(height:16),
      Text('Logo Toko - Header Struk Hitam Putih',style:TextStyle(fontWeight:FontWeight.bold)), SizedBox(height:8),
      Row(children:[
        logoPreviewBW(w:90,h:90),
        SizedBox(width:12), Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[ElevatedButton.icon(icon:Icon(Icons.upload),label:Text('Pilih Logo PNG dari Galeri'),onPressed:pickLogo),SizedBox(height:6),Text('Preview di kiri adalah logo PNG asli yang di-upload, ditampilkan Hitam Putih seperti hasil cetak thermal.',style:TextStyle(color:Colors.grey,fontSize:12))])),
      ]),
      SizedBox(height:8), Text('Logo PNG dijadikan header struk, dicetak Hitam Putih (thermal printer hanya hitam putih). Template Hemat Kertas tidak mencetak logo agar hemat kertas.',style:TextStyle(color:Colors.grey,fontSize:12)),
      SizedBox(height:16), Text('Nama Toko',style:TextStyle(fontWeight:FontWeight.bold)), TextField(decoration:InputDecoration(hintText:storeName),onChanged:(v)=>setState(()=>storeName=v.isEmpty?storeName:v)),
      SizedBox(height:12), Text('Cabang',style:TextStyle(fontWeight:FontWeight.bold)), TextField(decoration:InputDecoration(hintText:cabang),onChanged:(v)=>setState(()=>cabang=v.isEmpty?cabang:v)),
      SwitchListTile(title:Text('Tampilkan Logo di Struk (Header)'),value:logoOn,onChanged:(v)=>setState(()=>logoOn=v)),
      SwitchListTile(title:Text('Logo Struk Hitam Putih'),value:logoBW,onChanged:(v)=>setState(()=>logoBW=v)),
      SwitchListTile(title:Text('Printer Bluetooth Aktif'),value:printerOn,onChanged:(v)=>setState(()=>printerOn=v)),
      Card(child:Padding(padding:EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Printer Bluetooth',style:TextStyle(fontWeight:FontWeight.bold)),Text(printerStatus,style:TextStyle(color:Colors.grey,fontSize:13)),SizedBox(height:8),Row(children:[ElevatedButton.icon(icon:Icon(Icons.bluetooth_searching),label:Text('Scan Printer'),onPressed:scanPrinter),SizedBox(width:8),ElevatedButton.icon(icon:Icon(Icons.print),label:Text('Test Print'),onPressed:()=>printStruk('TEST PRINT\nCireng rujak 2x5000 Rp10.000',10000,bayar:10000,metode:'Tunai'))]),SizedBox(height:8),...printers.map((d)=>ListTile(title:Text(d.name??'Printer'),subtitle:Text(d.address??''),trailing:ElevatedButton(child:Text(printerConnected && selectedPrinter==d?'Tersambung':'Sambung'),onPressed:()=>connectPrinter(d)))).toList()]))),
      SizedBox(height:12), Text('Format Struk',style:TextStyle(fontWeight:FontWeight.bold)), TextField(decoration:InputDecoration(hintText:strukFormat),onChanged:(v)=>setState(()=>strukFormat=v)),
      SizedBox(height:12),
      Text('Preview Struk - Template: $templateStruk - Lebar: $lebarStruk',style:TextStyle(fontWeight:FontWeight.bold)),
      Center(child:Container(width:previewW,child:Card(child:Padding(padding:EdgeInsets.all(12),child:Column(children:[
        if(templateStruk!='Hemat Kertas') logoPreviewBW(w:120,h:60),
        if(templateStruk!='Hemat Kertas') SizedBox(height:6),
        Text(storeName,style:TextStyle(fontWeight:FontWeight.bold)),
        Text(cabang),
        Text('Kasir: $kasirAktif (${roleKasirAktif()})',style:TextStyle(fontSize:12)),
        if(templateStruk=='Lengkap') Text('Tanggal: ${DateTime.now().toString().substring(0,16)} - Metode: Tunai',style:TextStyle(fontSize:12)),
        Divider(),
        Text('Cireng rujak 2x5000 Rp10.000'),
        Text('Total: Rp10.000',style:TextStyle(fontWeight:FontWeight.bold)),
        if(templateStruk=='Lengkap') Text('Bayar: Rp10.000 - Kembali: Rp0'),
        Text(strukFormat),
        Text('Terima kasih!'),
      ]))))),
      SizedBox(height:12), SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Pengaturan disimpan - Template: $templateStruk, Lebar: $lebarStruk, Kasir: $kasirAktif'))),child:Text('SIMPAN PENGATURAN'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
    ]));
  }
  Widget ownerPage(){
    return SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Target & Bonus - Menu Owner',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)), Text('Target & Gaji muncul di Settle Kasir.',style:TextStyle(color:Colors.grey)), SizedBox(height:14),
      Card(child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Target Harian Per Shift (Rp)',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(keyboardType:TextInputType.number,controller:TextEditingController(text:targetHarian.toString()),decoration:InputDecoration(prefixText:'Rp ',border:OutlineInputBorder()),onChanged:(v)=>setState(()=>targetHarian=int.tryParse(v)??targetHarian)),
        SizedBox(height:12), Text('Gaji Per Personil Per Shift (Rp)',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(keyboardType:TextInputType.number,controller:TextEditingController(text:gajiPerPersonil.toString()),decoration:InputDecoration(prefixText:'Rp ',border:OutlineInputBorder(),hintText:'cth 50000'),onChanged:(v)=>setState(()=>gajiPerPersonil=int.tryParse(v)??gajiPerPersonil)),
        Text('Jika personil 2, total gaji otomatis Rp${gajiPerPersonil} x 2 = Rp${gajiPerPersonil*2}. Jika personil 3, x3. Gaji ini dikurangi di Settle.',style:TextStyle(fontSize:12,color:Colors.grey)),
        SizedBox(height:12), Text('Bonus Harian Jika Tembus Target',style:TextStyle(fontWeight:FontWeight.bold)),
        Row(children:[Expanded(child:TextField(keyboardType:TextInputType.number,controller:TextEditingController(text:bonusHarianPersen.toString()),decoration:InputDecoration(labelText:'Bonus % dari omset',suffixText:'%'),onChanged:(v)=>setState(()=>bonusHarianPersen=double.tryParse(v)??bonusHarianPersen))),SizedBox(width:10),Expanded(child:TextField(keyboardType:TextInputType.number,controller:TextEditingController(text:bonusHarianNominal.toString()),decoration:InputDecoration(labelText:'Atau Nominal Tetap (Rp)',prefixText:'Rp '),onChanged:(v)=>setState(()=>bonusHarianNominal=int.tryParse(v)??0)))]),
        Text('Kalau Nominal diisi >0, maka nominal yang dipakai. Bonus ini dikurangi di Settle (sebagai biaya).',style:TextStyle(fontSize:12,color:Colors.grey)),
        SizedBox(height:12), Text('Bonus Bulanan Personil: 1% dari akumulasi omset per personil (otomatis)',style:TextStyle(fontWeight:FontWeight.bold)),
        ...akumulasiBulanan.entries.map((e)=>ListTile(title:Text(e.key),subtitle:Text('Akumulasi bulan ini: Rp${e.value}'),trailing:Text('Bonus: Rp${(e.value*0.01).round()}',style:TextStyle(fontWeight:FontWeight.bold,color:Colors.green)))).toList(),
      ]))),
      SizedBox(height:12),
      Card(child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Riwayat Settle',style:TextStyle(fontWeight:FontWeight.bold)),...historySettle.map((h)=>ListTile(title:Text('Omset Rp${h['omzet']} - Settle Rp${h['settle']}'),subtitle:Text('${h['waktu']} - Personil: ${(h['personil'] as List).join(', ')} - Gaji Rp${h['gaji']} - Bonus Rp${h['bonusHarian']} - Modal Rp${h['modal']}'))).toList()]))),
      SizedBox(height:12), SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Target & Bonus disimpan: Target Rp$targetHarian, Gaji Rp$gajiPerPersonil / personil'))),child:Text('SIMPAN TARGET & BONUS'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
    ]));
  }
}
