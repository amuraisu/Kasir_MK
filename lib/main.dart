import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';

void main()=>runApp(MazayaApp());
class MazayaApp extends StatelessWidget{
  @override Widget build(BuildContext c)=>MaterialApp(debugShowCheckedModeBanner:false,theme:ThemeData(useMaterial3:true),home:MainPage());
}
class Prod{String name,cat,init;int price,stock;bool unlimited;Color color;Prod(this.name,this.cat,this.price,this.init,this.color,{this.stock=0,this.unlimited=true});}
class Trx{String items,pay;int total;DateTime time;Trx(this.items,this.pay,this.total,this.time);}
class Exp{String name;int amount;DateTime time;Exp(this.name,this.amount,this.time);}
class Usr{String name,role;Usr(this.name,this.role);}

class MainPage extends StatefulWidget{@override _M createState()=>_M();}
class _M extends State<MainPage>{
  int nav=1; String cat='Semua'; String search=''; Map<String,int> cart={}; double diskon=0; String pay='Tunai';
  String storeName='Mazaya Kitchen'; String cabang='Surabaya'; bool printerOn=true; bool logoOn=true; String strukFormat='Cireng rujak 2x5000 Rp10.000';
  File? logoFile;
  BlueThermalPrinter printer = BlueThermalPrinter.instance;
  List<BluetoothDevice> printers=[]; BluetoothDevice? selectedPrinter; bool printerConnected=false; String printerStatus='Belum tersambung';

  List<Prod> all=[
    Prod('Ci talk','Gorengan',6000,'CT',Colors.orange),
    Prod('Cireng Isi Ayam','Gorengan',6000,'CI',Colors.deepOrange),
    Prod('Cireng rujak','Gorengan',5000,'CR',Colors.amber.shade700),
    Prod('Dimsum goreng','Gorengan',20000,'DG',Colors.orange.shade800),
    Prod('Seblak','Kukusan',12000,'SB',Colors.red),
    Prod('Dimsum','Kukusan',15000,'DM',Colors.purple),
    Prod('Es Teh','Minuman',5000,'ET',Colors.blue),
    Prod('Es Jeruk','Minuman',7000,'EJ',Colors.teal),
  ];
  List<Trx> riwayat=[]; List<Exp> exps=[]; List<Usr> users=[Usr('Erwin','Owner'),Usr('Sari','Manager'),Usr('Budi','Kasir')];
  String fmt(int v)=>NumberFormat.currency(locale:'id_ID',symbol:'Rp',decimalDigits:0).format(v);
  String fmtDate(DateTime d)=>DateFormat('dd MMM HH:mm').format(d);
  int get sub=>cart.entries.fold(0,(s,e)=>s+all.firstWhere((x)=>x.name==e.key).price*e.value);
  int get total=>(sub*(1-diskon/100)).round();
  int get omzet=>riwayat.fold(0,(s,e)=>s+e.total);
  int get totalExp=>exps.fold(0,(s,e)=>s+e.amount);
  int payTotal(String p)=>riwayat.where((e)=>e.pay==p).fold(0,(s,e)=>s+e.total);

  Future<void> pickLogo() async {
    final XFile? f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if(f!=null) setState(()=>logoFile=File(f.path));
  }

  Future<void> scanPrinter() async {
    await Permission.bluetoothScan.request(); await Permission.bluetoothConnect.request(); await Permission.location.request();
    List<BluetoothDevice> d = await printer.getBondedDevices();
    setState(()=>printers=d);
    if(d.isEmpty) setState(()=>printerStatus='Tidak ada printer ter-pairing. Pair dulu di Bluetooth HP.');
    else setState(()=>printerStatus='${d.length} printer ditemukan, pilih salah satu.');
  }

  Future<void> connectPrinter(BluetoothDevice d) async {
    await printer.connect(d);
    bool ok = (await printer.isConnected) ?? false;
    setState(()=>{selectedPrinter=d, printerConnected=ok, printerStatus=ok?'Tersambung: ${d.name}':'Gagal tersambung'});
  }

  Future<void> printStruk(String items, int totalBayar) async {
    if(!printerOn) return;
    if(!printerConnected){ ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Printer belum tersambung, cek di Pengaturan > Printer'))); return; }
    try{
      printer.printCustom(storeName, 3, 1);
      printer.printCustom(cabang, 1, 1);
      printer.printNewLine();
      printer.printCustom(items, 1, 0);
      printer.printCustom('Diskon: $diskon%', 1, 0);
      printer.printCustom('Total: ${fmt(totalBayar)}', 2, 0);
      printer.printCustom('Bayar: $pay', 1, 0);
      printer.printCustom('Terima kasih!', 1, 1);
      printer.printNewLine(); printer.paperCut();
    }catch(e){ ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Gagal print: $e'))); }
  }

  void bayar(){
    if(cart.isEmpty) return;
    String items=cart.entries.map((e)=>'${e.key} ${e.value}x${fmt(all.firstWhere((x)=>x.name==e.key).price)} ${fmt(all.firstWhere((x)=>x.name==e.key).price*e.value)}').join('\n');
    int t=total; String p=pay;
    setState(()=>riwayat.insert(0,Trx(items,p,t,DateTime.now())));
    for(var e in cart.entries){var pr=all.firstWhere((x)=>x.name==e.key); if(!pr.unlimited) pr.stock-=e.value;}
    setState(()=>cart.clear());
    printStruk(items,t);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Transaksi tersimpan • $p ${fmt(t)}')));
  }

  @override Widget build(BuildContext c){
    List<Map<String,dynamic>> menus=[
      {'icon':Icons.dashboard,'label':'Dashboard'},
      {'icon':Icons.point_of_sale,'label':'Kasir'},
      {'icon':Icons.inventory_2,'label':'Produk & Stok'},
      {'icon':Icons.money_off,'label':'Pengeluaran'},
      {'icon':Icons.swap_horiz,'label':'Settle Shift'},
      {'icon':Icons.history,'label':'Riwayat'},
      {'icon':Icons.bar_chart,'label':'Laporan'},
      {'icon':Icons.people,'label':'Pengguna'},
      {'icon':Icons.settings,'label':'Pengaturan'},
    ];
    return Scaffold(body:Row(children:[
      Container(width:170,color:Colors.white,child:Column(children:[
        Padding(padding:EdgeInsets.all(12),child:Row(children:[
          logoFile!=null ? ClipOval(child:Image.file(logoFile!,width:40,height:40,fit:BoxFit.cover)) : CircleAvatar(backgroundColor:Colors.orange,child:Text('MK',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold))),
          SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(storeName,style:TextStyle(fontWeight:FontWeight.bold),overflow:TextOverflow.ellipsis),Text('Aplikasi Kasir',style:TextStyle(fontSize:11,color:Colors.grey))]))])),
        Expanded(child:ListView(children:List.generate(menus.length,(i){bool sel=nav==i;return Padding(padding:EdgeInsets.symmetric(horizontal:10,vertical:2),child:InkWell(onTap:()=>setState(()=>nav=i),child:Container(padding:EdgeInsets.symmetric(horizontal:12,vertical:10),decoration:BoxDecoration(color:sel?Color(0xFFB71C1C):Colors.transparent,borderRadius:BorderRadius.circular(10)),child:Row(children:[Icon(menus[i]['icon'],size:18,color:sel?Colors.white:Colors.black54),SizedBox(width:8),Expanded(child:Text(menus[i]['label'],style:TextStyle(color:sel?Colors.white:Colors.black87,fontSize:13,fontWeight:sel?FontWeight.bold:FontWeight.normal)))]))));}))),
        Padding(padding:EdgeInsets.all(8),child:Text(printerConnected?'🖨️ ${selectedPrinter?.name}':'🖨️ Printer: Off',style:TextStyle(fontSize:11,color:printerConnected?Colors.green:Colors.grey))),
        Padding(padding:EdgeInsets.all(12),child:Text('Owner Toko • $cabang',style:TextStyle(color:Colors.grey,fontSize:12))),
      ])),
      Expanded(child: nav==0?dashboard() : nav==1?kasir() : nav==2?produkPage() : nav==3?pengeluaranPage() : nav==4?settlePage() : nav==5?riwayatPage() : nav==6?laporanPage() : nav==7?penggunaPage() : pengaturanPage()),
    ]));
  }

  Widget dashboard()=>SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Dashboard',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Text('$storeName • $cabang • Hari ini',style:TextStyle(color:Colors.grey)),
    SizedBox(height:14),Wrap(spacing:12,runSpacing:12,children:[_card('Omzet Hari Ini',fmt(omzet),Colors.green,Icons.attach_money),_card('Transaksi','${riwayat.length} transaksi',Colors.orange,Icons.receipt),_card('Pengeluaran',fmt(totalExp),Colors.red,Icons.money_off),_card('Setoran Bersih',fmt(omzet-totalExp),Colors.blue,Icons.account_balance_wallet)]),
    SizedBox(height:16),Text('Transaksi Terakhir',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16)),SizedBox(height:8),
    ...riwayat.take(5).map((t)=>Card(child:ListTile(title:Text(t.items,maxLines:1,overflow:TextOverflow.ellipsis),subtitle:Text(fmtDate(t.time)),trailing:Text(fmt(t.total),style:TextStyle(fontWeight:FontWeight.bold))))),
    if(riwayat.isEmpty) Card(child:ListTile(title:Text('Belum ada transaksi'),subtitle:Text('Jual dari menu Kasir dulu'))),
  ]));
  Widget _card(String t,String v,Color col,IconData ic)=>Container(width:180,padding:EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),boxShadow:[BoxShadow(color:Colors.black12,blurRadius:6)]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(ic,color:col),SizedBox(height:8),Text(t,style:TextStyle(color:Colors.grey,fontSize:12)),Text(v,style:TextStyle(fontWeight:FontWeight.w900,fontSize:18))]));

  Widget kasir()=>Row(children:[
    Expanded(child:Column(children:[
      Padding(padding:EdgeInsets.fromLTRB(16,12,16,8),child:Row(children:[Text('Kasir',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),SizedBox(width:8),Text('$storeName • $cabang',style:TextStyle(color:Colors.grey))])),
      Padding(padding:EdgeInsets.symmetric(horizontal:16),child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:InputDecoration(hintText:'Cari produk atau kode...',prefixIcon:Icon(Icons.search),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none)))),
      SizedBox(height:10),SingleChildScrollView(scrollDirection:Axis.horizontal,padding:EdgeInsets.symmetric(horizontal:16),child:Row(children:['Semua','Gorengan','Kukusan','Minuman'].map((e){bool s=cat==e;return Padding(padding:EdgeInsets.only(right:8),child:ChoiceChip(label:Text(e),selected:s,selectedColor:Color(0xFFB71C1C),labelStyle:TextStyle(color:s?Colors.white:Colors.black),onSelected:(_)=>setState(()=>cat=e)));}).toList())),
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
