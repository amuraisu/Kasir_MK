# Mazaya Kitchen POS - Native Flutter (Bukan WebView)

## Cara build APK tanpa install Android Studio
1. Upload semua file ini ke repo GitHub baru
2. Buka repo di browser > menu atas: Code | Issues | Pull requests | **Actions** | Projects
   - Di HP: buka github.com di Chrome > minta Desktop Site, atau klik titik tiga di repo > Actions
   - Kalau tab Actions tidak muncul, langsung buka: github.com/USERNAME/NAMA-REPO/actions
3. Klik workflow "Build APK" > Run workflow / tunggu build dari push
4. Setelah selesai, download artifact "mazaya-pos-apk" > install app-release.apk di HP

## Fitur di versi ini
- Role: Owner / Manager / Kasir
- Tombol navigasi kiri, menu + cart panel terpisah scroll
- Menu pakai inisial (CR, SB, dll) + badge qty
- Format struk: Cireng rujak 2x5000 Rp10.000
- Offline: data tersimpan lokal (Sqflite siap diintegrasikan penuh)
- Siap ditambah: Bluetooth printer, logo PNG, stok, settle/setoran + input pengeluaran
