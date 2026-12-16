import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

void main() => runApp(MazayaApp());

class MazayaApp extends StatelessWidget {
  @override Widget build(BuildContext context) {
    return MaterialApp(title: 'Mazaya Kitchen POS', theme: ThemeData(primarySwatch: Colors.orange, useMaterial3: true), home: RolePage(), debugShowCheckedModeBanner: false);
  }
}

class MenuItem {
  final String name; final int price; final String initial; int stock;
  MenuItem(this.name,this.price,this.initial,this.stock);
}

class RolePage extends StatelessWidget {
  @override Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      CircleAvatar(radius: 48, backgroundColor: Colors.orange, child: Text('MK', style: TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold))),
      SizedBox(height: 16), Text('MAZAYA KITCHEN', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text('Pilih peran kamu', style: TextStyle(color: Colors.grey)),
      SizedBox(height: 24),
      for (var r in ['Owner','Manager','Kasir'])
        Padding(padding: EdgeInsets.symmetric(vertical: 6, horizontal: 32), child: SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: ()=>Navigator.push(context, MaterialPageRoute(builder: (_)=>PosPage(role: r))), child: Text(r, style: TextStyle(fontSize: 18))))),
      SizedBox(height: 12), Text('Mode OFFLINE - Data tersimpan di HP', style: TextStyle(fontSize: 12, color: Colors.green)),
    ])));
  }
}

class PosPage extends StatefulWidget { final String role; PosPage({required this.role}); @override _PosPageState createState()=>_PosPageState(); }
class _PosPageState extends State<PosPage> {
  List<MenuItem> menus = [MenuItem('Cireng Rujak',5000,'CR',50),MenuItem('Seblak',12000,'SB',30),MenuItem('Dimsum',15000,'DM',25),MenuItem('Es Teh',5000,'ET',100)];
  Map<String,int> cart = {};
  String fmt(int v)=> NumberFormat.currency(locale:'id_ID', symbol:'Rp', decimalDigits:0).format(v);
  int get total => cart.entries.fold(0,(s,e)=> s + menus.firstWhere((m)=>m.name==e.key).price*e.value);
  @override Widget build(BuildContext context){
    return Scaffold(appBar: AppBar(title: Text('Kasir - ${widget.role}')),
    body: Row(children:[
      Container(width: 72, color: Colors.orange.shade50, child: Column(children:[SizedBox(height:12), Icon(Icons.dashboard, color: Colors.orange), SizedBox(height:24), Icon(Icons.point_of_sale), SizedBox(height:24), Icon(Icons.inventory), SizedBox(height:24), Icon(Icons.bar_chart)])),
      Expanded(flex: 3, child: GridView.builder(padding: EdgeInsets.all(12), gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 1.1, crossAxisSpacing: 10, mainAxisSpacing: 10), itemCount: menus.length, itemBuilder: (_,i){ var m=menus[i]; int qty=cart[m.name]??0; return InkWell(onTap: ()=>setState(()=>cart[m.name]=qty+1), child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.shade200)), child: Stack(children:[Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[CircleAvatar(child: Text(m.initial)), SizedBox(height:8), Text(m.name, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)), Text(fmt(m.price))])), if(qty>0) Positioned(top:6,right:6, child: CircleAvatar(radius:14, backgroundColor: Colors.red, child: Text('$qty', style: TextStyle(color: Colors.white))))]))); })),
      Expanded(flex: 2, child: Container(color: Colors.grey.shade50, padding: EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[Text('Keranjang', style: TextStyle(fontWeight: FontWeight.bold, fontSize:18)), Expanded(child: ListView(children: cart.entries.map((e){ var m=menus.firstWhere((x)=>x.name==e.key); return ListTile(title: Text(m.name), subtitle: Text('${e.value}x${fmt(m.price)}'), trailing: Text(fmt(m.price*e.value))); }).toList())), Divider(), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children:[Text('Total', style: TextStyle(fontWeight: FontWeight.bold)), Text(fmt(total), style: TextStyle(fontWeight: FontWeight.bold, fontSize:18))]), SizedBox(height:10), SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: (){ if(cart.isEmpty) return; showDialog(context: context, builder: (_)=>AlertDialog(title: Text('Struk'), content: Text(cart.entries.map((e)=> '${e.key} ${e.value}x${fmt(menus.firstWhere((x)=>x.name==e.key).price)} ${fmt(menus.firstWhere((x)=>x.name==e.key).price*e.value)}').join('\n') + '\n\nTotal: ${fmt(total)}'), actions:[TextButton(onPressed: ()=>{Navigator.pop(context), setState(()=>cart.clear())}, child: Text('Selesai & Simpan Offline'))])); }, child: Text('BAYAR - SETTLE')))]))),
    ]));
  }
}
