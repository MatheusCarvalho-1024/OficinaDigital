import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FerramentasInventarioScreen extends StatefulWidget {
  const FerramentasInventarioScreen({super.key});

  @override
  State<FerramentasInventarioScreen> createState() => _FerramentasInventarioScreenState();
}

class _FerramentasInventarioScreenState extends State<FerramentasInventarioScreen> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  Future<void> _adicionarOuEditarFerramenta({DocumentSnapshot? ferramenta}) async {
    final nomeController = TextEditingController(text: ferramenta?['nome']);
    final quantidadeController = TextEditingController(text: ferramenta?['quantidadeTotal']?.toString());
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(ferramenta == null ? 'Adicionar Ferramenta' : 'Editar Ferramenta'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nomeController,
                  decoration: const InputDecoration(labelText: 'Nome da Ferramenta'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: quantidadeController,
                  decoration: const InputDecoration(labelText: 'Quantidade Total'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Campo obrigatório';
                    if (int.tryParse(v) == null || int.parse(v) <= 0) {
                      return 'Insira um número válido maior que zero';
                    }
                    return null;
                  },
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
                    'quantidadeTotal': int.parse(quantidadeController.text),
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
        'quantidadeTotal': result['quantidadeTotal'],
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (ferramenta == null) {
        await FirebaseFirestore.instance.collection('ferramentas').add({
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ferramenta.reference.update(data);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar ferramenta: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _excluirFerramenta(DocumentSnapshot ferramenta) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Exclusão'),
        content: Text('Tem certeza que deseja excluir a ferramenta "${ferramenta['nome']}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await ferramenta.reference.delete();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Minhas Ferramentas')),
        body: const Center(child: Text('Usuário não autenticado.')),
      );
    }

    final query = FirebaseFirestore.instance.collection('ferramentas').where('uid', isEqualTo: uid).orderBy('nome');

    // O uso de collectionGroup é uma técnica poderosa para buscar dados em subcoleções de forma agregada.
    // ATENÇÃO: Requer a criação manual de índices compostos no console do Firebase.
    final emUsoQuery = FirebaseFirestore.instance.collectionGroup('ferramentas_obra').where('uid', isEqualTo: uid).where('status', isEqualTo: 'levada');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas Ferramentas'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: emUsoQuery.snapshots(),
        builder: (context, emUsoSnapshot) {
          if (emUsoSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (emUsoSnapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text('Ocorreu um erro ao buscar ferramentas em uso. Provavelmente falta um índice no Firestore.\n\nErro: ${emUsoSnapshot.error}', textAlign: TextAlign.center),
            ));
          }

          final Map<String, int> emUsoMap = {};
          if (emUsoSnapshot.hasData) {
            for (var doc in emUsoSnapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              final toolId = data['ferramentaId'] as String;
              final quantity = data['quantidadeLevada'] as int;
              emUsoMap.update(toolId, (value) => value + quantity, ifAbsent: () => quantity);
            }
          }

          return StreamBuilder<QuerySnapshot>(
            stream: query.snapshots(),
            builder: (context, inventarioSnapshot) {
              if (inventarioSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (inventarioSnapshot.hasError) {
                return Center(child: Text('Erro: ${inventarioSnapshot.error}'));
              }

              final ferramentas = inventarioSnapshot.data?.docs ?? [];
              if (ferramentas.isEmpty) {
                return const Center(
                  child: Text('Nenhuma ferramenta cadastrada.\nToque em "+" para adicionar a primeira.', textAlign: TextAlign.center),
                );
              }

              return ListView.separated(
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemCount: ferramentas.length,
                itemBuilder: (context, index) {
                  final ferramentaDoc = ferramentas[index];
                  final data = ferramentaDoc.data() as Map<String, dynamic>;
                  final nome = data['nome'] ?? 'Sem nome';
                  final total = data['quantidadeTotal'] ?? 0;
                  final emUso = emUsoMap[ferramentaDoc.id] ?? 0;
                  final disponivel = total - emUso;

                  return ListTile(
                    title: Text(nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: _buildSubtitle(total, emUso, disponivel),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, color: Colors.blueGrey),
                          onPressed: () => _adicionarOuEditarFerramenta(ferramenta: ferramentaDoc),
                          tooltip: 'Editar',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () => _excluirFerramenta(ferramentaDoc),
                          tooltip: 'Excluir',
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _adicionarOuEditarFerramenta,
        tooltip: 'Adicionar Ferramenta',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSubtitle(int total, int emUso, int disponivel) {
    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total no inventário: $total'),
          Text('Em uso: $emUso', style: TextStyle(color: emUso > 0 ? Colors.orange.shade700 : null)),
          Text('Disponível: $disponivel', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
