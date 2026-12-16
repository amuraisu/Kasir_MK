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

  int get cartTotal=>cart.fold(0,(s,e)=>s+e.p.qty*e.p.harga);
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
      if(connected!=true){
        setState(()=>printerStatus='Printer belum tersambung');
        return;
      }
      printer.printNewLine();
      if(logoOn) printer.printCustom(storeName,3,1);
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
        DropdownButton<String>(value:r,items:['Owner','Manager','Kasir'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v){ if(v!=null) setState(()=>r=v); }),
      ]),
      actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>users.add(Usr(n,r))); Navigator.pop(context); },child:Text('Simpan'))],
    ));
  }

  @override Widget build(BuildContext context){
    return Scaffold(
      body:Row(children:[
        // SIDEBAR KIRI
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
    int hariIni=riwayat.where((t)=>t.waktu.day==DateTime.now().day).fold(0,(s,e)=>s+e.total);
    int totalPeng=pengeluaranList.fold(0,(s,e)=>s+(e['nominal'] as int));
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
        Text('Produk Terlaris / Stok Menipis',style:TextStyle(fontWeight:FontWeight.bold)),
        Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(title:Text(p.nama),subtitle:Text('${p.kategori} • Stok: ${p.unlimited?'Unlimited':p.stok}'),trailing:Text('Rp${p.harga}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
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
          Expanded(child:GridView.count(crossAxisCount:3,crossAxisSpacing:10,mainAxisSpacing:10,children:tampil.map((p)=>InkWell(onTap:()=>addToCart(p),child:Card(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[CircleAvatar(radius:22,backgroundColor:Colors.red.shade100,child:Text(p.nama[0],style:TextStyle(fontWeight:FontWeight.w900))),SizedBox(height:8),Text(p.nama,textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp${p.harga}'),Text('Stok: ${p.unlimited?'∞':p.stok}',style:TextStyle(color:Colors.grey,fontSize:12))])))).toList())),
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
          String n=''; String h=''; String k='Makanan';
          showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Produk'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),TextField(decoration:InputDecoration(labelText:'Harga'),keyboardType:TextInputType.number,onChanged:(v)=>h=v)]),actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>produk.add(Produk(n,k,int.tryParse(h)??0,0))); Navigator.pop(context); },child:Text('Simpan'))]));
        },style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
        SizedBox(height:12),
        Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(
          leading:CircleAvatar(child:Text(p.nama[0])),
          title:Text(p.nama),subtitle:Text('${p.kategori} • Rp${p.harga}'),
          trailing:Row(mainAxisSize:MainAxisSize.min,children:[
            Text('Stok: ${p.unlimited?'∞':p.stok}'),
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
    int omzet=riwayat.fold(0,(s,e)=>s+e.total);
    int peng=pengeluaranList.fold(0,(s,e)=>s+(e['nominal'] as int));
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
        SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:(){ setState((){
          riwayat.clear(); pengeluaranList.clear();
        }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift ditutup, setoran Rp$bersih'))); },child:Text('TUTUP SHIFT & SETOR'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
      ]),
    );
  }

  Widget riwayatPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Riwayat Transaksi',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Expanded(child:riwayat.isEmpty?Center(child:Text('Belum ada transaksi')):ListView(children:riwayat.map((t)=>Card(child:ListTile(title:Text(t.items),subtitle:Text('${t.metode} • ${t.waktu}'),trailing:Text('Rp${t.total}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
      ]),
    );
  }

  Widget laporanPage(){
    Map<String,int> perKategori={};
    for(var t in riwayat){ perKategori[t.metode]=(perKategori[t.metode]??0)+t.total; }
    int total=riwayat.fold(0,(s,e)=>s+e.total);
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Laporan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Card(child:Padding(padding:EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Penjualan',style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp$total',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18))]))),
        SizedBox(height:12),
        Text('Per Metode Bayar',style:TextStyle(fontWeight:FontWeight.bold)),
        Expanded(child:ListView(children:perKategori.entries.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('Rp${e.value}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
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
      child:Column(crossAxisAlignment:CrossAxisAlignmentr).toList();
    return Padding(
      padding:EdgeInsets.all(14),
      child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(flex:2,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:kats.map((k)=>Padding(padding:EdgeInsets.only(right:8),child:ChoiceChip(label:Text(k),selected:kategoriFilter==k,onSelected:(_)=>setState(()=>kategoriFilter=k)))).toList()),
          SizedBox(height:12),
          Expanded(child:GridView.count(crossAxisCount:3,crossAxisSpacing:10,mainAxisSpacing:10,children:tampil.map((p)=>InkWell(onTap:()=>addToCart(p),child:Card(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[CircleAvatar(radius:22,backgroundColor:Colors.red.shade100,child:Text(p.nama[0],style:TextStyle(fontWeight:FontWeight.w900))),SizedBox(height:8),Text(p.nama,textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp${p.harga}'),Text('Stok: ${p.unlimited?'∞':p.stok}',style:TextStyle(color:Colors.grey,fontSize:12))])))).toList())),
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
          String n=''; String h=''; String k='Makanan';
          showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Produk'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),TextField(decoration:InputDecoration(labelText:'Harga'),keyboardType:TextInputType.number,onChanged:(v)=>h=v)]),actions:[ElevatedButton(onPressed:(){ if(n.isEmpty) return; setState(()=>produk.add(Produk(n,k,int.tryParse(h)??0,0))); Navigator.pop(context); },child:Text('Simpan'))]));
        },style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
        SizedBox(height:12),
        Expanded(child:ListView(children:produk.map((p)=>Card(child:ListTile(
          leading:CircleAvatar(child:Text(p.nama[0])),
          title:Text(p.nama),subtitle:Text('${p.kategori} • Rp${p.harga}'),
          trailing:Row(mainAxisSize:MainAxisSize.min,children:[
            Text('Stok: ${p.unlimited?'∞':p.stok}'),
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
    int omzet=riwayat.fold(0,(s,e)=>s+e.total);
    int peng=pengeluaranList.fold(0,(s,e)=>s+(e['nominal'] as int));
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
        SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:(){ setState((){
          riwayat.clear(); pengeluaranList.clear();
        }); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift ditutup, setoran Rp$bersih'))); },child:Text('TUTUP SHIFT & SETOR'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
      ]),
    );
  }

  Widget riwayatPage(){
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Riwayat Transaksi',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Expanded(child:riwayat.isEmpty?Center(child:Text('Belum ada transaksi')):ListView(children:riwayat.map((t)=>Card(child:ListTile(title:Text(t.items),subtitle:Text('${t.metode} • ${t.waktu}'),trailing:Text('Rp${t.total}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
      ]),
    );
  }

  Widget laporanPage(){
    Map<String,int> perKategori={};
    for(var t in riwayat){ perKategori[t.metode]=(perKategori[t.metode]??0)+t.total; }
    int total=riwayat.fold(0,(s,e)=>s+e.total);
    return Padding(
      padding:EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Laporan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        SizedBox(height:12),
        Card(child:Padding(padding:EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total Penjualan',style:TextStyle(fontWeight:FontWeight.bold)),Text('Rp$total',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18))]))),
        SizedBox(height:12),
        Text('Per Metode Bayar',style:TextStyle(fontWeight:FontWeight.bold)),
        Expanded(child:ListView(children:perKategori.entries.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('Rp${e.value}',style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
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
      child:Column(crossAxisAlignment:CrossAxisAlignment)=>setState(()=>cat=e)));}).toList())),
      SizedBox(height:10),
      Expanded(child:GridView.builder(padding:EdgeInsets.symmetric(horizontal:16),gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,childAspectRatio:0.82,crossAxisSpacing:12,mainAxisSpacing:12),itemCount:all.where((p)=>(cat=='Semua'||p.cat==cat)&&(search.isEmpty||p.name.toLowerCase().contains(search.toLowerCase()))).length,itemBuilder:(_,i){var list=all.where((p)=>(cat=='Semua'||p.cat==cat)&&(search.isEmpty||p.name.toLowerCase().contains(search.toLowerCase()))).toList();var p=list[i];int q=cart[p.name]??0;return InkWell(onTap:()=>setState(()=>cart[p.name]=q+1),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),boxShadow:[BoxShadow(color:Colors.black12,blurRadius:6)]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Container(decoration:BoxDecoration(color:p.color,borderRadius:BorderRadius.vertical(top:Radius.circular(16))),child:Center(child:Text(p.init,style:TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.w900))))),Padding(padding:EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p.cat.toUpperCase(),style:TextStyle(fontSize:10,color:Colors.grey)),Text(p.name,style:TextStyle(fontWeight:FontWeight.bold,fontSize:13)),Text(fmt(p.price),style:TextStyle(fontWeight:FontWeight.bold,color:Colors.orange.shade800)),Text(p.unlimited?'Unlimited • Selalu Tersedia':'Stok: ${p.stock}',style:TextStyle(fontSize:10,color:Colors.green.shade800))]))])));}))),
    ])),
    Container(width:250,color:Colors.white,child:Padding(padding:EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Keranjang',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),Text(cart.isEmpty?'Keranjang kosong':'${cart.values.fold(0,(a,b)=>a+b)} item',style:TextStyle(color:Colors.grey,fontSize:13)),
      Expanded(child:ListView(children:cart.entries.map((e){var p=all.firstWhere((x)=>x.name==e.key);return ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(p.name,style:TextStyle(fontSize:13,fontWeight:FontWeight.bold)),subtitle:Text('${e.value} x ${fmt(p.price)}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[InkWell(onTap:()=>setState(()=>e.value<=1?cart.remove(e.key):cart[e.key]=e.value-1),child:Icon(Icons.remove_circle,color:Colors.red,size:20)),Padding(padding:EdgeInsets.symmetric(horizontal:4),child:Text('${e.value}')),InkWell(onTap:()=>setState(()=>cart[e.key]=e.value+1),child:Icon(Icons.add_circle,color:Colors.green,size:20))]));}).toList())),
      Divider(),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Subtotal'),Text(fmt(sub),style:TextStyle(fontWeight:FontWeight.bold))]),
      Row(children:[Text('Diskon (%)'),Spacer(),SizedBox(width:70,child:TextField(keyboardType:TextInputType.number,decoration:InputDecoration(isDense:true,border:OutlineInputBorder(),hintText:'0'),onChanged:(v)=>setState(()=>diskon=double.tryParse(v)??0)))]),
      SizedBox(height:8),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Total bayar',style:TextStyle(fontWeight:FontWeight.bold)),Text(fmt(total),style:TextStyle(fontSize:20,fontWeight:FontWeight.w900,color:Colors.red))]),
      SizedBox(height:8),Text('Metode bayar',style:TextStyle(fontWeight:FontWeight.bold,fontSize:13)),Wrap(spacing:6,children:['Tunai','QRIS','Debit','Transfer','E-Wallet'].map((m)=>ChoiceChip(label:Text(m,style:TextStyle(fontSize:12)),selected:pay==m,onSelected:(_)=>setState(()=>pay=m))).toList()),
      SizedBox(height:12),SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:bayar,child:Text('BAYAR + PRINT'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
    ]))),
  ]);

  Widget produkPage()=>Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Text('Produk & Stok',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.add),label:Text('Tambah Produk'),onPressed:()=>_addProduk(),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
    SizedBox(height:12),Expanded(child:ListView(children:all.map((p)=>Card(child:ListTile(leading:CircleAvatar(backgroundColor:p.color,child:Text(p.init,style:TextStyle(color:Colors.white))),title:Text(p.name,style:TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${p.cat} • ${fmt(p.price)} • ${p.unlimited?'Unlimited':'Stok: ${p.stock}'}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(icon:Icon(Icons.edit),onPressed:()=>_editProduk(p)),IconButton(icon:Icon(Icons.delete,color:Colors.red),onPressed:()=>setState(()=>all.remove(p))) ]),))).toList())),
  ]));
  void _addProduk(){String n='',c='Gorengan',pr='';showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Produk'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),TextField(decoration:InputDecoration(labelText:'Harga'),keyboardType:TextInputType.number,onChanged:(v)=>pr=v)]),actions:[ElevatedButton(onPressed:(){if(n.isEmpty)return;setState(()=>all.add(Prod(n,c,int.tryParse(pr)??0,n.substring(0,2).toUpperCase(),Colors.orange)));Navigator.pop(context);},child:Text('Simpan'))]));}
  void _editProduk(Prod p){String pr=p.price.toString();bool un=p.unlimited;showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Edit ${p.name}'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Harga'),keyboardType:TextInputType.number,controller:TextEditingController(text:pr),onChanged:(v)=>pr=v),Row(children:[Text('Unlimited'),Switch(value:un,onChanged:(v)=>setState(()=>un=v))])]),actions:[ElevatedButton(onPressed:(){setState(()=>{p.price=int.tryParse(pr)??p.price,p.unlimited=un});Navigator.pop(context);},child:Text('Simpan'))]));}

  Widget pengeluaranPage()=>Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Text('Pengeluaran',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Spacer(),ElevatedButton.icon(icon:Icon(Icons.add),label:Text('Tambah'),onPressed:()=>_addExp(),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))]),
    SizedBox(height:8),Card(child:ListTile(title:Text('Total Pengeluaran Hari Ini'),trailing:Text(fmt(totalExp),style:TextStyle(fontWeight:FontWeight.w900,color:Colors.red)))),
    Expanded(child:ListView(children:exps.map((e)=>Card(child:ListTile(title:Text(e.name),subtitle:Text(fmtDate(e.time)),trailing:Text('- ${fmt(e.amount)}',style:TextStyle(color:Colors.red,fontWeight:FontWeight.bold))))).toList())),
  ]));
  void _addExp(){String n='',a='';showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Tambah Pengeluaran'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(decoration:InputDecoration(labelText:'Nama'),onChanged:(v)=>n=v),TextField(decoration:InputDecoration(labelText:'Jumlah'),keyboardType:TextInputType.number,onChanged:(v)=>a=v)]),actions:[ElevatedButton(onPressed:(){if(n.isEmpty)return;setState(()=>exps.insert(0,Exp(n,int.tryParse(a)??0,DateTime.now())));Navigator.pop(context);},child:Text('Simpan'))]));}

  Widget settlePage()=>Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Settle Shift',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),SizedBox(height:14),
    ...['Tunai','QRIS','Debit','Transfer','E-Wallet'].map((m)=>Card(child:ListTile(title:Text('Pendapatan $m'),trailing:Text(fmt(payTotal(m)),style:TextStyle(fontWeight:FontWeight.bold))))),
    Card(child:ListTile(title:Text('Total Pendapatan'),trailing:Text(fmt(omzet),style:TextStyle(fontWeight:FontWeight.w900)))),
    Card(child:ListTile(title:Text('Total Pengeluaran'),trailing:Text('- ${fmt(totalExp)}',style:TextStyle(color:Colors.red,fontWeight:FontWeight.bold)))),
    Card(color:Colors.green.shade50,child:ListTile(title:Text('Setoran yang harus disetor',style:TextStyle(fontWeight:FontWeight.bold)),trailing:Text(fmt(omzet-totalExp),style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:Colors.green)))),
    SizedBox(height:12),SizedBox(width:double.infinity,height:50,child:ElevatedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Shift ditutup • Setoran ${fmt(omzet-totalExp)}'))),child:Text('TUTUP SHIFT & SETTLE'),style:ElevatedButton.styleFrom(backgroundColor:Color(0xFFB71C1C),foregroundColor:Colors.white))),
  ]));

  Widget riwayatPage()=>Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Riwayat Transaksi',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),SizedBox(height:12),
    Expanded(child:ListView(children:riwayat.map((t)=>Card(child:ListTile(title:Text(t.items),subtitle:Text('${fmtDate(t.time)} • ${t.pay}'),trailing:Text(fmt(t.total),style:TextStyle(fontWeight:FontWeight.bold))))).toList())),
  ]));

  Widget laporanPage()=>Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Laporan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),SizedBox(height:12),
    ...['Tunai','QRIS','Debit','Transfer','E-Wallet'].map((m)=>Card(child:ListTile(title:Text(m),trailing:Text(fmt(payTotal(m)))))),
    Card(child:ListTile(title:Text('Omzet Total'),trailing:Text(fmt(omzet),style:TextStyle(fontWeight:FontWeight.w900)))),
    Card(child:ListTile(title:Text('Pengeluaran Total'),trailing:Text(fmt(totalExp),style:TextStyle(color:Colors.red)))),
    Card(child:ListTile(title:Text('Laba Kotor'),trailing:Text(fmt(omzet-totalExp),style:TextStyle(color:Colors.green,fontWeight:FontWeight.bold)))),
  ]));

  Widget penggunaPage()=>Padding(padd
