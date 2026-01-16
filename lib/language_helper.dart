import 'package:shared_preferences/shared_preferences.dart';

class LanguageHelper {
  // Variabel Global untuk menyimpan bahasa saat ini (Default: ID)
  static String _currentLang = 'id';

  // Getter untuk mengambil kode bahasa saat ini
  static String get currentLang => _currentLang;

  // 1. Fungsi Inisialisasi awal (Panggil di main.dart)
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _currentLang = prefs.getString('language_code') ?? 'id';
  }

  // 2. Fungsi Mengubah Bahasa & Simpan ke Memori
  static Future<void> setLanguage(String code) async {
    _currentLang = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_code', code);
  }

  // 3. Fungsi Translate (Otomatis deteksi bahasa aktif)
  static String t(String key) {
    if (_currentLang == 'en') {
      return _english[key] ?? key;
    }
    return _indonesia[key] ?? key;
  }

  // --- KAMUS BAHASA INDONESIA ---
  static final Map<String, String> _indonesia = {
    'nav_home': 'Beranda',
    'nav_cart': 'Keranjang',
    'nav_history': 'Riwayat',
    'nav_profile': 'Profil',
    'welcome': 'Selamat Datang',
    'latest_info': 'Info Terbaru',
    'price_list': 'Daftar Harga Terkini',
    'buy': 'Beli',
    'out_of_stock': 'Habis',
    'add_item': 'Tambah Barang',
    'save': 'Simpan',
    'cancel': 'Batal',
    'refresh': 'Segarkan',
    'logout': 'Keluar Aplikasi',
    'take_photo': 'Ambil Foto',
    'pick_gallery': 'Ambil dari Galeri',
    'change_lang': 'Ganti Bahasa',
    'about_title': 'Tentang Kami',
    'copy_id': 'Salin ID Perangkat',
    'id_copied': 'ID Perangkat disalin!',
    'empty_cart': 'Keranjang Kosong',
    'empty_cart_desc': 'Belum ada transaksi pembelian.',
    'my_orders': 'Pesanan Saya',
    'app_desc': 'Aplikasi Kopi Pintar membantu petani memantau harga pasar secara real-time dan mengelola hasil panen dengan lebih efisien.',
    'dev_team': 'Tim Pengembang',
    'no_members': 'Belum ada data anggota.',
    'edit_name_title': 'Ubah Nama',
    'label_name': 'Nama',
    'success_update': 'Nama berhasil diperbarui!',
  };

  // --- KAMUS BAHASA INGGRIS ---
  static final Map<String, String> _english = {
    'nav_home': 'Home',
    'nav_cart': 'Cart',
    'nav_history': 'History',
    'nav_profile': 'Profile',
    'welcome': 'Welcome',
    'latest_info': 'Latest Info',
    'price_list': 'Current Price List',
    'buy': 'Buy',
    'out_of_stock': 'Out of Stock',
    'add_item': 'Add Item',
    'save': 'Save',
    'cancel': 'Cancel',
    'refresh': 'Refresh',
    'logout': 'Logout',
    'take_photo': 'Take Photo',
    'pick_gallery': 'Pick from Gallery',
    'change_lang': 'Change Language',
    'about_title': 'About Us',
    'copy_id': 'Copy Device ID',
    'id_copied': 'Device ID Copied!',
    'empty_cart': 'Empty Cart',
    'empty_cart_desc': 'No transactions yet.',
    'my_orders': 'My Orders',
    'app_desc': 'Smart Coffee App helps farmers monitor market prices in real-time and manage harvests more efficiently.',
    'dev_team': 'Developer Team',
    'no_members': 'No member data yet.',
    'edit_name_title': 'Edit Name',
    'label_name': 'Name',
    'success_update': 'Name updated successfully!',
  };
}