import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class MateriaisInventarioScreen extends StatefulWidget {
  const MateriaisInventarioScreen({super.key});

  @override
  State<MateriaisInventarioScreen> createState() => _MateriaisInventarioScreenState();
}

class _MateriaisInventarioScreenState extends State<MateriaisInventarioScreen> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  Future<void> _adicionarOuEditarMaterial({DocumentSnapshot? material}) async {
    final nomeController = TextEditingController(text: material?['nome']);
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(material == null ? 'Adicionar Material' : 'Editar Material'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nomeController,
                  decoration: const InputDecoration(labelText: 'Nome do Material'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(context).pop({
                    'nome': nomeController.text.trim(),
                  });
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

    if (result == null || !mounted) return;

    try {
      final data = {
        'uid': uid,
        'nome': result['nome'],
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (material == null) {
        await FirebaseFirestore.instance.collection('materiais').add({...data, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await material.reference.update(data);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar material: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _excluirMaterial(DocumentSnapshot material) async {
    // IMPORTANTE: Em sistemas ERP, a exclusão física deve ser evitada se houver dependências históricas. 
    // TODO: Implementar soft-delete ou validação de integridade referencial antes de permitir a exclusão.
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Exclusão'),
        content: Text('Tem certeza que deseja excluir o material "${material['nome']}" do seu catálogo?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Excluir', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await material.reference.delete();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (uid == null) return Scaffold(appBar: AppBar(title: const Text('Meus Materiais')), body: const Center(child: Text('Usuário não autenticado.')));

    final query = FirebaseFirestore.instance.collection('materiais').where('uid', isEqualTo: uid).orderBy('nome');

    return Scaffold(
      appBar: AppBar(title: const Text('Meus Materiais')),
      body: StreamBuilder<QuerySnapshot>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
          final materiais = snapshot.data?.docs ?? [];
          if (materiais.isEmpty) return const Center(child: Text('Nenhum material cadastrado.\nToque em "+" para adicionar.', textAlign: TextAlign.center));

          return ListView.separated(
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemCount: materiais.length,
            itemBuilder: (context, index) {
              final materialDoc = materiais[index];
              final data = materialDoc.data() as Map<String, dynamic>;
              final nome = data['nome'] ?? 'Material sem nome';

              return ListTile(
                title: Text(nome),
                subtitle: const Text('Gerencie o preço ao alocar na obra'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit_outlined, color: Colors.blueGrey), onPressed: () => _adicionarOuEditarMaterial(material: materialDoc), tooltip: 'Editar'),
                  IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => _excluirMaterial(materialDoc), tooltip: 'Excluir'),
                ]),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(onPressed: _adicionarOuEditarMaterial, tooltip: 'Adicionar Material', child: const Icon(Icons.add)),
    );
  }
}
