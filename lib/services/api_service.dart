// lib/services/api_service.dart
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:googleapis_auth/auth_io.dart'; 
import '../database_helper.dart';

class ApiService {
  static const String _baseUrl = 'https://6909cfa01a446bb9cc201bfc.mockapi.io/api/v1';
  static const String _endpoint = '$_baseUrl/harga-kopi-v2';

  // ID Project & Service Account (Sesuai data Anda)
  static const String _projectId = 'petani-kopi-app'; 
  static final Map<String, dynamic> _serviceAccountJson = {
    "type": "service_account",
    "project_id": "petani-kopi-app",
    "private_key_id": "b9becc15f4702cdc1c9615c9a79b6ab4a845204e",
    "private_key": "-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDjL+zNFYgNJPgN\nxqqa2jhcEWzRn1/OOMu8F5jE3YSz1XUNbraQUbCvVp6cDfb/ixIJBoAa73h4jU7r\nK4XBOoYzJG+akASukTtuq6b4ioJeMlBQsspa+H2ljhfa1Pd+qmUrWDdcCGWcn2F4\njZ81oqEXX92zqVoJc2VyOxfAoXhP37yGt4TVP0cnpDSVjX2kUVnSg4LIhZGTyaPg\nFibYJouNN7/y29tEQ3ZbvYrQssDt6FkMl01kw2ZvDCYx60vlb0OEO98r5CBRRsnP\nTYRhGYoMBDC9M5EHkNKllRsTYgG2rNm3tgL7DOg2k7KNyNMgBwnru0/ik3JtC0+m\noA0qakMnAgMBAAECggEAMUkg1J7yrHNUMtzh/wUPS/3lvxYVmS3eGPh/hlnOI5tP\nsPHPPkDSlT8z2oP3DRoU+AtGeFFyL6jsMX14H2K8YVTqtzu+IEbWf1xStUGLJbdB\nkDgxSQn2bBeG2kzwQjTiDMSvAdK6hH9ZDGeg3ehhjSoZdRPsufckT2M9dGczLBRj\ndSjTXCUQleJIBORlOhMgrYUti2AM8dFVcfk8I0YrlJJWDrbHRSS/hQ8bW5w6Zj4c\n65X2QP+6T/9p7KWMm4/mbppuw07EkegVTFheN8A8jtO049yq8kuESEoOBUuhUvPd\nAGbg6KO80/53iXHulMMMS9Fuwj6axKXSzKQoBPQe7QKBgQDxxnvxcD4mvmfEHMnH\neyoM/WTUzi1f2AwkU1HjCZMl81oqc//E42GQtJaCaPRRJyvliStYcUtOzzwjSX4g\nGbMsdKcJnWEWSlA9rLU9iP5LwhPL1hxgKSkZw3SPu1kVd9QLElswLhiCsPSiRKXU\neAuvnuV4Z0u+cMERqMJsSHC2FQKBgQDwjbiJcmAMy2Oapco8kSG0aMMwp8RzD7le\nwWUXnr8QYiXG0CH1vCnT+XuHAqgi1ArWWoXzjBsqtOAeffLVeSHVPW1SjxHK8vlD\nOu+YeN1XmqVlNSLvKmZqVfHLkuuybUNQOuxw8mChjwh88cEWNqitX4V6yuetTP28\nVxqqc27/SwKBgEiZQBhkitUZcZEqz9AthJf38rIP4wIXnrW9qyYQdvX7V8TNpiyZ\n1m8cOuGX4F0J9R1sje51vpZAlh9Gby/2Z53evVWew0ttLyEF3jpHC4z2DvmzJjwd\nv/CzhymtqPdQTwSwE1+pR8Tem+ap1F2zWlb20JLR+aWKt/60fQUEz4ttAoGBAMaq\ndMZnBHZsn0VAOQbOYcSqZNHRLIhOayybkg7w1yEDvek1SWa2UOE1ANTe19dzwcOI\nHWqnwmQB37qvEBdHpC6FPb1aVTqEcmIY0XneEAdiu8gbG0/kd5LIihozq56/aEFh\neJZLRo0HIN53lpzu5V3SLt3bp3zTwhaC5Y3yKbCDAoGBAPBexLbUxHKpnmBSWZev\ngmuZyeQQlsJ2ED+AC5h6kRmL+lkEup5nP9ZKcPUsEbHyMbNeJ96gI21O0j49ZjzY\nOMK3J6j5ozPe0Z/vD0/prmfzlUYTKYYZ2/myPUFAv9XUGgIKSGDJBt+IlJyNAuqB\nC1F1rE6t7YeKLvlj4uk4Qg3L\n-----END PRIVATE KEY-----\n",
    "client_email": "firebase-adminsdk-fbsvc@petani-kopi-app.iam.gserviceaccount.com",
    "client_id": "110831163951629456182",
    "auth_uri": "https://accounts.google.com/o/oauth2/auth",
    "token_uri": "https://oauth2.googleapis.com/token",
    "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
    "client_x509_cert_url": "https://www.googleapis.com/robot/v1/metadata/x509/firebase-adminsdk-fbsvc%40petani-kopi-app.iam.gserviceaccount.com",
    "universe_domain": "googleapis.com"
  };

  static final _streamController = StreamController<List<Map<String, dynamic>>>.broadcast();
  static Stream<List<Map<String, dynamic>>> get stream => _streamController.stream;

  static Stream<List<Map<String, dynamic>>> streamDaftarHarga() {
     _refresh(); 
     Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
     return _streamController.stream;
  }

  static Future<void> _refresh() async {
    try {
      final response = await http.get(Uri.parse(_endpoint)).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        for (var item in data) { await DatabaseHelper().insertRiwayatHarga(item); }
        _streamController.add(data.cast<Map<String, dynamic>>().map((e) => {...e, 'source': 'online'}).toList());
      }
    } catch (e) {
       final lokal = await DatabaseHelper().getHargaTerbaruLokal();
       if (lokal != null) { _streamController.add([ {...lokal, 'source': 'lokal'} ]); }
       else { _streamController.add([ {'error': e.toString(), 'source': 'error'} ]); }
    }
  }

  // === FUNGSI KIRIM NOTIFIKASI UMUM (Topik: updates) ===
  static Future<void> sendPushNotification(String title, String body) async {
    try {
      final accountCredentials = ServiceAccountCredentials.fromJson(_serviceAccountJson);
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
      final authClient = await clientViaServiceAccount(accountCredentials, scopes);

      final response = await authClient.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/$_projectId/messages:send'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': {
            'topic': 'updates', 
            'notification': {
              'title': title,
              'body': body,
            },
            'data': {
              'click_action': 'FLUTTER_NOTIFICATION_CLICK',
              'status': 'done'
            }
          }
        }),
      );

      if (response.statusCode == 200) {
        print("✅ Notifikasi 'updates' berhasil dikirim");
      } else {
        print("❌ Gagal kirim notifikasi: ${response.body}");
      }
      authClient.close();
    } catch (e) {
      print("❌ Error Fatal FCM: $e");
    }
  }

  // === [BARU] FUNGSI NOTIFIKASI ORDER KHUSUS ADMIN (Topik: orders) ===
  static Future<void> sendOrderNotification(String pembeli, String jenis, int qty) async {
    try {
      final accountCredentials = ServiceAccountCredentials.fromJson(_serviceAccountJson);
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
      final authClient = await clientViaServiceAccount(accountCredentials, scopes);

      final response = await authClient.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/$_projectId/messages:send'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': {
            'topic': 'orders', // KHUSUS ADMIN
            'notification': {
              'title': 'Pesanan Baru Masuk! 💰',
              'body': '$pembeli membeli $qty kg $jenis',
            },
            'data': {
              'click_action': 'FLUTTER_NOTIFICATION_CLICK',
              'status': 'new_order'
            }
          }
        }),
      );

      if (response.statusCode == 200) {
        print("✅ Notifikasi Order ke Admin berhasil dikirim");
      }
      authClient.close();
    } catch (e) {
      print("❌ Gagal kirim notif order: $e");
    }
  }

  // === CRUD Functions ===
  
  static Future<Map<String, dynamic>> tambahHarga(Map<String, dynamic> data) async {
    final response = await http.post(Uri.parse(_endpoint), headers: {'Content-Type': 'application/json'}, body: json.encode(data));
    if (response.statusCode == 201) {
        final newItem = json.decode(response.body);
        await DatabaseHelper().insertRiwayatHarga(newItem); 
        await _refresh();
        
        // [TRIGGER] Notifikasi Produk Baru
        await sendPushNotification(
          "Kopi Baru Tersedia! ☕", 
          "${data['jenis']} kini tersedia seharga Rp ${data['harga']}."
        );
        
        return {...newItem, 'source': 'online'};
    }
    throw Exception('Gagal tambah: ${response.statusCode}');
  }

  // [MODIFIKASI] editHarga dengan parameter 'silent'
  static Future<Map<String, dynamic>> editHarga(String id, Map<String, dynamic> data, {bool silent = false}) async {
    final response = await http.put(Uri.parse('$_endpoint/$id'), headers: {'Content-Type': 'application/json'}, body: json.encode(data));
    if (response.statusCode == 200) {
        final updatedItem = json.decode(response.body);
        await DatabaseHelper().insertRiwayatHarga(updatedItem);
        await _refresh();
        
        // [MODIFIKASI] Hanya kirim notifikasi jika TIDAK silent
        if (!silent) {
          await sendPushNotification(
            "Update: ${data['jenis']} 🔔", 
            "Harga Terbaru: Rp ${data['harga']} | Stok Tersedia: ${data['stock']} kg"
          );
        }
        
        return {...updatedItem, 'source': 'online'};
    }
    throw Exception('Gagal edit: ${response.statusCode}');
  }

  static Future<void> hapusHarga(String id) async {
    final response = await http.delete(Uri.parse('$_endpoint/$id'));
    if (response.statusCode == 200 || response.statusCode == 204) {
        await _refresh();
        
        // [TRIGGER] Notifikasi Hapus
        await sendPushNotification(
          "Info Kopi", 
          "Salah satu varian kopi telah habis/dihapus dari daftar."
        );
        return;
    }
    throw Exception('Gagal hapus: ${response.statusCode}');
  }
  
  static Future<void> refreshHargaKopi() async => await _refresh();
}