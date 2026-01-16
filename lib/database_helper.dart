// lib/database_helper.dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart' as path_provider;

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final directory = await path_provider.getApplicationDocumentsDirectory();
    final path = join(directory.path, 'petani.db');

    // Cek database (opsional, untuk debugging)
    if (await databaseExists(path)) {
      final tempDb = await openDatabase(path);
      print('=== DATABASE DITEMUKAN: Versi ${await tempDb.getVersion()} ===');
      await tempDb.close();
    }

    return await openDatabase(
      path,
      version: 10, // [FINAL VERSION]
      onCreate: (db, version) async {
        print('Membuat database baru versi $version');

        // 1. Tabel User (Petani)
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

        // 2. Tabel Cache Harga Kopi (Produk)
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

        // 3. Tabel Anggota (About Us)
        await db.execute('''
          CREATE TABLE anggota(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nama TEXT NOT NULL
          )
        ''');

        // 4. Tabel Keranjang (Per User)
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

        // 5. Tabel Riwayat Transaksi (Per User)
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

        // Insert Data Default Anggota
        final List<String> timKami = [
          'Jordanniel Saor Sihombing',
          'Fadillah Rasyd',
          'M.Alief Mufthi',
        ];
        for (var nama in timKami) {
          await db.insert('anggota', {'nama': nama});
        }
        print('Database v10 & Data Default berhasil dibuat.');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        print('Migrasi Database: v$oldVersion -> v$newVersion');

        // --- Migrasi Lama (v1 - v8) ---
        if (oldVersion < 2) {
          await db.execute('CREATE TABLE riwayat_harga(id INTEGER PRIMARY KEY AUTOINCREMENT, arabika TEXT, robusta TEXT, tanggal TEXT, updated_at TEXT NOT NULL)');
        }
        if (oldVersion < 3) {
           // (Logic skip untuk mempersingkat, intinya migrasi petani)
           await db.execute('DROP TABLE IF EXISTS petani');
           await db.execute('CREATE TABLE petani(id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT UNIQUE, nama TEXT, email TEXT UNIQUE, noHp TEXT, password TEXT)');
        }
        if (oldVersion < 4) {
           // Migrasi hapus password
           await db.execute('ALTER TABLE petani RENAME TO petani_old');
           await db.execute('CREATE TABLE petani(id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT UNIQUE, nama TEXT, email TEXT UNIQUE, noHp TEXT)');
           await db.execute('INSERT INTO petani (id, uid, nama, email, noHp) SELECT id, uid, nama, email, noHp FROM petani_old');
           await db.execute('DROP TABLE petani_old');
        }
        if (oldVersion < 5) {
           // Migrasi tabel harga baru
           await db.execute('DROP TABLE IF EXISTS riwayat_harga');
           await db.execute('CREATE TABLE riwayat_harga(id INTEGER PRIMARY KEY AUTOINCREMENT, jenis TEXT, harga TEXT, tanggal TEXT, stock TEXT, updated_at TEXT NOT NULL)');
        }
        if (oldVersion < 6) {
           await db.execute('DROP TABLE IF EXISTS anggota');
           await db.execute('CREATE TABLE anggota(id INTEGER PRIMARY KEY AUTOINCREMENT, nama TEXT NOT NULL)');
           final List<String> timKami = ['Jordanniel Saor Sihombing', 'Fadillah Rasyd', 'M.Alief Mufthi'];
           for (var nama in timKami) { await db.insert('anggota', {'nama': nama}); }
        }
        if (oldVersion < 8) {
           // Pastikan kolom role & foto_path ada
           final List<Map> cols = await db.rawQuery("PRAGMA table_info(petani)");
           final names = cols.map((c) => c['name'] as String).toList();
           if (!names.contains('role')) await db.execute("ALTER TABLE petani ADD COLUMN role TEXT DEFAULT 'user'");
           if (!names.contains('foto_path')) await db.execute("ALTER TABLE petani ADD COLUMN foto_path TEXT");
        }

        // --- Migrasi v9: Keranjang ---
        if (oldVersion < 9) {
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
          print('✓ Tabel Keranjang dibuat (v9)');
        }

        // --- Migrasi v10: Riwayat Transaksi ---
        if (oldVersion < 10) {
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
          print('✓ Tabel Riwayat Transaksi dibuat (v10)');
        }
      },
    );
  }

  // ================================
  // 1. OPERASI USER (PETANI)
  // ================================

  Future<int> insertPetani(Map<String, dynamic> petani) async {
    final db = await database;
    if (!petani.containsKey('uid') || petani['uid'] == null) throw Exception('UID wajib');
    return await db.insert('petani', petani, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> getPetaniByUid(String uid) async {
    final db = await database;
    final result = await db.query('petani', where: 'uid = ?', whereArgs: [uid]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<void> updateFotoProfil(String uid, String path) async {
    final db = await database;
    await db.update('petani', {'foto_path': path}, where: 'uid = ?', whereArgs: [uid]);
  }

  // ================================
  // 2. OPERASI PRODUK (RIWAYAT HARGA)
  // ================================

  Future<void> insertRiwayatHarga(Map<String, dynamic> data) async {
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
    final db = await database;
    final result = await db.query('riwayat_harga', orderBy: 'updated_at DESC', limit: 1);
    return result.isNotEmpty ? result.first : null;
  }

  // ================================
  // 3. OPERASI ANGGOTA (TIM)
  // ================================

  Future<int> updateAnggota(int id, String nama) async {
    final db = await database;
    return await db.update('anggota', {'nama': nama}, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getAllAnggota() async {
    final db = await database;
    return await db.query('anggota', orderBy: 'id ASC', limit: 3);
  }

  Future<void> initAnggotaDefault() async {
    final db = await database;
    final cek = await getAllAnggota();
    if (cek.isEmpty) {
      final List<String> tim = ['Jordanniel Saor Sihombing', 'Fadillah Rasyd', 'M.Alief Mufthi'];
      for (var nama in tim) { await db.insert('anggota', {'nama': nama}); }
    }
  }

  // ================================
  // 4. OPERASI KERANJANG (CART)
  // ================================

  Future<void> tambahKeKeranjang(Map<String, dynamic> item) async {
    final db = await database;
    // Cek duplikasi item
    final cek = await db.query(
      'keranjang',
      where: 'uid = ? AND id_barang = ?',
      whereArgs: [item['uid'], item['id_barang']],
    );

    if (cek.isNotEmpty) {
      // Jika ada, update qty (+1)
      int currentQty = int.parse(cek.first['qty'].toString());
      int stockTersedia = int.parse(cek.first['stock'].toString());
      
      if (currentQty < stockTersedia) {
        await db.update('keranjang', {'qty': currentQty + 1}, where: 'id = ?', whereArgs: [cek.first['id']]);
      }
    } else {
      // Jika baru, insert
      await db.insert('keranjang', item, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<List<Map<String, dynamic>>> getKeranjang(String uid) async {
    final db = await database;
    return await db.query('keranjang', where: 'uid = ?', orderBy: 'id DESC', whereArgs: [uid]);
  }

  Future<void> updateQtyKeranjang(int id, int newQty) async {
    final db = await database;
    await db.update('keranjang', {'qty': newQty}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> hapusItemKeranjang(int id) async {
    final db = await database;
    await db.delete('keranjang', where: 'id = ?', whereArgs: [id]);
  }

  // ================================
  // 5. OPERASI RIWAYAT TRANSAKSI
  // ================================

  Future<void> tambahRiwayat(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('riwayat_transaksi', data);
  }

  Future<List<Map<String, dynamic>>> getRiwayat(String uid) async {
    final db = await database;
    return await db.query('riwayat_transaksi', where: 'uid = ?', orderBy: 'id DESC', whereArgs: [uid]);
  }
}