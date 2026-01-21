// lib/home_page.dart
// [WEB FIX] Hapus import 'dart:io'; karena bikin crash di web
import 'package:flutter/foundation.dart'; // Untuk kIsWeb & defaultTargetPlatform
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:image_picker/image_picker.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'; 
import '../services/api_service.dart';
import '../database_helper.dart';
import '../language_helper.dart';
import 'about_page.dart';
import 'checkout_page.dart';
import 'cart_page.dart'; 
import 'history_page.dart'; 

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String username = 'Petani';
  String role = 'user';
  String? fotoPath;
  String? _fcmToken = "";
  
  int _selectedIndex = 0;
  
  BannerAd? _bannerAd;
  bool _isBannerAdReady = false;

  final PageController _bannerController = PageController();
  int _currentBannerIndex = 0;
  final List<Map<String, String>> _banners = [
    {"image": "https://images.unsplash.com/photo-1497935586351-b67a49e012bf?auto=format&fit=crop&w=800&q=80", "title": "Kopi Arabika Terbaik", "subtitle": "Harga naik 10% minggu ini!"},
    {"image": "https://images.unsplash.com/photo-1511537632536-b74c2769373f?auto=format&fit=crop&w=800&q=80", "title": "Promo Pupuk Organik", "subtitle": "Diskon khusus member petani"},
    {"image": "https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=800&q=80", "title": "Tips Pasca Panen", "subtitle": "Jaga kualitas biji kopi anda"},
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData(); 
    _loadBannerAd();
  }

  void _loadBannerAd() {
    // [WEB FIX] Jangan load iklan di Web (karena belum support)
    if (kIsWeb) return;

    _bannerAd = BannerAd(
      // Gunakan defaultTargetPlatform pengganti Platform.isAndroid
      adUnitId: defaultTargetPlatform == TargetPlatform.android 
          ? 'ca-app-pub-3940256099942544/6300978111' 
          : 'ca-app-pub-3940256099942544/2934735716', 
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (_) {
          setState(() => _isBannerAdReady = true);
        },
        onAdFailedToLoad: (ad, err) {
          _isBannerAdReady = false;
          ad.dispose();
        },
      ),
    );
    _bannerAd?.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _setupFCM() async {
    // [WEB FIX] FCM Web butuh setup beda, kita skip dulu biar aman
    if (kIsWeb) return; 

    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    String? token = await messaging.getToken();
    setState(() => _fcmToken = token);
    
    await messaging.subscribeToTopic('updates');

    if (role == 'admin') {
      await messaging.subscribeToTopic('orders');
    } else {
      await messaging.unsubscribeFromTopic('orders'); 
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('🔔 ${message.notification!.title}: ${message.notification!.body}'), behavior: SnackBarBehavior.floating, backgroundColor: const Color(0xFF6F4E37)));
        _manualRefresh(silent: true);
      }
    });
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final dbData = await DatabaseHelper().getPetaniByUid(user.uid);
      if (dbData != null) {
        setState(() {
          username = dbData['nama'] ?? 'Petani';
          role = dbData['role'] ?? 'user';
          fotoPath = dbData['foto_path'];
        });
        _setupFCM(); 
      }
    } else {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        username = prefs.getString('username') ?? 'Petani';
        role = prefs.getString('role') ?? 'user';
      });
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  Future<void> _gantiFoto() async {
    final picker = ImagePicker();
    // Gunakan XFile yang support web & mobile
    final XFile? pickedFile = await showModalBottomSheet<XFile?>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Wrap(
        children: [
          ListTile(leading: const Icon(Icons.camera_alt, color: Color(0xFF6F4E37)), title: Text(t('take_photo')), onTap: () async => Navigator.pop(ctx, await picker.pickImage(source: ImageSource.camera))),
          ListTile(leading: const Icon(Icons.photo_library, color: Color(0xFF6F4E37)), title: Text(t('pick_gallery')), onTap: () async => Navigator.pop(ctx, await picker.pickImage(source: ImageSource.gallery))),
        ],
      ),
    );

    if (pickedFile != null) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Di web kita hanya simpan path, tapi belum bisa display FileImage
        await DatabaseHelper().updateFotoProfil(user.uid, pickedFile.path);
        setState(() => fotoPath = pickedFile.path);
      }
    }
  }

  void _toggleLanguage() async {
    String newLang = (LanguageHelper.currentLang == 'id') ? 'en' : 'id';
    await LanguageHelper.setLanguage(newLang);
    setState(() {});
  }

  String t(String key) => LanguageHelper.t(key);

  Future<void> _manualRefresh({bool silent = false}) async {
    try {
      await ApiService.refreshHargaKopi();
      if (!silent && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🔄 Data diperbarui!'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
    } catch (e) { /* handle error */ }
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return "-";
    DateTime date = timestamp.toDate();
    return "${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
  }

  // --- CRUD Admin ---
  Future<void> _tambahItem() async {
    final jenisCtrl = TextEditingController();
    final hargaCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF8F0),
        title: Text(t('add_item'), style: const TextStyle(color: Color(0xFF6F4E37))),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: jenisCtrl, decoration: const InputDecoration(labelText: 'Jenis Kopi')),
          TextField(controller: hargaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga (Rp)')),
          TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock (kg)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6F4E37), foregroundColor: Colors.white),
            onPressed: () {
               ApiService.tambahHarga({'jenis': jenisCtrl.text, 'harga': hargaCtrl.text, 'stock': stockCtrl.text, 'tanggal': DateTime.now().toIso8601String()});
               Navigator.pop(ctx);
               _manualRefresh(silent: true);
            }, 
            child: const Text('Simpan')
          ),
        ],
      ),
    );
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    final jenisCtrl = TextEditingController(text: item['jenis']);
    final hargaCtrl = TextEditingController(text: item['harga'].toString());
    final stockCtrl = TextEditingController(text: item['stock'].toString());

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF8F0),
        title: const Text("Edit Produk", style: TextStyle(color: Color(0xFF6F4E37))),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: jenisCtrl, decoration: const InputDecoration(labelText: 'Jenis Kopi')),
          TextField(controller: hargaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga (Rp)')),
          TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock (kg)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6F4E37), foregroundColor: Colors.white),
            onPressed: () {
               ApiService.editHarga(
                 item['id'].toString(), 
                 {
                   'jenis': jenisCtrl.text, 
                   'harga': hargaCtrl.text, 
                   'stock': stockCtrl.text, 
                   'tanggal': item['tanggal']
                 }
               );
               Navigator.pop(ctx);
               _manualRefresh(silent: true);
            }, 
            child: const Text('Simpan')
          ),
        ],
      ),
    );
  }

  // --- Fitur User ---
  void _tambahKeKeranjang(Map<String, dynamic> item) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Silakan login terlebih dahulu")));
      return;
    }

    Map<String, dynamic> cartItem = {
      'uid': user.uid,
      'id_barang': item['id'],
      'jenis': item['jenis'],
      'harga': int.tryParse(item['harga'].toString()) ?? 0,
      'stock': int.tryParse(item['stock'].toString()) ?? 0,
      'qty': 1
    };

    await DatabaseHelper().tambahKeKeranjang(cartItem);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("${item['jenis']} tersimpan di keranjang!"), 
          duration: const Duration(milliseconds: 1000),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF6F4E37),
        )
      );
    }
  }

  Future<void> _bukaHalamanCheckout(Map<String, dynamic> item) async {
    final user = FirebaseAuth.instance.currentUser;
    int stock = int.tryParse(item['stock'].toString()) ?? 0;
    
    if (stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Stok Habis!")));
      return;
    }

    final resultOrder = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CheckoutPage(item: item)),
    );

    if (resultOrder != null && user != null && mounted) {
      Map<String, dynamic> historyData = {
        'uid': user.uid,
        'jenis': resultOrder['jenis'],
        'total': resultOrder['total'],
        'tanggal': resultOrder['tanggal'].toString(),
        'pembeli': resultOrder['pembeli'],
        'metode': resultOrder['metode']
      };
      
      await DatabaseHelper().tambahRiwayat(historyData);

      setState(() {
        _selectedIndex = 2; 
      });
      _manualRefresh(silent: true);
    }
  }

  // --- WIDGET UI ---
  Widget _buildHeader() {
    var jam = DateTime.now().hour;
    String greeting = jam < 11 ? "Selamat Pagi" : jam < 15 ? "Selamat Siang" : jam < 18 ? "Selamat Sore" : "Selamat Malam";

    // [WEB FIX] Logika Gambar Profil Web-Safe
    ImageProvider? profileImage;
    if (fotoPath != null && fotoPath!.isNotEmpty) {
      if (kIsWeb) {
         // Di Web, kita tidak bisa pakai FileImage. Gunakan Network jika URL, atau biarkan null (Icon).
         // Jika fotoPath adalah Blob URL (hasil picker web), NetworkImage bisa membukanya.
         if (fotoPath!.startsWith('http') || fotoPath!.startsWith('blob')) {
            profileImage = NetworkImage(fotoPath!);
         }
      } else {
         // Kode Mobile Asli (Tapi karena import dart:io dihapus, kita matikan dulu untuk versi ini)
         // profileImage = FileImage(File(fotoPath!)); 
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 50, 20, 30),
      decoration: const BoxDecoration(
        color: Color(0xFF6F4E37),
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$greeting,', style: const TextStyle(color: Color(0xFFD7CCC8), fontSize: 14)),
              const SizedBox(height: 4),
              Text(username, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => setState(() => _selectedIndex = 3),
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: Colors.white,
                  backgroundImage: profileImage,
                  child: (profileImage == null) ? const Icon(Icons.person, color: Color(0xFF6F4E37)) : null,
                ),
                Positioned(
                  right: 0, bottom: 0,
                  child: Container(width: 12, height: 12, decoration: BoxDecoration(color: Colors.green, border: Border.all(color: Colors.white, width: 2), borderRadius: BorderRadius.circular(6))),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildBannerCarousel() {
    return Column(
      children: [
        SizedBox(
          height: 180, 
          child: PageView.builder(
            controller: _bannerController,
            itemCount: _banners.length,
            onPageChanged: (index) {
              setState(() => _currentBannerIndex = index);
            },
            itemBuilder: (context, index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  image: DecorationImage(
                    image: NetworkImage(_banners[index]['image']!),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.3), BlendMode.darken), 
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0xFFC08B5C), borderRadius: BorderRadius.circular(8)),
                        child: Text(t('latest_info'), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 8),
                      Text(_banners[index]['title']!, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(_banners[index]['subtitle']!, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _banners.asMap().entries.map((entry) {
            return GestureDetector(
              onTap: () => _bannerController.animateToPage(entry.key, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
              child: Container(
                width: _currentBannerIndex == entry.key ? 24 : 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: _currentBannerIndex == entry.key ? const Color(0xFF6F4E37) : Colors.grey.shade300,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // --- TAB 1: BERANDA ---
  Widget _buildBerandaTab() {
    bool isAdmin = (role == 'admin');
    return Column(
      children: [
        _buildHeader(), 
        Expanded(
          child: CustomScrollView( 
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    _buildBannerCarousel(), 
                    const SizedBox(height: 24),
                    
                    // [WEB FIX] Hanya tampilkan widget Iklan jika BUKAN Web
                    if (!kIsWeb && _isBannerAdReady && _bannerAd != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        width: _bannerAd!.size.width.toDouble(),
                        height: _bannerAd!.size.height.toDouble(),
                        child: AdWidget(ad: _bannerAd!),
                      )
                    else 
                       const SizedBox(height: 10),
                       
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(t('price_list'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF4A3B32))),
                          IconButton(
                            icon: const Icon(Icons.refresh, color: Color(0xFFC08B5C)), 
                            onPressed: () => _manualRefresh()
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              StreamBuilder<List<Map<String, dynamic>>>(
                stream: ApiService.streamDaftarHarga(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: Color(0xFF6F4E37)))));
                  final daftar = snapshot.data ?? [];
                  if (daftar.isEmpty) return const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(20), child: Text('Belum ada data.'))));

                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = daftar[index];
                        int stock = int.tryParse(item['stock'].toString()) ?? 0;
                        
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.brown.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Icons.coffee, color: Color(0xFF8D6E63)),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item['jenis'] ?? 'Kopi', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF3E2723))),
                                      Text('Stok: $stock kg', style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                                      Text('Rp ${item['harga']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF2E7D32))),
                                    ],
                                  ),
                                ),
                                
                                if (isAdmin)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _editItem(item)),
                                      IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => ApiService.hapusHarga(item['id'].toString())),
                                    ],
                                  )
                                else
                                  stock > 0 
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          margin: const EdgeInsets.only(right: 8),
                                          decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                                          child: IconButton(
                                            icon: const Icon(Icons.add_shopping_cart, color: Colors.orange, size: 22),
                                            tooltip: "Tambah ke Keranjang",
                                            onPressed: () => _tambahKeKeranjang(item),
                                          ),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6F4E37), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), elevation: 0),
                                          onPressed: () => _bukaHalamanCheckout(item),
                                          child: Text(t('buy')),
                                        ),
                                      ],
                                    )
                                  : ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.grey, foregroundColor: Colors.white),
                                      onPressed: null,
                                      child: Text(t('out_of_stock')),
                                    ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: daftar.length,
                    ),
                  );
                },
              ),
              const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
            ],
          ),
        ),
      ],
    );
  }

  // --- TAB 2: KHUSUS ADMIN (TAMPILAN NOTIFIKASI CLEAN & MODERN) ---
  Widget _buildAdminNotificationTab() {
    return SafeArea( 
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              children: [
                const Text("Pesanan Masuk", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF4A3B32))),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(20)),
                  child: const Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: Colors.blue),
                      SizedBox(width: 5),
                      Text("Live", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.brown)),
                    ],
                  ),
                )
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('orders').orderBy('tanggal', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFF6F4E37)));
                }
                
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_rounded, size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text("Belum ada pesanan", style: TextStyle(color: Colors.grey.shade500, fontSize: 16)),
                      ],
                    ),
                  );
                }

                final orders = snapshot.data!.docs;

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  itemCount: orders.length,
                  separatorBuilder: (ctx, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final order = orders[index].data() as Map<String, dynamic>;
                    final docId = orders[index].id; 
                    final bool isDone = order['status'] == 'Selesai';

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.brown.withOpacity(0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ]
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.person_pin, size: 20, color: Color(0xFF6F4E37)),
                                    const SizedBox(width: 8),
                                    Text(
                                      order['pembeli'] ?? 'Tanpa Nama', 
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A3B32)),
                                    ),
                                  ],
                                ),
                                Text(
                                  _formatTimestamp(order['tanggal']),
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                ),
                              ],
                            ),
                            
                            const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, thickness: 0.5)),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50, height: 50,
                                  decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(10)),
                                  child: const Icon(Icons.coffee, color: Color(0xFF8D6E63)),
                                ),
                                const SizedBox(width: 12),
                                
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "${order['qty']} Kg ${order['jenis']}", 
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87)
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        order['metode'] ?? 'Transfer', 
                                        style: const TextStyle(fontSize: 12, color: Colors.grey)
                                      ),
                                    ],
                                  ),
                                ),

                                Text(
                                  "Rp ${order['total']}", 
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF2E7D32))
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isDone ? Colors.green.shade50 : Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: isDone ? Colors.green.shade100 : Colors.blue.shade100)
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(isDone ? Icons.check_circle : Icons.pending, size: 14, color: isDone ? Colors.green : Colors.blue),
                                      const SizedBox(width: 4),
                                      Text(
                                        isDone ? 'Selesai' : (order['status'] ?? 'Menunggu'), 
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDone ? Colors.green : Colors.blue)
                                      ),
                                    ],
                                  ),
                                ),
                                
                                const Spacer(),

                                if (!isDone)
                                  SizedBox(
                                    height: 36,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF6F4E37),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
                                      ),
                                      icon: const Icon(Icons.check, size: 16),
                                      label: const Text("Proses", style: TextStyle(fontSize: 12)),
                                      onPressed: () async {
                                        await FirebaseFirestore.instance.collection('orders').doc(docId).update({'status': 'Selesai'});
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pesanan ditandai selesai!")));
                                      },
                                    ),
                                  )
                                else
                                  const Text("Terkirim", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 12))
                              ],
                            )
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB PROFIL ---
  Widget _buildProfileTab() {
    // [WEB FIX] Logika Gambar Profil Web-Safe
    ImageProvider? profileImage;
    if (fotoPath != null && fotoPath!.isNotEmpty) {
      if (kIsWeb) {
         if (fotoPath!.startsWith('http') || fotoPath!.startsWith('blob')) {
            profileImage = NetworkImage(fotoPath!);
         }
      } else {
         // Matikan sementara FileImage untuk Android agar kode bisa satu file
      }
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 50),
          Center(
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)]),
                  child: CircleAvatar(
                    radius: 60,
                    backgroundColor: const Color(0xFFD7CCC8),
                    backgroundImage: profileImage,
                    child: (profileImage == null) ? const Icon(Icons.person, size: 60, color: Colors.white) : null,
                  ),
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: GestureDetector(
                    onTap: _gantiFoto, 
                    child: Container(padding: const EdgeInsets.all(8), decoration: const BoxDecoration(color: Color(0xFF6F4E37), shape: BoxShape.circle), child: const Icon(Icons.camera_alt, color: Colors.white, size: 20))
                  ),
                )
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(username, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF4A3B32))),
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: role == 'admin' ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(20)),
            child: Text(role.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: role == 'admin' ? Colors.red : Colors.green)),
          ),
          
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                _buildMenuTile(Icons.language, "${t('change_lang')} (${LanguageHelper.currentLang.toUpperCase()})", _toggleLanguage),
                _buildMenuTile(Icons.info_outline, t('about_title'), () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage()));
                }),
                _buildMenuTile(Icons.vpn_key, t('copy_id'), () {
                   Clipboard.setData(ClipboardData(text: _fcmToken ?? ""));
                   ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('id_copied'))));
                }),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity, height: 55,
                  child: ElevatedButton(onPressed: _logout, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFEBEE), foregroundColor: Colors.red[700], elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: Text(t('logout'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildMenuTile(IconData icon, String title, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))]),
      child: ListTile(
        leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFEFEBE9), borderRadius: BorderRadius.circular(8)), child: Icon(icon, color: const Color(0xFF6F4E37))),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF4E342E))),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isAdmin = (role == 'admin');
    final List<Widget> pages = [
      _buildBerandaTab(), 
      isAdmin 
        ? _buildAdminNotificationTab() 
        : const CartPage(), 
      const HistoryPage(), 
      _buildProfileTab()
    ];
    
    return Scaffold(
      appBar: _selectedIndex == 0 ? null : AppBar(title: Text(_selectedIndex == 1 ? (isAdmin ? t('nav_notif') : t('nav_cart')) : _selectedIndex == 2 ? t('nav_history') : t('nav_profile'))),
      body: pages[_selectedIndex],
      floatingActionButton: (_selectedIndex == 0 && isAdmin) ? FloatingActionButton(backgroundColor: const Color(0xFF6F4E37), onPressed: _tambahItem, child: const Icon(Icons.add, color: Colors.white)) : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex, 
        onTap: (index) => setState(() => _selectedIndex = index), 
        type: BottomNavigationBarType.fixed, 
        selectedItemColor: const Color(0xFF6F4E37), 
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.home_rounded), label: t('nav_home')),
          
          if (isAdmin)
             BottomNavigationBarItem(icon: const Icon(Icons.notifications_rounded), label: t('nav_notif'))
          else
             BottomNavigationBarItem(icon: const Icon(Icons.shopping_cart_rounded), label: t('nav_cart')),
             
          BottomNavigationBarItem(icon: const Icon(Icons.receipt_long_rounded), label: t('nav_history')),
          BottomNavigationBarItem(icon: const Icon(Icons.person_rounded), label: t('nav_profile'))
        ]
      ),
    );
  }
}