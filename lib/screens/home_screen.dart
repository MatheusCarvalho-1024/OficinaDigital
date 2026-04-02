import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'demo_data_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedDrawerIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    // A sincronização entre o TabController e o estado da UI é necessária para controlar widgets externos ao TabBarView, como o FAB.
    _tabController.addListener(() => setState(() {}));
  }

  Future<void> _logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao fazer logout: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Obras'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.construction), text: 'EM ANDAMENTO'),
            Tab(icon: Icon(Icons.check_circle_outline), text: 'FINALIZADAS'),
          ],
        ),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              UserAccountsDrawerHeader(
                accountName: Text(user?.displayName ?? 'Usuário'),
                accountEmail: Text(user?.email ?? 'Sem e-mail'),
                currentAccountPicture: const CircleAvatar(child: Icon(Icons.person)),
              ),
              ListTile(
                leading: const Icon(Icons.work),
                title: const Text('Obras'),
                selected: _selectedDrawerIndex == 0,
                onTap: () {
                  setState(() => _selectedDrawerIndex = 0);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.analytics),
                title: const Text('Painel Geral'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/dashboard');
                },
              ),
              ListTile(
                leading: const Icon(Icons.handyman),
                title: const Text('Minhas Ferramentas'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/ferramentas/inventario');
                },
              ),
              ListTile(
                leading: const Icon(Icons.inventory_2),
                title: const Text('Meus Materiais'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/materiais/inventario');
                },
              ),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Usuário'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/usuario/perfil');
                },
              ),
              // Feature gate para ferramentas administrativas ou de demonstração.
              if (user?.uid == '0BIemIlqQGV066LrlFp3DO8WQss2') ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        await DemoDataService().generateFullDemo();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Dados de Demo injetados com sucesso!'), backgroundColor: Colors.orange),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Erro ao injetar dados: $e'), backgroundColor: Colors.red),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.bolt, color: Colors.white),
                    label: const Text('GERAR DADOS DEMO', style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ObrasList(uid: user?.uid, status: 'em_andamento'),
          _ObrasList(uid: user?.uid, status: 'finalizada'),
        ],
      ),
      // Restrição lógica: obras finalizadas não devem permitir a criação de novas entradas via atalho rápido.
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/obra/novo'),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _ObrasList extends StatelessWidget {
  final String? uid;
  final String status;
  const _ObrasList({required this.uid, required this.status});

  @override
  Widget build(BuildContext context) {
    if (uid == null) {
      return const Center(child: Text('Usuário não autenticado'));
    }

    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection('obras')
        .where('uid', isEqualTo: uid);

    // Separação de responsabilidades na consulta para otimizar o carregamento de listas específicas.
    if (status == 'finalizada') {
      query = query.where('status', isEqualTo: 'finalizada');
    } else {
      query = query.where('status', isNotEqualTo: 'finalizada');
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Erro ao carregar obras: ${snapshot.error}'));
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
              child: Text(status == 'finalizada' ? 'Nenhuma obra finalizada.' : 'Nenhuma obra em andamento.'));
        }

        final dateFmt = DateFormat('dd/MM/yyyy');

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final id = docs[index].id;
            final nomeObra = data['nomeObra'] as String? ?? 'Sem nome';
            final nomeCliente = data['nomeCliente'] as String? ?? 'Sem cliente';

            DateTime? dtInicio;
            DateTime? dtTermino;
            final di = data['dataInicio'];
            final dt = data['dataTermino'];
            if (di is Timestamp) dtInicio = di.toDate();
            if (dt is Timestamp) dtTermino = dt.toDate();

            return Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                title: Text(
                  nomeObra,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text('Cliente: $nomeCliente'),
                    const SizedBox(height: 4),
                    Text('Início: ${dtInicio != null ? dateFmt.format(dtInicio) : '-'}'),
                    Text('Término: ${dtTermino != null ? dateFmt.format(dtTermino) : '-'}'),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pushNamed(
                  context,
                  '/obra/detalhes',
                  arguments: id,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
