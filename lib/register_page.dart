// lib/register_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // [BARU] Import Firestore
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database_helper.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _noHpController = TextEditingController();
  final _passwordController = TextEditingController();
  
  // State Variables
  bool _setujuTerms = false;
  bool _isLoading = false;
  String _selectedRole = 'user'; // Default role

  Future<void> _register() async {
    if (!_formKey.currentState!.validate() || !_setujuTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap lengkapi form dan setujui syarat'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Buat Akun di Firebase Auth
      UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      String uid = userCredential.user!.uid;
      String nama = _namaController.text.trim();
      String email = _emailController.text.trim();
      String noHp = _noHpController.text.trim();

      // 2. [PENTING] Simpan Data User + Role ke Cloud Firestore
      // Ini yang membuat data bisa diakses dari HP lain
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'nama': nama,
        'email': email,
        'noHp': noHp,
        'role': _selectedRole, // Role Admin/User disimpan di Cloud
        'created_at': FieldValue.serverTimestamp(),
      });

      // 3. Simpan Data ke SQLite (Cache Lokal)
      final petaniData = {
        'uid': uid,
        'nama': nama,
        'email': email,
        'noHp': noHp,
        'role': _selectedRole,
        'foto_path': '', // Default kosong
      };
      
      await DatabaseHelper().insertPetani(petaniData);

      // 4. Simpan Session Sementara
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('username', nama);
      await prefs.setString('role', _selectedRole);

      // 5. Analytics Log
      await FirebaseAnalytics.instance.logSignUp(signUpMethod: 'email');

      // 6. Logout agar user melakukan Login ulang (Best Practice)
      await FirebaseAuth.instance.signOut();

      // 7. Sukses
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registrasi berhasil! Silakan login'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        // Kembali ke halaman login
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/login',
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Registrasi gagal';
      if (e.code == 'email-already-in-use') {
        message = 'Email sudah terdaftar';
      } else if (e.code == 'weak-password') {
        message = 'Password minimal 6 karakter';
      } else if (e.code == 'invalid-email') {
        message = 'Email tidak valid';
      }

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
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE0C8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE0C8),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.brown),
          onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
        ),
        title: const Text('Registrasi', style: TextStyle(color: Colors.brown)),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Icon(Icons.app_registration, size: 80, color: Colors.brown),
                const SizedBox(height: 20),

                const Text(
                  'Data Diri',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.brown),
                ),
                const SizedBox(height: 20),

                Card(
                  elevation: 6,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _namaController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Lengkap',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.email),
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => v!.contains('@') ? null : 'Email tidak valid',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _noHpController,
                          decoration: const InputDecoration(
                            labelText: 'Nomor HP',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.phone),
                          ),
                          keyboardType: TextInputType.phone,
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
                        const SizedBox(height: 20),
                        
                        // === BAGIAN PILIHAN ROLE ===
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text("Daftar Sebagai:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.brown)),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text('Petani', style: TextStyle(fontSize: 14)),
                                value: 'user',
                                groupValue: _selectedRole,
                                activeColor: Colors.brown,
                                onChanged: (v) => setState(() => _selectedRole = v!),
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text('Admin', style: TextStyle(fontSize: 14)),
                                value: 'admin',
                                groupValue: _selectedRole,
                                activeColor: Colors.red,
                                onChanged: (v) => setState(() => _selectedRole = v!),
                              ),
                            ),
                          ],
                        ),

                        const Divider(),
                        CheckboxListTile(
                          title: const Text('Saya menyetujui syarat dan ketentuan'),
                          value: _setujuTerms,
                          activeColor: Colors.brown,
                          onChanged: (v) => setState(() => _setujuTerms = v!),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _register,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.brown,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text('Daftar', style: TextStyle(fontSize: 16)),
                          ),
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
    _namaController.dispose();
    _emailController.dispose();
    _noHpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}