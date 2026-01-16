// lib/cart_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../database_helper.dart';
import '../language_helper.dart';
import 'checkout_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCart();
  }

  // 1. Ambil Data Keranjang dari SQLite (Sesuai UID User)
  Future<void> _loadCart() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final data = await DatabaseHelper().getKeranjang(user.uid);
      if (mounted) {
        setState(() {
          _cartItems = List.from(data); // Copy agar bisa dimodifikasi
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String t(String key) => LanguageHelper.t(key);

  // 2. Logika Update Qty (+ / -)
  Future<void> _updateQty(int index, int delta) async {
    var item = _cartItems[index];
    int currentQty = item['qty'];
    int stock = item['stock'];
    int idItemCart = item['id'];

    int newQty = currentQty + delta;

    if (newQty > 0 && newQty <= stock) {
      // Update ke Database
      await DatabaseHelper().updateQtyKeranjang(idItemCart, newQty);
      _loadCart(); // Refresh UI
    } else if (newQty > stock) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Stok maksimal tercapai!")));
    }
  }

  // 3. Logika Hapus Item
  Future<void> _hapusItem(int id) async {
    await DatabaseHelper().hapusItemKeranjang(id);
    _loadCart(); // Refresh UI
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Item dihapus dari keranjang.")));
  }

  // 4. Logika Checkout (Beli dari Keranjang)
  Future<void> _bukaCheckout(Map<String, dynamic> item) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Siapkan data untuk dikirim ke CheckoutPage
    // Penting: Kita kirim 'qty' yang sudah diatur di keranjang
    Map<String, dynamic> dataCheckout = {
      ...item,
      'id': item['id_barang'], // ID Asli barang (dari API/Produk) untuk update stok nanti
      'qty': item['qty'],      // Qty yang mau dibeli
    };

    final resultOrder = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CheckoutPage(item: dataCheckout)),
    );

    // Jika Pembayaran Berhasil (resultOrder tidak null)
    if (resultOrder != null) {
      // A. Hapus dari Tabel Keranjang
      await DatabaseHelper().hapusItemKeranjang(item['id']);

      // B. Simpan ke Tabel Riwayat Transaksi (Agar Permanen)
      Map<String, dynamic> historyData = {
        'uid': user.uid,
        'jenis': resultOrder['jenis'],
        'total': resultOrder['total'], // Total bayar (termasuk biaya layanan)
        'tanggal': resultOrder['tanggal'].toString(),
        'pembeli': resultOrder['pembeli'],
        'metode': resultOrder['metode']
      };
      await DatabaseHelper().tambahRiwayat(historyData);

      // C. Refresh Halaman Cart
      _loadCart();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Transaksi Berhasil! Cek menu Riwayat."),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          )
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF6F4E37)));
    }

    // Tampilan jika Keranjang Kosong
    if (_cartItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30), 
              decoration: const BoxDecoration(color: Color(0xFFEFEBE9), shape: BoxShape.circle), 
              child: const Icon(Icons.shopping_cart_outlined, size: 60, color: Color(0xFFBCAAA4))
            ),
            const SizedBox(height: 24),
            Text(t('empty_cart'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF5D4037))),
            const SizedBox(height: 8),
            Text(t('empty_cart_desc'), style: const TextStyle(color: Colors.grey))
          ],
        ),
      );
    }

    // Tampilan List Keranjang
    return ListView.builder(
      itemCount: _cartItems.length,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 100), // Padding bawah agar tidak tertutup FAB/Nav
      itemBuilder: (context, index) {
        final item = _cartItems[index];
        final totalHargaItem = item['harga'] * item['qty'];

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white, 
            borderRadius: BorderRadius.circular(20), 
            boxShadow: [BoxShadow(color: Colors.brown.withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 5))]
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Gambar / Icon Produk
                  Container(
                    width: 70, height: 70,
                    decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(15)),
                    child: const Icon(Icons.coffee, size: 30, color: Color(0xFF8D6E63)),
                  ),
                  const SizedBox(width: 16),
                  
                  // Info Produk
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['jenis'] ?? 'Kopi', 
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A3B32))
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Total: Rp $totalHargaItem", // Menampilkan total harga per item * qty
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF2E7D32))
                        ),
                        const SizedBox(height: 4),
                        Text("@ Rp ${item['harga']}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        
                        const SizedBox(height: 12),
                        
                        // Kontrol Qty (+ / -)
                        Row(
                          children: [
                            _btnQty(Icons.remove, () => _updateQty(index, -1)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text("${item['qty']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                            _btnQty(Icons.add, () => _updateQty(index, 1)),
                            
                            const Spacer(),
                            
                            // Tombol Hapus (Sampah)
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                              onPressed: () => _hapusItem(item['id']),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                ],
              ),
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
              
              // Tombol Checkout Item Ini
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6F4E37), 
                    foregroundColor: Colors.white, 
                    padding: const EdgeInsets.symmetric(vertical: 12), 
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), 
                    elevation: 0
                  ),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                  label: const Text("Beli Sekarang"),
                  onPressed: () => _bukaCheckout(item),
                ),
              )
            ],
          ),
        );
      },
    );
  }

  // Widget Helper untuk Tombol + / -
  Widget _btnQty(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFEFEBE9), 
          borderRadius: BorderRadius.circular(8), 
          border: Border.all(color: const Color(0xFFD7CCC8))
        ),
        child: Icon(icon, size: 16, color: const Color(0xFF5D4037)),
      ),
    );
  }
}