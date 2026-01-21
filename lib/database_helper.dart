// lib/database_helper.dart
import 'dart:convert'; // Untuk encode/decode JSON (Web)
import 'package:flutter/foundation.dart'; // Untuk cek kIsWeb
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:shared_preferences/shared_preferences.dart'; // Pengganti SQLite di Web

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (kIsWeb) {
      throw Exception("SQLite tidak didukung di Web. Gunakan SharedPreferences.");
    }
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final directory = await path_provider.getApplicationDocumentsDirectory();
    final path = join(directory.path, 'petani.db');

    return await openDatabase(
      path,
      version: 10,
      onCreate: (db, version) async {
        // Pembuatan Tabel
        await db.execute('''
          CREATE TABLE petani(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT UNIQUE NOT NULL,
            nama TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            noHp TEXT,
            role TEXT DEFAULT 'user',
            foto_path TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE riwayat_harga(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            jenis TEXT,
            harga TEXT,
            tanggal TEXT,
            stock TEXT,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE anggota(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nama TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE keranjang(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT NOT NULL,
            id_barang TEXT,
            jenis TEXT,
            harga INTEGER,
            stock INTEGER,
            qty INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE riwayat_transaksi(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT NOT NULL,
            jenis TEXT,
            total INTEGER,
            tanggal TEXT,
            pembeli TEXT,
            metode TEXT
          )
        ''');
        
        // Data Awal Anggota
        final List<String> timKami = ['Jordanniel Saor Sihombing', 'Fadillah Rasyd', 'M.Alief Mufthi'];
        for (var nama in timKami) {
          await db.insert('anggota', {'nama': nama});
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
         // Logic upgrade jika diperlukan
      },
    );
  }

  // ================================
  // HELPER KHUSUS WEB
  // ================================
  Future<List<Map<String, dynamic>>> _getWebList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString(key);
    if (jsonString == null) return [];
    return List<Map<String, dynamic>>.from(json.decode(jsonString));
  }

  Future<void> _saveWebList(String key, List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, json.encode(list));
  }

  // ================================
  // 1. OPERASI USER (PETANI)
  // ================================
  Future<int> insertPetani(Map<String, dynamic> petani) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('web_user_session', json.encode(petani));
      return 1;
    }
    final db = await database;
    return await db.insert('petani', petani, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> getPetaniByUid(String uid) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final String? data = prefs.getString('web_user_session');
      if (data != null) {
        final Map<String, dynamic> user = json.decode(data);
        if (user['uid'] == uid) return user;
      }
      return null;
    }
    final db = await database;
    final result = await db.query('petani', where: 'uid = ?', whereArgs: [uid]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<void> updateFotoProfil(String uid, String path) async {
    if (kIsWeb) return; 
    final db = await database;
    await db.update('petani', {'foto_path': path}, where: 'uid = ?', whereArgs: [uid]);
  }

  // ================================
  // 2. OPERASI PRODUK (RIWAYAT HARGA)
  // ================================
  Future<void> insertRiwayatHarga(Map<String, dynamic> data) async {
    if (kIsWeb) return; 
    final db = await database;
    final row = {
      'jenis': data['jenis']?.toString(),
      'harga': data['harga']?.toString(),
      'tanggal': data['tanggal']?.toString(),
      'stock': data['stock']?.toString(),
      'updated_at': DateTime.now().toIso8601String(),
    };
    await db.insert('riwayat_harga', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> getHargaTerbaruLokal() async {
    if (kIsWeb) return null; 
    final db = await database;
    final result = await db.query('riwayat_harga', orderBy: 'updated_at DESC', limit: 1);
    return result.isNotEmpty ? result.first : null;
  }

  // ================================
  // 3. OPERASI ANGGOTA (TIM) [DIPERBAIKI]
  // ================================
  
  // Method untuk mengambil data anggota (support Web & Mobile)
  Future<List<Map<String, dynamic>>> getAllAnggota() async {
    if (kIsWeb) {
      // Cek apakah sudah ada data editan di cache?
      final prefs = await SharedPreferences.getInstance();
      String? jsonString = prefs.getString('web_anggota_list');
      
      if (jsonString != null) {
        return List<Map<String, dynamic>>.from(json.decode(jsonString));
      }

      // Jika belum ada, kembalikan default (dengan ID agar tidak error di AboutPage)
      return [
        {'id': 1, 'nama': 'Jordanniel Saor Sihombing'},
        {'id': 2, 'nama': 'Fadillah Rasyd'},
        {'id': 3, 'nama': 'M.Alief Mufthi'}
      ];
    }
    
    // Logic Mobile (SQLite)
    final db = await database;
    return await db.query('anggota', orderBy: 'id ASC', limit: 3);
  }

  // [METHOD YANG HILANG SEBELUMNYA]
  Future<int> updateAnggota(int id, String nama) async {
    if (kIsWeb) {
      // Ambil list saat ini
      List<Map<String, dynamic>> currentList = await getAllAnggota();
      
      // Cari index berdasarkan ID
      int index = currentList.indexWhere((item) => item['id'] == id);
      
      if (index != -1) {
        // Update nama
        currentList[index]['nama'] = nama;
        
        // Simpan perubahan ke SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('web_anggota_list', json.encode(currentList));
        return 1; // Sukses
      }
      return 0; // Gagal
    }

    // Logic Mobile (SQLite)
    final db = await database;
    return await db.update('anggota', {'nama': nama}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> initAnggotaDefault() async {
    if (kIsWeb) return;
    // Mobile logic handled in onCreate
  }

  // ================================
  // 4. OPERASI KERANJANG (CART)
  // ================================
  Future<void> tambahKeKeranjang(Map<String, dynamic> item) async {
    if (kIsWeb) {
      List<Map<String, dynamic>> cart = await _getWebList('web_cart_${item['uid']}');
      int index = cart.indexWhere((element) => element['id_barang'] == item['id_barang']);
      
      if (index != -1) {
        int currentQty = int.parse(cart[index]['qty'].toString());
        int stock = int.parse(cart[index]['stock'].toString());
        if (currentQty < stock) cart[index]['qty'] = currentQty + 1;
      } else {
        item['id'] = DateTime.now().millisecondsSinceEpoch;
        cart.add(item);
      }
      await _saveWebList('web_cart_${item['uid']}', cart);
      return;
    }

    final db = await database;
    final cek = await db.query('keranjang', where: 'uid = ? AND id_barang = ?', whereArgs: [item['uid'], item['id_barang']]);
    if (cek.isNotEmpty) {
      int currentQty = int.parse(cek.first['qty'].toString());
      int stockTersedia = int.parse(cek.first['stock'].toString());
      if (currentQty < stockTersedia) {
        await db.update('keranjang', {'qty': currentQty + 1}, where: 'id = ?', whereArgs: [cek.first['id']]);
      }
    } else {
      await db.insert('keranjang', item, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<List<Map<String, dynamic>>> getKeranjang(String uid) async {
    if (kIsWeb) return await _getWebList('web_cart_$uid');
    final db = await database;
    return await db.query('keranjang', where: 'uid = ?', orderBy: 'id DESC', whereArgs: [uid]);
  }

  Future<void> updateQtyKeranjang(int id, int newQty) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      String? userSession = prefs.getString('web_user_session');
      if (userSession != null) {
         String uid = json.decode(userSession)['uid'];
         List<Map<String, dynamic>> cart = await _getWebList('web_cart_$uid');
         int index = cart.indexWhere((e) => e['id'] == id);
         if (index != -1) {
           cart[index]['qty'] = newQty;
           await _saveWebList('web_cart_$uid', cart);
         }
      }
      return;
    }
    final db = await database;
    await db.update('keranjang', {'qty': newQty}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> hapusItemKeranjang(int id) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      String? userSession = prefs.getString('web_user_session');
      if (userSession != null) {
         String uid = json.decode(userSession)['uid'];
         List<Map<String, dynamic>> cart = await _getWebList('web_cart_$uid');
         cart.removeWhere((e) => e['id'] == id);
         await _saveWebList('web_cart_$uid', cart);
      }
      return;
    }
    final db = await database;
    await db.delete('keranjang', where: 'id = ?', whereArgs: [id]);
  }

  // ================================
  // 5. OPERASI RIWAYAT TRANSAKSI
  // ================================
  Future<void> tambahRiwayat(Map<String, dynamic> data) async {
    if (kIsWeb) {
      List<Map<String, dynamic>> history = await _getWebList('web_history_${data['uid']}');
      data['id'] = DateTime.now().millisecondsSinceEpoch;
      history.add(data);
      await _saveWebList('web_history_${data['uid']}', history);
      return;
    }
    final db = await database;
    await db.insert('riwayat_transaksi', data);
  }

  Future<List<Map<String, dynamic>>> getRiwayat(String uid) async {
    if (kIsWeb) return await _getWebList('web_history_$uid');
    final db = await database;
    return await db.query('riwayat_transaksi', where: 'uid = ?', orderBy: 'id DESC', whereArgs: [uid]);
  }
}