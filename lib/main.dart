import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';

void main(){ runApp(MazayaApp()); }

class MazayaApp extends StatelessWidget{
  @override Widget build(BuildContext context){
    return MaterialApp(
      debugShowCheckedModeBanner:false,
      title:'Mazaya Kitchen POS',
      theme:ThemeData(primarySwatch:Colors.red, useMaterial3:false),
      home:HomePage(),
    );
  }
}

class Produk{
  String nama; String kategori; int harga; int stok; bool unlimited;
  Produk(this.nama,this.kategori,this.harga,this.stok,{this.unlimited=false});
}
class CartItem{ Produk p; int qty; CartItem(this.p,this.qty); }
class Usr{ String name; String role; Usr(this.name,this.role); }
class Transaksi{ String items; int total; int bayar; String metode; DateTime waktu; Transaksi(this.items,this.total,this.bayar,this.metode,this.waktu); }

class HomePage extends StatefulWidget{
  @override State<HomePage> createState()=>_HomeState();
}

class _HomeState extends State<HomePage>{
  int nav=1;
  String storeName='Mazaya Kitchen';
  String cabang='Surabaya';
  String strukFormat='Jl. Raya Surabaya\nTerima kasih sudah mampir';
  File? logoFile;
  bool logoOn=true;
  bool printerOn=true;
  String printerStatus='Belum tersambung';
  BlueThermalPrinter printer=BlueThermalPrinter.instance;
  List<BluetoothDevice> printers=[];
  BluetoothDevice? selectedPrinter;
  bool printerConnected=false;
  List<Usr> users=[Usr('Erwin','Owner'),Usr('Kasir 1','Kasir')];
  String currentRole='Kasir';
  List<Produk> produk=[
    Produk('Cireng Rujak','Makanan',5000,50),
    Produk('Seblak','Makanan',12000,40),
    Produk('Dimsum','Makanan',15000,30),
    Produk('Es Teh','Minuman',5000,100),
    Produk('Es Jeruk','Minuman',7000,80),
    Produk('Kerupuk','Makanan',3000,100),
  ];
  List<CartItem> cart=[];
  List<Transaksi> riwayat=[];
  List<Map<String,dynamic>> pengeluaranList=[];
  String kategoriFilter='Semua';
  String metodeBayar='Tunai';
  double diskon=0;
  TextEditingController bayarCtrl=TextEditingController();
  TextEditingController pengNamaCtrl=TextEditingController();
  TextEditingController pengNominalCtrl=TextEditingController();

  int get cartTotal=>cart.fold<int>(0,(s,e)=>s+e.p.qty*e.p.harga);
  int get totalSetelahDiskon=>(cartTotal*(1-diskon/100)).round();

  Future<void> pickLogo() async{
    final XFile? x=await ImagePicker().pickImage(source:ImageSource.gallery);
    if(x!=null) setState(()=>logoFile=File(x.path));
  }
  Future<void> scanPrinter() async{
    try{
      final list=await printer.getBondedDevices();
      setState((){
        printers=list;
        printerStatus=list.isEmpty?'Tidak ada printer ter-pair. Pair dulu di Setting Bluetooth HP.':'Ditemukan ${list.length} printer. Pilih lalu Sambung.';
      });
    }catch(e){ setState(()=>printerStatus='Gagal scan: $e'); }
  }
  Future<void> connectPrinter(BluetoothDevice d) async{
    try{
      await printer.connect(d);
      setState((){
        selectedPrinter=d; printerConnected=true;
        printerStatus='Tersambung ke ${d.name}';
      });
    }catch(e){ setState(()=>printerStatus='Gagal sambung: $e'); }
  }
  Future<void> printStruk(String isi,int total) async{
    if(!printerOn) return;
    try{
      bool? connected=await printer.isConnected;
      if(connected!=true){ setState(()=>printerStatus='Printer belum tersambung'); return; }
      printer.printNewLine();
      printer.printCustom(storeName,2,1);
      printer.printCustom(cabang,1,1);
      printer.printNewLine();
      printer.printCustom(isi,1,0);
      printer.printCustom('Total: Rp$total',1,0);
      printer.printCustom(strukFormat,1,1);
      printer.printNewLine(); printer.printNewLine();
      printer.paperCut();
    }catch(e){ setState(()=>printerStatus='Gagal print: $e'); }
  }
  void addToCart(Produk p){
    setState((){
      var f=cart.where((e)=>e.p==p);
      if(f.isEmpty) cart.add(CartItem(p,1));
      else f.first.qty++;
      if(!p.unlimited && p.stok>0) p.stok--;
    });
  }
  void checkout(){
    if(cart.isEmpty) return;
    String isi=cart.map((e)=>'${e.p.nama} ${e.qty}x${e.p.harga} Rp${e.qty*e.p.harga}').join('\n');
    int bayar=int.tryParse(bayarCtrl.text.replaceAll('.',''))??totalSetelahDiskon;
    setState((){
      riwayat.insert(0,Transaksi(isi,totalSetelahDiskon,bayar,metodeBayar,DateTime.now()));
      cart.clear(); bayarCtrl.clear(); diskon=0;
    });
    printStruk(isi,totalSetelahDiskon);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Transaksi berhasil & struk dikirim ke printer')));
  }
  void _addUser(){
    String n=''; String r='Kasir';
    showDialog(context:context,builder:(_)=>AlertDialog(
      title:Text('Tambah Pengguna'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),
        DropdownButton<String>(value:r,items:['Owner','Manager','Kasir'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v){ if(v!=null) r=v; }),
      ]),
      actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>users.add(Usr(n,r))); Navigator.pop(context); },child:Text('Simpan'))],
    ));
  }
  @override Widget build(BuildContext context){
    return Scaffold(
      body:Row(children:[
        Container(
          width:210,
          color:Color(0xFFB71C1C),
          child:Column(children:[
            SizedBox(height:28),
            logoFile!=null
              ? ClipOval(child:Image.file(logoFile!,width:70,height:70,fit:BoxFit.cover))
              : CircleAvatar(radius:35,backgroundColor:Colors.white,child:Text('MK',style:TextStyle(color:Color(0xFFB71C1C),fontWeight:FontWeight.w900,fontSize:22))),
            SizedBox(height:8),
            Text(storeName,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:17)),
            Text(cabang,style:TextStyle(color:Colors.white70,fontSize:12)),
            SizedBox(height:6),
            Container(padding:EdgeInsets.symmetric(horizontal:10,vertical:4),decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(20)),child:Text('Role: $currentRole',style:TextStyle(color:Colors.white,fontSize:12))),
            SizedBox(height:16),
            Expanded(child:ListView(children:[
              sideBtn(0,'Dashboard',Icons.dashboard),
              sideBtn(1,'Kasir',Icons.point_of_sale),
              sideBtn(2,'Produk & Stok',Icons.inventory_2),
              sideBtn(3,'Pengeluaran',Icons.money_off),
              sideBtn(4,'Settle Shift',Icons.calculate),
              sideBtn(5,'Riwayat',Icons.history),
              sideBtn(6,'Laporan',Icons.bar_chart),
              sideBtn(7,'Pengguna',Icons.people),
              sideBtn(8,'Pengaturan',Icons.settings),
            ])),
            Padding(padding:EdgeInsets.all(12),child:Text('Mazaya Kitchen POS v5',style:TextStyle(color:Colors.white54,fontSize:11))),
          ]),
        ),
        Expanded(child:Container(
          color:Color(0xFFF5F5F5),
          child: nav==0?dashboardPage() : nav==1?kasirPage() : nav==2?produkPage() : nav==3?pengeluaranPage() : nav==4?settlePage() : nav==5?riwayatPage() : nav==6?laporanPage() : nav==7?penggunaPage() : pengaturanPage(),
        )),
      ]),
    );
  }
  Widget sideBtn(int i,String label,IconData icon){
    bool aktif=nav==i;
    return Padding(
      padding:EdgeInsets.symmetric(horizontal:10,vertical:3),
      child:ListTile(
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
        tileColor:aktif?Colors.white:Colors.transparent,
        leading:Icon(icon,color:aktif?Color(0xFFB71C1C):Colors.white),
        title:Text(label,style:TextStyle(color:aktif?Color(0xFFB71C1C):Colors.white,fontWeight:FontWeight.bold)),
        onTap:()=>setState(()=>nav=i),
      ),
    );
  }
  Widget dashboardPage(){
    int hariIni=riwayat.where((t)=>t.waktu.day==DateTime.now().day).fold<int>(0,(s,e)=>s+e.total);
    int totalPeng=pengeluaranList.fold<int>(0,(s,e)=>s+(e['nominal'] as int));
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Text('Dashboard',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),DropdownButton<String>(value:currentRole,items:['Owner','Manager','Kasir'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>currentRole=v!))]),
        SizedBox(height:14),
        Row(children:[
          infoCard('Omzet Hari Ini','Rp$hariIni',Colors.green),
          SizedBox(width:12),
          infoCard('Total Transaksi','${riwayat.length}x',Colors.blue),
          SizedBox(width:12),
          infoCard('Pengeluaran','Rp$totalPeng',Colors.red),
          SizedBox(width:12),
          infoCard('Total Produk','${produk.length} item',Colors.orange),
        ]),
        SizedBox(height:16),
        Text('Produk / Stok',style:TextStyle(fontWeight:FontWeight.bold)),
        Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(title:Text(p.nama),subtitle:Text('${p.kategori} - Stok: ${p.unlimited?'Unlimited':p.stok}'),trailing:Text('Rp${p.harga}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
      ]),
    );
  }
  Widget infoCard(String label,String val,Color c){
    return Expanded(child:Card(child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:TextStyle(color:Colors.grey,fontSize:12)),SizedBox(height:6),Text(val,style:TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:c))]))));
  }
  Widget kasirPage(){
    List<String> kats=['Semua','Makanan','Minuman'];
    List<Produk> tampil=kategoriFilter=='Semua'?produk:produk.where((p)=>p.kategori==kategoriFilter).toList();
    return Padding(
      padding:EdgeInsets.all(14),
      child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(flex:2,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:kats.map((k)=>Padding(padding:EdgeInsets.only(right:8),child:ChoiceChip(label:Text(k),selected:kategoriFilter==k,onSelected:(_)=>setState(()=>kategoriFilter=k)))).toList()),
          SizedBox(height:12),
          Expanded(child:GridView.count(crossAxisCount:3,crossAxisSpacing:10,mainAxisSpacing:10,children:tampil.map((p)=>InkWell(onTap:()=>addToCart(p),child:Card(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[CircleAvatar(radius:22,backgroundColor:Colors.red.shade100,child:Text(p.nama[0],style:TextStyle(fontWeight:FontWeight.w900))),SizedBox(height:8),Text(p.nama,textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp${p.harga}'),Text('Stok: ${p.unlimited?'x':p.stok}',style:TextStyle(color:Colors.grey,fontSize:12))])))).toList())),
        ])),
        SizedBox(width:12),
        Expanded(flex:1,child:Card(child:Padding(padding:EdgeInsets.all(12),child:Column(children:[
          Text('Keranjang',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
          Divider(),
          Expanded(child:cart.isEmpty?Center(child:Text('Keranjang kosong')):ListView(children:cart.map((e)=>ListTile(title:Text(e.p.nama),subtitle:Text('${e.qty} x Rp${e.p.harga}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(icon:Icon(Icons.remove),onPressed:()=>setState(()=>e.qty>1?e.qty--:cart.remove(e))),Text('${e.qty}'),IconButton(icon:Icon(Icons.add),onPressed:()=>setState(()=>e.qty++))]))).toList())),
          Row(children:[Text('Diskon %'),SizedBox(width:8),Expanded(child:TextField(keyboardType:TextInputType.number,decoration:InputDecoration(hintText:'0'),onChanged:(v)=>setState(()=>diskon=double.tryParse(v)??0)))]),
          SizedBox(height:8),
          Row(children:[Text('Metode:'),SizedBox(width:8),Expanded(child:DropdownButton<String>(value:metodeBayar,isExpanded:true,items:['Tunai','QRIS','Debit','Transfer','E-Wallet'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>metodeBayar=v!)))]),
          TextField(controller:bayarCtrl,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Bayar (Rp)')),
          SizedBox(height:10),
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total'),Text('Rp$totalSetelahDiskon',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16))]),
          SizedBox(height:12),
          SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:checkout,child:Text('BAYAR + PRINT'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
        ])))),
      ]),
    );
  }
  Widget produkPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Text('Produk & Stok',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.add),label:Text('Tambah Produk'),onPressed:(){
          String n=''; String h='';
          showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Produk'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),TextField(decoration:InputDecoration(labelText:'Harga'),keyboardType:TextInputType.number,onChanged:(v)=>h=v)]),actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>produk.add(Produk(n,'Makanan',int.tryParse(h)??0,0))); Navigator.pop(context); },child:Text('Simpan'))]));
        },style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
        SizedBox(height:12),
        Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(
          leading:CircleAvatar(child:Text(p.nama[0])),
          title:Text(p.nama),subtitle:Text('${p.kategori} - Rp${p.harga}'),
          trailing:Row(mainAxisSize:MainAxisSize.min,children:[
            Text('Stok: ${p.unlimited?'x':p.stok}'),
            IconButton(icon:Icon(Icons.remove),onPressed:()=>setState(()=>p.stok>0?p.stok--:null)),
            IconButton(icon:Icon(Icons.add),onPressed:()=>setState(()=>p.stok++)),
            IconButton(icon:Icon(Icons.delete,color:Colors.red),onPressed:()=>setState(()=>produk.remove(p))),
          ]),
        ))).toList())),
      ]),
    );
  }
  Widget pengeluaranPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Pengeluaran',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Row(children:[
          Expanded(child:TextField(controller:pengNamaCtrl,decoration:InputDecoration(labelText:'Nama Pengeluaran'))),
          SizedBox(width:10),
          Expanded(child:TextField(controller:pengNominalCtrl,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Nominal Rp'))),
          SizedBox(width:10),
          ElevatedButton(onPressed:(){ if(pengNamaCtrl.text.isEmpty) return; setState(()=>pengeluaranList.add({'nama':pengNamaCtrl.text,'nominal':int.tryParse(pengNominalCtrl.text)??0,'waktu':DateTime.now()})); pengNamaCtrl.clear(); pengNominalCtrl.clear(); },child:Text('Tambah'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white)),
        ]),
        SizedBox(height:12),
        Expanded(child:ListView(children:pengeluaranList.map((e)=>Card(child:ListTile(title:Text(e['nama']),subtitle:Text(e['waktu'].toString()),trailing:Text('Rp${e['nominal']}',style:TextStyle(fontWeight:FontWeight.bold,color:Colors.red))))).toList())),
      ]),
    );
  }
  Widget settlePage(){
    int omzet=riwayat.fold<int>(0,(s,e)=>s+e.total);
    int peng=pengeluaranList.fold<int>(0,(s,e)=>s+(e['nominal'] as int));
    int bersih=omzet-peng;
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Settle Shift',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Card(child:Padding(padding:EdgeInsets.all(16),child:Column(children:[
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Omzet'),Text('Rp$omzet',style:TextStyle(fontWeight:FontWeight.bold))]),
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Pengeluaran'),Text('Rp$peng',style:TextStyle(color:Colors.red))]),
          Divider(),
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Setoran Bersih',style:TextStyle(fontWeight:FontWeight.w900)),Text('Rp$bersih',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:Colors.green))]),
        ]))),
        SizedBox(height:12),
        SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:(){ setState((){ riwayat.clear(); pengeluaranList.clear(); }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift ditutup, setoran Rp$bersih'))); },child:Text('TUTUP SHIFT & SETOR'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
      ]),
    );
  }
  Widget riwayatPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Riwayat Transaksi',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Expanded(child:riwayat.isEmpty?Center(child:Text('Belum ada transaksi')):ListView(children:riwayat.map((t)=>Card(child:ListTile(title:Text(t.items),subtitle:Text('${t.metode} - ${t.waktu}'),trailing:Text('Rp${t.total}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
      ]),
    );
  }
  Widget laporanPage(){
    Map<String,int> perMetode={};
    for(var t in riwayat){ perMetode[t.metode]=(perMetode[t.metode]??0)+t.total; }
    int total=riwayat.fold<int>(0,(s,e)=>s+e.total);
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Laporan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Card(child:Padding(padding:EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Penjualan',style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp$total',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18))]))),
        SizedBox(height:12),
        Text('Per Metode Bayar',style:TextStyle(fontWeight:FontWeight.bold)),
        Expanded(child:ListView(children:perMetode.entries.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('Rp${e.value}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
      ]),
    );
  }
  Widget penggunaPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Text('Pengguna',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.person_add),label:Text('Tambah'),onPressed:_addUser,style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
        SizedBox(height:12),
        Expanded(child:ListView(children:users.map((u)=>Card(child:ListTile(leading:CircleAvatar(child:Text(u.name.isNotEmpty?u.name[0]:'?')),title:Text(u.name),subtitle:Text(u.role),trailing:IconButton(icon:Icon(Icons.delete,color:Colors.red),onPressed:()=>setState(()=>users.remove(u)))))).toList())),
      ]),
    );
  }
  Widget pengaturanPage(){
    return SingleChildScrollView(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Pengaturan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:14),
        Text('Logo Toko',style:TextStyle(fontWeight:FontWeight.bold)),
        SizedBox(height:8),
        Row(children:[
          logoFile!=null ? ClipOval(child:Image.file(logoFile!,width:70,height:70,fit:BoxFit.cover)) : CircleAvatar(radius:35,backgroundColor:Colors.orange,child:Text('MK',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold))),
          SizedBox(width:12),
          ElevatedButton.icon(icon:Icon(Icons.upload),label:Text('Pilih Logo dari Galeri'),onPressed:pickLogo),
        ]),
        SizedBox(height:8),
        Text('Logo ini akan muncul di sidebar.',style:TextStyle(color:Colors.grey,fontSize:12)),
        SizedBox(height:16),
        Text('Nama Toko',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(decoration:InputDecoration(hintText:storeName),onChanged:(v)=>setState(()=>storeName=v.isEmpty?storeName:v)),
        SizedBox(height:12),
        Text('Cabang',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(decoration:InputDecoration(hintText:cabang),onChanged:(v)=>setState(()=>cabang=v.isEmpty?cabang:v)),
        SwitchListTile(title:Text('Tampilkan Logo di Struk'),value:logoOn,onChanged:(v)=>setState(()=>logoOn=v)),
        SwitchListTile(title:Text('Printer Bluetooth Aktif'),value:printerOn,onChanged:(v)=>setState(()=>printerOn=v)),
        Card(child:Padding(padding:EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Printer Bluetooth',style:TextStyle(fontWeight:FontWeight.bold)),
          Text(printerStatus,style:TextStyle(color:Colors.grey,fontSize:13)),
          SizedBox(height:8),
          Row(children:[
            ElevatedButton.icon(icon:Icon(Icons.bluetooth_searching),label:Text('Scan Printer'),onPressed:scanPrinter),
            SizedBox(width:8),
            ElevatedButton.icon(icon:Icon(Icons.print),label:Text('Test Print'),onPressed:()=>printStruk('TEST PRINT\nCireng rujak 2x5000 Rp10.000',10000)),
          ]),
          SizedBox(height:8),
          ...printers.map((d)=>ListTile(title:Text(d.name??'Printer'),subtitle:Text(d.address??''),trailing:ElevatedButton(child:Text(printerConnected && selectedPrinter==d?'Tersambung':'Sambung'),onPressed:()=>connectPrinter(d)))).toList(),
        ]))),
        SizedBox(height:12),
        Text('Format Struk',style:TextStyle(fontWeight:FontWeight.bold)),
        TextField(decoration:InputDecoration(hintText:strukFormat),onChanged:(v)=>setState(()=>strukFormat=v)),
        SizedBox(height:12),
        Card(child:ListTile(title:Text('Contoh Struk'),subtitle:Text('$storeName\n$strukFormat\nTerima kasih!'))),
        SizedBox(height:12),
        SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Pengaturan disimpan'))),child:Text('SIMPAN PENGATURAN'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
      ]),
    );
  }
}
