// lib/login_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // [BARU] Import Firestore
import 'package:shared_preferences/shared_preferences.dart';
import '../database_helper.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  // Cek apakah sudah login sebelumnya
  Future<void> _checkLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString('username');
    final user = FirebaseAuth.instance.currentUser;

    if (username != null && user != null) {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 1. Login dengan Firebase Auth
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final uid = credential.user!.uid;
      
      // 2. [BARU] AMBIL DATA ASLI DARI CLOUD FIRESTORE
      // Kita cek data 'resmi' di server, bukan hanya di SQLite
      String roleCloud = 'user'; // Default jika offline/gagal ambil
      String namaCloud = credential.user!.displayName ?? 'Petani';
      String hpCloud = '';

      try {
        DocumentSnapshot userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        
        if (userDoc.exists) {
          Map<String, dynamic> data = userDoc.data() as Map<String, dynamic>;
          roleCloud = data['role'] ?? 'user';
          namaCloud = data['nama'] ?? namaCloud;
          hpCloud = data['noHp'] ?? '';
          print("Data Firestore ditemukan: Role = $roleCloud");
        } else {
          print("Data Firestore tidak ditemukan untuk UID ini.");
        }
      } catch (e) {
        print("Gagal ambil data Firestore (mungkin offline): $e");
        // Jika gagal, nanti akan pakai data SQLite yang ada atau default
      }
  
      // 3. Update/Simpan ke SQLite (Agar sinkron dengan Cloud)
      final dbHelper = DatabaseHelper();
      
      // Kita insert/replace data lokal dengan data terbaru dari Cloud
      await dbHelper.insertPetani({
        'uid': uid,
        'nama': namaCloud,
        'email': _emailController.text.trim(),
        'noHp': hpCloud,
        'role': roleCloud,    // <-- PENTING: Role diambil dari Cloud
        'foto_path': '',      // Kosongkan path foto lokal karena pindah device
      });

      // 4. Simpan Session ke SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('username', namaCloud);
      await prefs.setString('role', roleCloud); // Session akan simpan role yang benar

      // 5. Pindah ke Home
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Login berhasil!'), backgroundColor: Colors.green),
        );
        Navigator.pushReplacementNamed(context, '/home');
      }

    } on FirebaseAuthException catch (e) {
      String message = 'Login gagal';
      if (e.code == 'user-not-found') message = 'Email belum terdaftar';
      else if (e.code == 'wrong-password') message = 'Password salah';
      else if (e.code == 'invalid-email') message = 'Format email tidak valid';
      else if (e.code == 'user-disabled') message = 'Akun dinonaktifkan';
      else if (e.code == 'too-many-requests') message = 'Terlalu banyak percobaan. Coba lagi nanti.';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3E5AB),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Icon(Icons.coffee, size: 80, color: Colors.brown),
                const SizedBox(height: 16),
                const Text(
                  'Kopi Pintar',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.brown),
                ),
                const SizedBox(height: 32),
                Card(
                  elevation: 6,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.email),
                          ),
                          validator: (v) => v!.contains('@') ? null : 'Email tidak valid',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.lock),
                          ),
                          validator: (v) => v!.length >= 6 ? null : 'Min. 6 karakter',
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isLoading ? null : _login,
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Icon(Icons.login),
                            label: Text(_isLoading ? 'Loading...' : 'Login'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.brown,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => Navigator.pushNamed(context, '/register'),
                          child: const Text('Belum punya akun? Daftar di sini'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}