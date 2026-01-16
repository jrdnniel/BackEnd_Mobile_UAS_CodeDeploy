// lib/about_page.dart
import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../language_helper.dart'; 

class AboutPage extends StatefulWidget {
  // [PERBAIKAN] Hapus parameter selectedLang agar sinkron dengan Home
  const AboutPage({super.key}); 

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  List<Map<String, dynamic>> anggota = [];
  bool isLoading = true;

  // [PERBAIKAN] Gunakan Helper Global, tidak perlu widget.selectedLang lagi
  String t(String key) => LanguageHelper.t(key);

  @override
  void initState() {
    super.initState();
    _loadAnggota();
  }

  Future<void> _loadAnggota() async {
    setState(() => isLoading = true);
    final db = DatabaseHelper();
    await db.initAnggotaDefault(); 
    final data = await db.getAllAnggota();
    setState(() {
       anggota = data.take(3).toList();
      isLoading = false;
    });
  }

  Future<void> _editNama(int id, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('edit_name_title')),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: t('label_name'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false), 
            child: Text(t('cancel'))
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('save')),
          ),
        ],
      ),
    );

    if (result == true) {
      final newName = controller.text.trim();
      if (newName.isNotEmpty) {
        await DatabaseHelper().updateAnggota(id, newName);
        _loadAnggota();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t('success_update')), backgroundColor: Colors.green),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('about_title')),
        backgroundColor: Colors.brown,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.coffee, size: 60, color: Colors.brown),
                    const SizedBox(height: 12),
                    const Text(
                      'Kopi Pintar',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.brown),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t('app_desc'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: Colors.brown),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              t('dev_team'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.brown),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator(color: Colors.brown))
                  : anggota.isEmpty
                      ? Center(child: Text(t('no_members')))
                      : ListView.builder(
                          itemCount: anggota.length,
                          itemBuilder: (context, index) {
                            final item = anggota[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              elevation: 2,
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.brown.shade100,
                                  child: Text(
                                    item['nama'][0].toUpperCase(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.brown),
                                  ),
                                ),
                                title: Text(
                                  item['nama'],
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                  onPressed: () => _editNama(item['id'], item['nama']),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}