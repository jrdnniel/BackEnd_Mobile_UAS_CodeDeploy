// lib/checkout_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // [WAJIB] Import Firestore
import '../services/api_service.dart';

class CheckoutPage extends StatefulWidget {
  final Map<String, dynamic> item; // Data produk yang akan dibeli

  const CheckoutPage({super.key, required this.item});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  // Controller Form
  final _namaCtrl = TextEditingController();
  final _alamatCtrl = TextEditingController();
  final _noHpCtrl = TextEditingController();
  
  // State Transaksi
  int qty = 1;
  int stockTersedia = 0;
  int hargaSatuan = 0;
  String selectedPayment = 'Transfer Bank';
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    // 1. Ambil data stok & harga dari parameter
    stockTersedia = int.tryParse(widget.item['stock'].toString()) ?? 0;
    hargaSatuan = int.tryParse(widget.item['harga'].toString()) ?? 0;
    
    // 2. Jika pembelian dari keranjang, gunakan qty yang sudah dipilih user
    if (widget.item.containsKey('qty')) {
      qty = int.parse(widget.item['qty'].toString());
      // Validasi agar tidak melebihi stok terkini
      if (qty > stockTersedia) qty = stockTersedia; 
    }
  }

  // Hitung Total Bayar
  int get totalBayar => qty * hargaSatuan;
  // Biaya Layanan (Contoh)
  int get biayaLayanan => 2000; 

  void _tambahQty() {
    if (qty < stockTersedia) setState(() => qty++);
  }

  void _kurangQty() {
    if (qty > 1) setState(() => qty--);
  }

  // [FUNGSI UTAMA] Proses Pembayaran
  Future<void> _prosesBayar() async {
    // Validasi Input
    if (_namaCtrl.text.isEmpty || _alamatCtrl.text.isEmpty || _noHpCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Mohon lengkapi semua data pengiriman")));
      return;
    }

    setState(() => isLoading = true);

    try {
      int sisaStock = stockTersedia - qty;

      // 1. Update Stok di Server (API) - Mode Silent (Tanpa Notif ke User Lain)
      await ApiService.editHarga(
        widget.item['id'].toString(), 
        {
          'jenis': widget.item['jenis'],
          'harga': widget.item['harga'],
          'stock': sisaStock.toString(),
          'tanggal': widget.item['tanggal'],
        }, 
        silent: true // Agar tidak spam notifikasi "Update Harga"
      );

      // 2. Simpan Data Pesanan ke Cloud Firestore (Agar Admin bisa lihat di Tab Notifikasi)
      final orderDataFirestore = {
        'jenis': widget.item['jenis'],
        'qty': qty,
        'total': totalBayar + biayaLayanan,
        'pembeli': _namaCtrl.text,
        'alamat': _alamatCtrl.text,
        'noHp': _noHpCtrl.text,
        'metode': selectedPayment,
        'tanggal': FieldValue.serverTimestamp(), // Waktu Server
        'status': 'Menunggu Konfirmasi'
      };
      
      await FirebaseFirestore.instance.collection('orders').add(orderDataFirestore);

      // 3. Kirim Notifikasi Khusus ke HP Admin (Topic: 'orders')
      await ApiService.sendOrderNotification(_namaCtrl.text, widget.item['jenis'], qty);

      // 4. Siapkan Data untuk dikembalikan ke Halaman Sebelumnya (untuk disimpan ke SQLite User)
      final orderDataLokal = {
        'jenis': widget.item['jenis'],
        'qty': qty,
        'total': totalBayar + biayaLayanan,
        'tanggal': DateTime.now(),
        'pembeli': _namaCtrl.text,
        'metode': selectedPayment
      };

      if (mounted) {
        // Tampilkan Dialog Sukses
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFFFFF8F0),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 80),
                const SizedBox(height: 16),
                const Text("Pembayaran Berhasil!", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF4A3B32))),
                const SizedBox(height: 8),
                Text("Terima kasih ${_namaCtrl.text},\nPesanan Anda telah masuk ke sistem kami.", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6F4E37), foregroundColor: Colors.white),
                    onPressed: () {
                      Navigator.pop(ctx); // Tutup Dialog
                      Navigator.pop(context, orderDataLokal); // Kembali ke Home/Cart bawa data
                    }, 
                    child: const Text("Selesai")
                  ),
                )
              ],
            ),
          )
        );
      }

    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Gagal memproses: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5F0), // Cream Background
      appBar: AppBar(
        title: const Text("Checkout"),
        backgroundColor: const Color(0xFFF9F5F0),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- 1. RINGKASAN ITEM ---
            const Text("Pesanan Anda", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A3B32))),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.brown.withOpacity(0.05), blurRadius: 10)]),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.coffee, size: 30, color: Color(0xFF8D6E63)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.item['jenis'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text("Rp $hargaSatuan / kg", style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  ),
                  // Counter Qty
                  Row(
                    children: [
                      _btnQty(Icons.remove, _kurangQty),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text("$qty", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      _btnQty(Icons.add, _tambahQty),
                    ],
                  )
                ],
              ),
            ),

            const SizedBox(height: 24),

            // --- 2. DATA PENGIRIMAN ---
            const Text("Alamat Pengiriman", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A3B32))),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  _inputField("Nama Penerima", Icons.person, _namaCtrl),
                  const SizedBox(height: 12),
                  _inputField("Nomor HP", Icons.phone, _noHpCtrl, type: TextInputType.phone),
                  const SizedBox(height: 12),
                  _inputField("Alamat Lengkap", Icons.location_on, _alamatCtrl, maxLines: 2),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // --- 3. METODE PEMBAYARAN ---
            const Text("Metode Pembayaran", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A3B32))),
            const SizedBox(height: 10),
            Column(
              children: [
                _paymentOption("Transfer Bank", Icons.account_balance),
                _paymentOption("E-Wallet (Dana/OVO)", Icons.account_balance_wallet),
                _paymentOption("COD (Bayar di Tempat)", Icons.local_shipping),
              ],
            ),
          ],
        ),
      ),

      // --- BOTTOM BAR (TOTAL & BAYAR) ---
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))]
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Subtotal", style: TextStyle(color: Colors.grey)),
                Text("Rp $totalBayar", style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Biaya Layanan", style: TextStyle(color: Colors.grey)),
                Text("Rp $biayaLayanan", style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Total Tagihan", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text("Rp ${totalBayar + biayaLayanan}", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Color(0xFF2E7D32))),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6F4E37),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0
                ),
                onPressed: isLoading ? null : _prosesBayar,
                child: isLoading 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("Bayar Sekarang", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }

  // --- WIDGET HELPER UI ---
  
  Widget _btnQty(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFEFEBE9), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 18, color: const Color(0xFF5D4037)),
      ),
    );
  }

  Widget _inputField(String label, IconData icon, TextEditingController ctrl, {TextInputType type = TextInputType.text, int maxLines = 1}) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFFBCAAA4)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        filled: true,
        fillColor: const Color(0xFFF9F5F0),
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16)
      ),
    );
  }

  Widget _paymentOption(String title, IconData icon) {
    bool isSelected = selectedPayment == title;
    return GestureDetector(
      onTap: () => setState(() => selectedPayment = title),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? const Color(0xFF6F4E37) : Colors.transparent, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1))]
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? const Color(0xFF6F4E37) : Colors.grey),
            const SizedBox(width: 12),
            Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: isSelected ? const Color(0xFF4A3B32) : Colors.grey[700])),
            const Spacer(),
            if (isSelected) const Icon(Icons.check_circle, color: Color(0xFF6F4E37), size: 20)
          ],
        ),
      ),
    );
  }
}