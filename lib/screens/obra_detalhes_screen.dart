import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';

class ObraDetalhesScreen extends StatefulWidget {
  const ObraDetalhesScreen({super.key});

  @override
  State<ObraDetalhesScreen> createState() => _ObraDetalhesScreenState();
}

class _ObraDetalhesScreenState extends State<ObraDetalhesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  
  // O uso de GlobalKeys aqui permite disparar ações imperativas nos estados das abas (como abrir diálogos)
  // a partir do Scaffold pai, mantendo a lógica de negócio encapsulada em cada módulo funcional.
  final GlobalKey<_FerramentasObraTabState> _ferramentasTabKey = GlobalKey<_FerramentasObraTabState>();
  final GlobalKey<_MateriaisObraTabState> _materiaisTabKey = GlobalKey<_MateriaisObraTabState>();
  final GlobalKey<_TarefasObraTabState> _tarefasTabKey = GlobalKey<_TarefasObraTabState>();
  final GlobalKey<_NotasObraTabState> _notasTabKey = GlobalKey<_NotasObraTabState>();
  final GlobalKey<_AnaliseObraTabState> _analiseTabKey = GlobalKey<_AnaliseObraTabState>();
  
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(_handleTabSelection);
  }

  void _handleTabSelection() {
    if (_tabController.indexIsChanging) return;
    setState(() {
      _currentTabIndex = _tabController.index;
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    super.dispose();
  }

  // Fábrica de FloatingActionButton baseada no contexto da aba.
  // Centraliza a gestão de ações primárias, facilitando a manutenção e consistência visual.
  Widget? _buildFab(String status, String obraId, Map<String, dynamic> obraData) {
    if (status == 'finalizada') return null;

    switch (_currentTabIndex) {
      case 0: // Visão Geral
        return FloatingActionButton(
          onPressed: () => showDialog(
            context: context,
            builder: (_) => _EditarObraDialog(obraId: obraId, obraData: obraData),
          ),
          tooltip: 'Editar Detalhes da Obra',
          child: const Icon(Icons.edit),
        );
      case 1: // Despesas
        return FloatingActionButton(
          onPressed: () => _materiaisTabKey.currentState?.showAddDialog(),
          tooltip: 'Adicionar Despesa',
          child: const Icon(Icons.add),
        );
      case 2: // Ferramentas
        return FloatingActionButton(
          onPressed: () => _ferramentasTabKey.currentState?.showAddDialog(),
          tooltip: 'Alocar Ferramenta',
          child: const Icon(Icons.add),
        );
      case 3: // Notas
        return FloatingActionButton(
          onPressed: () => _notasTabKey.currentState?.showAddDialog(),
          tooltip: 'Adicionar Nota',
          child: const Icon(Icons.add),
        );
      case 4: // Tarefas
        return FloatingActionButton(
          onPressed: () => _tarefasTabKey.currentState?.showAddDialog(),
          tooltip: 'Adicionar Tarefa',
          child: const Icon(Icons.add),
        );
      case 5: // Análise
        return null;

      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final obraId = ModalRoute.of(context)!.settings.arguments as String?;
    if (obraId == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('ID da obra não fornecido.')));
    }

    final obraRef = FirebaseFirestore.instance.collection('obras').doc(obraId);
    final materiaisObraRef = obraRef.collection('materiais_obra');
    final custosRef = obraRef.collection('custos');

    // Orquestração de múltiplos streams para garantir reatividade granular em todas as abas.
    // O aninhamento de StreamBuilders aqui é aceitável devido ao escopo limitado do documento pai (Obra).
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: obraRef.snapshots(),
      builder: (context, obraSnapshot) {
        if (obraSnapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        if (!obraSnapshot.hasData || !obraSnapshot.data!.exists) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('Obra não encontrada.')));
        }

        final obraData = obraSnapshot.data!.data()!;
        final nomeObra = obraData['nomeObra'] as String? ?? 'Detalhes da Obra';
        final status = obraData['status'] as String? ?? 'em_andamento';

        return StreamBuilder<QuerySnapshot>(
          stream: materiaisObraRef.snapshots(),
          builder: (context, materiaisSnapshot) {
            // Agregação de custos no lado do cliente para feedback imediato na UI.
            // Para datasets massivos, esta lógica deve ser movida para Cloud Functions ou triggers do DB.
            double totalCustoMateriais = 0.0;
            if (materiaisSnapshot.hasData) {
              for (var doc in materiaisSnapshot.data!.docs) {
                final data = doc.data() as Map<String, dynamic>;
                final quantidade = (data['quantidadeComprada'] ?? 0).toDouble();
                final preco = (data['precoPago'] ?? 0.0).toDouble();
                totalCustoMateriais += quantidade * preco;
              }
            }
            
            return StreamBuilder<QuerySnapshot>(
              stream: custosRef.snapshots(),
              builder: (context, custosSnapshot) {
                double totalCustoCustomizado = 0.0;
                if (custosSnapshot.hasData) {
                  for (var doc in custosSnapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    totalCustoCustomizado += (data['valor'] ?? 0.0).toDouble();
                  }
                }

                return Scaffold(
                  appBar: AppBar(
                    title: Text(nomeObra),
                    bottom: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabs: const [ 
                        Tab(icon: Icon(Icons.info_outline), text: 'Visão Geral'),
                        Tab(icon: Icon(Icons.inventory_2), text: 'Despesas'),
                        Tab(icon: Icon(Icons.handyman), text: 'Ferramentas'),
                        Tab(icon: Icon(Icons.sticky_note_2), text: 'Notas'),
                        Tab(icon: Icon(Icons.checklist), text: 'Tarefas'),
                        Tab(icon: Icon(Icons.analytics_outlined), text: 'Análise'),
                      ],
                    ),
                  ),
                  body: TabBarView(
                    controller: _tabController,
                    children: [
                      _VisaoGeralTab(
                        obraId: obraId, 
                        obraData: obraData, 
                        totalCustoMateriais: totalCustoMateriais, 
                        totalCustoCustomizado: totalCustoCustomizado
                      ),
                      _MateriaisObraTab(
                        key: _materiaisTabKey, 
                        obraId: obraId, 
                        materiais: materiaisSnapshot.data?.docs ?? [], 
                        custos: custosSnapshot.data?.docs ?? [],
                        totalCustoMateriais: totalCustoMateriais, 
                        totalCustoCustomizado: totalCustoCustomizado,
                        status: status
                      ),
                      _FerramentasObraTab(key: _ferramentasTabKey, obraId: obraId, status: status),
                      _NotasObraTab(key: _notasTabKey, obraId: obraId, status: status),
                      _TarefasObraTab(key: _tarefasTabKey, obraId: obraId, status: status),
                      _AnaliseObraTab(
                        key: _analiseTabKey,
                        obraId: obraId, 
                        obraData: obraData, 
                        totalCustoMateriais: totalCustoMateriais, 
                        totalCustoCustomizado: totalCustoCustomizado,
                      ),
                    ],
                  ),
                  floatingActionButton: _buildFab(status, obraId, obraData),
                );
              }
            );
          },
        );
      },
    );
  }
}

class _EditarObraDialog extends StatefulWidget {
  final String obraId;
  final Map<String, dynamic> obraData;

  const _EditarObraDialog({required this.obraId, required this.obraData});

  @override
  State<_EditarObraDialog> createState() => _EditarObraDialogState();
}

class _EditarObraDialogState extends State<_EditarObraDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nomeObraController;
  late final TextEditingController _nomeClienteController;
  late final TextEditingController _enderecoController;
  late final TextEditingController _valorCobradoController;

  DateTime? _dataInicio;
  DateTime? _dataTermino;

  final _dateFmt = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _nomeObraController = TextEditingController(text: widget.obraData['nomeObra']);
    _nomeClienteController = TextEditingController(text: widget.obraData['nomeCliente']);
    _enderecoController = TextEditingController(text: widget.obraData['endereco']);
    final valorCobrado = widget.obraData['valorCobrado'] as num?;
    _valorCobradoController = TextEditingController(text: valorCobrado?.toString().replaceAll('.', ','));

    final di = widget.obraData['dataInicio'];
    if (di is Timestamp) {
      _dataInicio = di.toDate();
    }
    final dt = widget.obraData['dataTermino'];
    if (dt is Timestamp) {
      _dataTermino = dt.toDate();
    }
  }

  @override
  void dispose() {
    _nomeObraController.dispose();
    _nomeClienteController.dispose();
    _enderecoController.dispose();
    _valorCobradoController.dispose();
    super.dispose();
  }

  Future<void> _selecionarData({required bool isInicio}) async {
    final now = DateTime.now();
    final base = isInicio ? (_dataInicio ?? now) : (_dataTermino ?? _dataInicio ?? now);
    final picked = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) {
      setState(() {
        if (isInicio) {
          _dataInicio = picked;
          if (_dataTermino != null && _dataTermino!.isBefore(_dataInicio!)) {
            _dataTermino = _dataInicio;
          }
        } else {
          _dataTermino = picked;
        }
      });
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_dataInicio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a data de início.')),
      );
      return;
    }

    final updatedData = {
      'nomeObra': _nomeObraController.text.trim(),
      'nomeCliente': _nomeClienteController.text.trim().isEmpty ? null : _nomeClienteController.text.trim(),
      'endereco': _enderecoController.text.trim(),
      'valorCobrado': double.tryParse(_valorCobradoController.text.replaceAll(',', '.')) ?? 0.0,
      'dataInicio': Timestamp.fromDate(_dataInicio!),
      'dataTermino': _dataTermino != null ? Timestamp.fromDate(_dataTermino!) : null,
    };

    try {
      await FirebaseFirestore.instance.collection('obras').doc(widget.obraId).update(updatedData);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Obra atualizada com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar obra: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar Detalhes da Obra'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: _nomeObraController, decoration: const InputDecoration(labelText: 'Nome da obra', border: OutlineInputBorder()), textInputAction: TextInputAction.next, validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da obra' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _nomeClienteController, decoration: const InputDecoration(labelText: 'Cliente (opcional)', border: OutlineInputBorder()), textInputAction: TextInputAction.next),
              const SizedBox(height: 12),
              TextFormField(controller: _enderecoController, decoration: const InputDecoration(labelText: 'Endereço', border: OutlineInputBorder()), textInputAction: TextInputAction.next, validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o endereço' : null),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valorCobradoController,
                decoration: const InputDecoration(labelText: 'Valor cobrado (R\$)', border: OutlineInputBorder()),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Informe o valor cobrado';
                  if (double.tryParse(v.replaceAll(',', '.')) == null) {
                    return 'Insira um número válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: InkWell(onTap: () => _selecionarData(isInicio: true), child: InputDecorator(decoration: const InputDecoration(labelText: 'Data de início', border: OutlineInputBorder()), child: Text(_dataInicio != null ? _dateFmt.format(_dataInicio!) : 'Selecionar')))),
                  const SizedBox(width: 12),
                  Expanded(child: InkWell(onTap: () => _selecionarData(isInicio: false), child: InputDecorator(decoration: const InputDecoration(labelText: 'Data de término (opcional)', border: OutlineInputBorder()), child: Text(_dataTermino != null ? _dateFmt.format(_dataTermino!) : 'Selecionar')))),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: _salvar, child: const Text('Salvar Alterações')),
      ],
    );
  }
}

class _AdicionarCustoDialog extends StatefulWidget {
  final String obraId;
  final String uid;

  const _AdicionarCustoDialog({required this.obraId, required this.uid});

  @override
  State<_AdicionarCustoDialog> createState() => _AdicionarCustoDialogState();
}

class _AdicionarCustoDialogState extends State<_AdicionarCustoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _valorController = TextEditingController();
  final _descricaoController = TextEditingController();

  @override
  void dispose() {
    _tituloController.dispose();
    _valorController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'titulo': _tituloController.text.trim(),
      'valor': double.parse(_valorController.text.replaceAll(',', '.')),
      'descricao': _descricaoController.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'uid': widget.uid,
    };

    try {
      await FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('custos').add(data);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar custo: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar Novo Custo'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _tituloController,
                decoration: const InputDecoration(labelText: 'Título do Custo'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'O título é obrigatório' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valorController,
                decoration: const InputDecoration(labelText: 'Valor (R\$)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'O valor é obrigatório';
                  if (double.tryParse(v.replaceAll(',', '.')) == null) return 'Insira um número válido';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descricaoController,
                decoration: const InputDecoration(labelText: 'Descrição (opcional)', alignLabelWithHint: true, border: OutlineInputBorder()),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _TarefasObraTab extends StatefulWidget {
  final String obraId;
  final String status;
  const _TarefasObraTab({super.key, required this.obraId, required this.status});

  @override
  State<_TarefasObraTab> createState() => _TarefasObraTabState();
}

class _TarefasObraTabState extends State<_TarefasObraTab> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  void showAddDialog({DocumentSnapshot? tarefa}) {
    if (uid == null) return;
    showDialog(
      context: context,
      builder: (_) => _AdicionarTarefaDialog(obraId: widget.obraId, uid: uid!, tarefa: tarefa),
    );
  }

  Future<void> _atualizarStatus(DocumentSnapshot doc, bool isChecked) async {
    try {
      await doc.reference.update({'status': isChecked ? 'concluida' : 'pendente'});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao atualizar tarefa: $e'), backgroundColor: Colors.red));
    }
  }

  void _verTarefa(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final titulo = data['titulo'] ?? 'Tarefa sem título';
    final descricao = data['descricao']?.toString().trim() ?? '';
    final dataEntrega = (data['dataEntrega'] as Timestamp?)?.toDate();
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
    final dateFmt = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dateTimeFmt = DateFormat('dd/MM/yyyy \'às\' HH:mm', 'pt_BR');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (createdAt != null)
                Text(
                  'Criada em: ${dateTimeFmt.format(createdAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (dataEntrega != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'Prazo de entrega: ${dateFmt.format(dataEntrega)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              const Divider(height: 24),
              Text(descricao.isNotEmpty ? descricao : 'Nenhuma descrição fornecida.'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fechar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tarefasRef = FirebaseFirestore.instance
        .collection('obras')
        .doc(widget.obraId)
        .collection('tarefas')
        .orderBy('createdAt', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: tarefasRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Erro: ${snapshot.error}'));
        }
        final tarefas = snapshot.data?.docs ?? [];
        if (tarefas.isEmpty) {
          return const Center(child: Text('Nenhuma tarefa adicionada.\nToque em "+" para criar a primeira.', textAlign: TextAlign.center));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: tarefas.length,
          itemBuilder: (context, index) {
            final doc = tarefas[index];
            final data = doc.data() as Map<String, dynamic>;
            final titulo = data['titulo'] ?? 'Tarefa sem título';
            final status = data['status'] ?? 'pendente';
            final isConcluida = status == 'concluida';
            final dataEntrega = (data['dataEntrega'] as Timestamp?)?.toDate();
            final dateFmt = DateFormat('dd/MM/yyyy', 'pt_BR');

            return Card(
              child: ListTile(
                leading: Checkbox(
                  value: isConcluida,
                  onChanged: widget.status == 'finalizada' ? null : (value) => _atualizarStatus(doc, value ?? false),
                ),
                title: Text(
                  titulo,
                  style: TextStyle(
                    decoration: isConcluida ? TextDecoration.lineThrough : null,
                    color: isConcluida ? Colors.grey.shade600 : null,
                  ),
                ),
                subtitle: dataEntrega != null
                    ? Text('Entrega: ${dateFmt.format(dataEntrega)}')
                    : null,
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined, color: Colors.blueGrey),
                  tooltip: 'Editar Tarefa',
                  onPressed: widget.status == 'finalizada' ? null : () => showAddDialog(tarefa: doc),
                ),
                onTap: () => _verTarefa(doc),
              ),
            );
          },
        );
      },
    );
  }
}

class _AdicionarTarefaDialog extends StatefulWidget {
  final String obraId;
  final String uid;
  final DocumentSnapshot? tarefa;

  const _AdicionarTarefaDialog({required this.obraId, required this.uid, this.tarefa});

  @override
  State<_AdicionarTarefaDialog> createState() => _AdicionarTarefaDialogState();
}

class _AdicionarTarefaDialogState extends State<_AdicionarTarefaDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloController;
  late final TextEditingController _descricaoController;
  DateTime? _dataEntrega;
  bool get _isEditing => widget.tarefa != null;

  @override
  void initState() {
    super.initState();
    final data = widget.tarefa?.data() as Map<String, dynamic>?;
    _tituloController = TextEditingController(text: data?['titulo']);
    _descricaoController = TextEditingController(text: data?['descricao']);
    if (data?['dataEntrega'] is Timestamp) {
      _dataEntrega = (data!['dataEntrega'] as Timestamp).toDate();
    }
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  Future<void> _selecionarData() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dataEntrega ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null && picked != _dataEntrega) {
      setState(() {
        _dataEntrega = picked;
      });
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'titulo': _tituloController.text.trim(),
      'descricao': _descricaoController.text.trim(),
      'dataEntrega': _dataEntrega != null ? Timestamp.fromDate(_dataEntrega!) : null,
      'uid': widget.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      final collection = FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('tarefas');
      if (_isEditing) {
        await widget.tarefa!.reference.update(data);
      } else {
        data['status'] = 'pendente';
        data['createdAt'] = FieldValue.serverTimestamp();
        await collection.add(data);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar tarefa: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd/MM/yyyy');
    return AlertDialog(
      title: Text(_isEditing ? 'Editar Tarefa' : 'Adicionar Tarefa'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _tituloController,
                decoration: const InputDecoration(labelText: 'Título'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'O título é obrigatório' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descricaoController,
                decoration: const InputDecoration(labelText: 'Descrição (opcional)', alignLabelWithHint: true, border: OutlineInputBorder()),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _selecionarData,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Data de Entrega (opcional)',
                    border: OutlineInputBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_dataEntrega != null ? dateFmt.format(_dataEntrega!) : 'Selecionar data'),
                      const Icon(Icons.calendar_today),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _NotasObraTab extends StatefulWidget {
  final String obraId;
  final String status;
  const _NotasObraTab({super.key, required this.obraId, required this.status});

  @override
  State<_NotasObraTab> createState() => _NotasObraTabState();
}

class _NotasObraTabState extends State<_NotasObraTab> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  void showAddDialog({DocumentSnapshot? nota}) {
    if (uid == null) return;
    showDialog(
      context: context,
      builder: (_) => _AdicionarNotaDialog(obraId: widget.obraId, uid: uid!, nota: nota),
    );
  }

  Future<void> _deletarNota(DocumentSnapshot doc) async {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir Nota'),
        content: Text('Tem certeza que deseja excluir a nota "${doc['titulo']}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancelar')),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              try {
                await doc.reference.delete();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir nota: $e'), backgroundColor: Colors.red));
              }
            },
            child: const Text('Excluir', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _verNota(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final titulo = data['titulo'] ?? 'Nota sem título';
    final conteudo = data['conteudo'] ?? 'Nenhum conteúdo adicional.';
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
    final dateFmt = DateFormat('dd/MM/yyyy \'às\' HH:mm', 'pt_BR');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (createdAt != null)
                Text(
                  'Criada em: ${dateFmt.format(createdAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const Divider(height: 24),
              Text(conteudo),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notasRef = FirebaseFirestore.instance
        .collection('obras')
        .doc(widget.obraId)
        .collection('notas')
        .orderBy('createdAt', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: notasRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Erro: ${snapshot.error}'));
        }
        final notas = snapshot.data?.docs ?? [];
        if (notas.isEmpty) {
          return const Center(child: Text('Nenhuma nota adicionada.\nToque em "+" para criar a primeira.', textAlign: TextAlign.center));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: notas.length,
          itemBuilder: (context, index) {
            final doc = notas[index];
            final data = doc.data() as Map<String, dynamic>;
            final titulo = data['titulo'] ?? 'Nota sem título';
            final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
            final dateFmt = DateFormat('dd/MM/yyyy \'às\' HH:mm', 'pt_BR');

            return Card(
              child: ListTile(
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(createdAt != null ? dateFmt.format(createdAt) : 'Data indisponível'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: Colors.blueGrey),
                      tooltip: 'Editar Nota',
                      onPressed: widget.status == 'finalizada' ? null : () => showAddDialog(nota: doc),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      tooltip: 'Excluir Nota',
                      onPressed: widget.status == 'finalizada' ? null : () => _deletarNota(doc),
                    ),
                  ],
                ),
                onTap: () => _verNota(doc),
              ),
            );
          },
        );
      },
    );
  }
}

class _AdicionarNotaDialog extends StatefulWidget {
  final String obraId;
  final String uid;
  final DocumentSnapshot? nota;

  const _AdicionarNotaDialog({required this.obraId, required this.uid, this.nota});

  @override
  State<_AdicionarNotaDialog> createState() => _AdicionarNotaDialogState();
}

class _AdicionarNotaDialogState extends State<_AdicionarNotaDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloController;
  late final TextEditingController _conteudoController;
  bool get _isEditing => widget.nota != null;

  @override
  void initState() {
    super.initState();
    final data = widget.nota?.data() as Map<String, dynamic>?;
    _tituloController = TextEditingController(text: data?['titulo']);
    _conteudoController = TextEditingController(text: data?['conteudo']);
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _conteudoController.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'titulo': _tituloController.text.trim(),
      'conteudo': _conteudoController.text.trim(),
      'uid': widget.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      final collection = FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('notas');
      if (_isEditing) {
        await widget.nota!.reference.update(data);
      } else {
        await collection.add({...data, 'createdAt': FieldValue.serverTimestamp()});
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar nota: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Editar Nota' : 'Adicionar Nota'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _tituloController,
              decoration: const InputDecoration(labelText: 'Título'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'O título é obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _conteudoController,
              decoration: const InputDecoration(labelText: 'Conteúdo (opcional)', alignLabelWithHint: true, border: OutlineInputBorder()),
              maxLines: 5,
              minLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _MateriaisObraTab extends StatefulWidget {
  final String obraId;
  final List<DocumentSnapshot> materiais;
  final List<DocumentSnapshot> custos;
  final double totalCustoMateriais;
  final double totalCustoCustomizado;
  final String status;

  const _MateriaisObraTab({
    super.key, 
    required this.obraId, 
    required this.materiais, 
    required this.custos,
    required this.totalCustoMateriais, 
    required this.totalCustoCustomizado,
    required this.status
  });

  @override
  State<_MateriaisObraTab> createState() => _MateriaisObraTabState();
}

class _MateriaisObraTabState extends State<_MateriaisObraTab> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  // Fluxo de entrada de despesas unificado.
  // Permite distinguir entre materiais de inventário (gerenciados) e custos ad-hoc (espontâneos).
  void showAddDialog() {
    if (uid == null) return;
    
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.inventory_2, color: Colors.blue),
            title: const Text('Adicionar Material do Catálogo'),
            onTap: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                builder: (_) => _AdicionarMaterialDialog(obraId: widget.obraId, uid: uid!),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.add_shopping_cart, color: Colors.orange),
            title: const Text('Adicionar Custo Extra / Material Avulso'),
            onTap: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                builder: (_) => _AdicionarCustoDialog(obraId: widget.obraId, uid: uid!),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _desvincularMaterial(DocumentSnapshot doc) async {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Desvincular Material'),
        content: Text('Tem certeza que deseja remover "${doc['nomeMaterial']}" desta obra?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancelar')),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              try {
                await doc.reference.delete();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao desvincular: $e'), backgroundColor: Colors.red));
              }
            },
            child: const Text('Desvincular', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _removerCusto(DocumentSnapshot doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover Custo?'),
        content: Text('Tem certeza que deseja remover o custo "${doc['titulo']}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Remover', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await doc.reference.delete();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao remover custo: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalGeral = widget.totalCustoMateriais + widget.totalCustoCustomizado;

    if (widget.materiais.isEmpty && widget.custos.isEmpty) {
      return const Center(child: Text('Nenhuma despesa registrada para esta obra.\nToque em "+" para adicionar.', textAlign: TextAlign.center));
    }

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(8.0),
          elevation: 4,
          child: ListTile(
            leading: const Icon(Icons.monetization_on, color: Colors.green),
            title: const Text('Total de Despesas', style: TextStyle(fontWeight: FontWeight.bold)),
            trailing: Text(_currencyFormat.format(totalGeral), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 80),
            children: [
              if (widget.materiais.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Materiais do Catálogo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blueGrey)),
                ),
                ...widget.materiais.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final nome = data['nomeMaterial'] ?? 'Sem nome';
                  final quantidade = (data['quantidadeComprada'] ?? 0).toDouble();
                  final preco = (data['precoPago'] ?? 0.0).toDouble();
                  final subtotal = quantidade * preco;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      title: Text(nome),
                      subtitle: Text('Qtd: $quantidade | Unit: ${_currencyFormat.format(preco)} | Subtotal: ${_currencyFormat.format(subtotal)}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        tooltip: 'Desvincular material',
                        onPressed: widget.status == 'finalizada' ? null : () => _desvincularMaterial(doc),
                      ),
                    ),
                  );
                }),
              ],
              if (widget.custos.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Custos Extra / Avulsos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blueGrey)),
                ),
                ...widget.custos.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final titulo = data['titulo'] ?? 'Custo sem título';
                  final valor = (data['valor'] ?? 0.0).toDouble();
                  final descricao = data['descricao'] as String? ?? '';

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      title: Text(titulo),
                      subtitle: descricao.isNotEmpty ? Text(descricao) : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_currencyFormat.format(valor), style: const TextStyle(fontWeight: FontWeight.bold)),
                          if (widget.status != 'finalizada')
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              tooltip: 'Remover custo',
                              onPressed: () => _removerCusto(doc),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AdicionarMaterialDialog extends StatefulWidget {
  final String obraId;
  final String uid;
  const _AdicionarMaterialDialog({required this.obraId, required this.uid});

  @override
  State<_AdicionarMaterialDialog> createState() => _AdicionarMaterialDialogState();
}

class _AdicionarMaterialDialogState extends State<_AdicionarMaterialDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantidadeController = TextEditingController();
  final _precoController = TextEditingController();

  List<DocumentSnapshot> _inventario = [];
  bool _isLoading = true;
  DocumentSnapshot? _materialSelecionado;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _carregarInventario();
  }

  Future<void> _carregarInventario() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('materiais').where('uid', isEqualTo: widget.uid).orderBy('nome').get();
      setState(() {
        _inventario = snapshot.docs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Erro ao carregar catálogo: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'materialId': _materialSelecionado!.id,
      'nomeMaterial': _materialSelecionado!['nome'],
      'quantidadeComprada': double.parse(_quantidadeController.text.replaceAll(',', '.')),
      'precoPago': double.parse(_precoController.text.replaceAll(',', '.')),
      'dataCompra': FieldValue.serverTimestamp(),
      'uid': widget.uid,
    };

    try {
      await FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('materiais_obra').add(data);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao alocar material: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar Material à Obra'),
      content: _isLoading
          ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()))
          : _errorMessage != null
              ? Text(_errorMessage!, style: const TextStyle(color: Colors.red))
              : Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_inventario.isEmpty)
                        const Text('Nenhum material no seu catálogo.')
                      else
                        DropdownButtonFormField<DocumentSnapshot>(
                          value: _materialSelecionado,
                          hint: const Text('Selecione um material'),
                          isExpanded: true,
                          items: _inventario.map((doc) => DropdownMenuItem(value: doc, child: Text(doc['nome'] as String))).toList(),
                          onChanged: (value) {
                            setState(() {
                              _materialSelecionado = value;
                            });
                          },
                          validator: (v) => v == null ? 'Selecione um material' : null,
                        ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _quantidadeController,
                        decoration: const InputDecoration(labelText: 'Quantidade Comprada'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Campo obrigatório';
                          if (double.tryParse(v.replaceAll(',', '.')) == null) return 'Insira um número válido';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _precoController,
                        decoration: const InputDecoration(labelText: 'Preço Unitário Pago (R\$)'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Campo obrigatório';
                          if (double.tryParse(v.replaceAll(',', '.')) == null) return 'Insira um número válido';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: (_inventario.isEmpty || _isLoading) ? null : _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _FerramentasObraTab extends StatefulWidget {
  final String obraId;
  final String status;
  const _FerramentasObraTab({super.key, required this.obraId, required this.status});

  @override
  State<_FerramentasObraTab> createState() => _FerramentasObraTabState();
}

class _FerramentasObraTabState extends State<_FerramentasObraTab> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  List<DocumentSnapshot> _ferramentasAlocadas = [];

  void showAddDialog() {
    if (uid == null) return;
    showDialog(
      context: context,
      builder: (_) => _AdicionarFerramentaDialog(obraId: widget.obraId, uid: uid!, ferramentasAlocadas: _ferramentasAlocadas),
    );
  }

  Future<void> _atualizarStatus(DocumentSnapshot doc, bool isChecked) async {
    try {
      final novoStatus = isChecked ? 'retornada' : 'levada';
      final dataToUpdate = <String, dynamic>{
        'status': novoStatus,
        'dataRetorno': isChecked ? FieldValue.serverTimestamp() : null,
      };
      final docData = doc.data() as Map<String, dynamic>?;
      if (docData != null && !docData.containsKey('uid') && uid != null) {
        dataToUpdate['uid'] = uid;
      }
      await doc.reference.update(dataToUpdate);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao atualizar status: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _desvincularFerramenta(DocumentSnapshot doc) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Desvincular Ferramenta'),
        content: Text('Tem certeza que deseja remover "${doc['nomeFerramenta']}" desta obra?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancelar')),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              try {
                await doc.reference.delete();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao desvincular: $e'), backgroundColor: Colors.red));
              }
            },
            child: const Text('Desvincular', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ferramentasRef = FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('ferramentas_obra').orderBy('dataLevada', descending: true);
    final inventarioRef = FirebaseFirestore.instance.collection('ferramentas').where('uid', isEqualTo: uid);

    return StreamBuilder<QuerySnapshot>(
        stream: inventarioRef.snapshots(),
        builder: (context, inventarioSnapshot) {
          if (inventarioSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final Set<String> idsInventario = inventarioSnapshot.data?.docs.map((doc) => doc.id).toSet() ?? {};

          return StreamBuilder<QuerySnapshot>(
            stream: ferramentasRef.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
              
              final ferramentasAlocadas = snapshot.data?.docs ?? [];
              _ferramentasAlocadas = ferramentasAlocadas;

              // Filtragem preventiva: garante que apenas ferramentas existentes no inventário global sejam exibidas.
              final ferramentasVisiveis = ferramentasAlocadas.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return idsInventario.contains(data['ferramentaId']);
              }).toList();

              if (ferramentasVisiveis.isEmpty) {
                return const Center(child: Text('Nenhuma ferramenta alocada para esta obra.\nToque em "+" para adicionar.', textAlign: TextAlign.center));
              }

              return ListView.builder(
                itemCount: ferramentasVisiveis.length,
                itemBuilder: (context, index) {
                  final doc = ferramentasVisiveis[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final nome = data['nomeFerramenta'] ?? 'Sem nome';
                  final quantidade = data['quantidadeLevada'] ?? 0;
                  final status = data['status'] ?? 'levada';
                  final isRetornada = status == 'retornada';

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: Icon(isRetornada ? Icons.check_circle : Icons.build_circle_outlined, color: isRetornada ? Colors.green : Colors.orange),
                      title: Text(nome, style: TextStyle(decoration: isRetornada ? TextDecoration.lineThrough : null)),
                      subtitle: Text('Quantidade: $quantidade'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          isRetornada
                              ? TextButton(onPressed: widget.status == 'finalizada' ? null : () => _atualizarStatus(doc, false), child: const Text('Desfazer'))
                              : ElevatedButton(onPressed: widget.status == 'finalizada' ? null : () => _atualizarStatus(doc, true), child: const Text('Retornar')),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            tooltip: 'Desvincular da obra',
                            onPressed: widget.status == 'finalizada' ? null : () => _desvincularFerramenta(doc),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );
  }
}

class _AdicionarFerramentaDialog extends StatefulWidget {
  final String obraId;
  final String uid;
  final List<DocumentSnapshot> ferramentasAlocadas;
  const _AdicionarFerramentaDialog({required this.obraId, required this.uid, required this.ferramentasAlocadas});

  @override
  State<_AdicionarFerramentaDialog> createState() => _AdicionarFerramentaDialogState();
}

class _AdicionarFerramentaDialogState extends State<_AdicionarFerramentaDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantidadeController = TextEditingController();

  List<DocumentSnapshot> _inventario = [];
  Map<String, int> _emUsoGlobal = {};
  bool _isLoading = true;
  DocumentSnapshot? _ferramentaSelecionada;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    try {
      // Agregação de dados entre coleções e collectionGroups para validar disponibilidade em tempo real.
      final results = await Future.wait([
        FirebaseFirestore.instance.collection('ferramentas').where('uid', isEqualTo: widget.uid).orderBy('nome').get(),
        FirebaseFirestore.instance.collectionGroup('ferramentas_obra').where('uid', isEqualTo: widget.uid).where('status', isEqualTo: 'levada').get(),
      ]);

      final inventarioSnapshot = results[0] as QuerySnapshot;
      final emUsoSnapshot = results[1] as QuerySnapshot;

      final emUsoMap = <String, int>{};
      for (var doc in emUsoSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final toolId = data['ferramentaId'] as String;
        final quantity = data['quantidadeLevada'] as int;
        emUsoMap.update(toolId, (value) => value + quantity, ifAbsent: () => quantity);
      }

      setState(() {
        _inventario = inventarioSnapshot.docs;
        _emUsoGlobal = emUsoMap;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Erro ao carregar dados: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'ferramentaId': _ferramentaSelecionada!.id,
      'nomeFerramenta': _ferramentaSelecionada!['nome'],
      'quantidadeLevada': int.parse(_quantidadeController.text),
      'status': 'levada',
      'dataLevada': FieldValue.serverTimestamp(),
      'dataRetorno': null,
      'uid': widget.uid,
    };

    try {
      await FirebaseFirestore.instance.collection('obras').doc(widget.obraId).collection('ferramentas_obra').add(data);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao alocar ferramenta: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alocar Ferramenta'),
      content: _isLoading
          ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()))
          : _errorMessage != null
              ? Text(_errorMessage!, style: const TextStyle(color: Colors.red))
              : Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_inventario.isEmpty)
                        const Text('Nenhuma ferramenta no seu inventário.')
                      else
                        DropdownButtonFormField<DocumentSnapshot>(
                          value: _ferramentaSelecionada,
                          hint: const Text('Selecione uma ferramenta'),
                          isExpanded: true,
                          items: _inventario.map((doc) {
                            final nomeFerramenta = doc['nome'] as String;
                            final quantidadeTotalInventario = doc['quantidadeTotal'] as int;
                            final emUso = _emUsoGlobal[doc.id] ?? 0;
                            final estoqueDisponivel = quantidadeTotalInventario - emUso;

                            return DropdownMenuItem(
                              value: doc,
                              child: Text('$nomeFerramenta (disponível: $estoqueDisponivel)'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _ferramentaSelecionada = value;
                            });
                          },
                          validator: (v) => v == null ? 'Selecione uma ferramenta' : null,
                        ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _quantidadeController,
                        decoration: const InputDecoration(labelText: 'Quantidade a levar'),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Campo obrigatório';
                          final quantidade = int.tryParse(v);
                          if (quantidade == null || quantidade <= 0) return 'Insira um número válido';
                          if (_ferramentaSelecionada != null) {
                            final estoqueTotal = _ferramentaSelecionada!['quantidadeTotal'] as int;
                            final emUso = _emUsoGlobal[_ferramentaSelecionada!.id] ?? 0;
                            final estoqueDisponivel = estoqueTotal - emUso;

                            if (quantidade > estoqueDisponivel) return 'Estoque insuficiente. Disponível: $estoqueDisponivel';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: (_inventario.isEmpty || _isLoading) ? null : _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _VisaoGeralTab extends StatelessWidget {
  final Map<String, dynamic> obraData;
  final String obraId;
  final double totalCustoMateriais;
  final double totalCustoCustomizado;
  const _VisaoGeralTab({required this.obraId, required this.obraData, required this.totalCustoMateriais, required this.totalCustoCustomizado});

  @override
  Widget build(BuildContext context) {
    final nomeCliente = obraData['nomeCliente'] as String? ?? 'Não informado';
    final endereco = obraData['endereco'] as String? ?? 'Não informado';
    final totalCustoObra = totalCustoMateriais + totalCustoCustomizado;
    final valorCobrado = (obraData['valorCobrado'] as num?)?.toDouble() ?? 0.0;
    final lucro = valorCobrado - totalCustoObra;

    DateTime? dtInicio;
    DateTime? dtTermino;
    final di = obraData['dataInicio'];
    final dt = obraData['dataTermino'];
    if (di is Timestamp) dtInicio = di.toDate();
    if (dt is Timestamp) dtTermino = dt.toDate();
    final dateFmt = DateFormat('dd/MM/yyyy', 'pt_BR');
    final currencyFmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildDetailCard(context, 'Cliente', nomeCliente, Icons.person),
        _buildDetailCard(context, 'Endereço', endereco, Icons.location_on, onTap: () => _abrirEnderecoNoMapa(context, endereco)),
        _buildDetailCard(context, 'Data de Início', dtInicio != null ? dateFmt.format(dtInicio) : '-', Icons.calendar_today),
        _buildDetailCard(context, 'Data de Término', dtTermino != null ? dateFmt.format(dtTermino) : '-', Icons.event_available),
        _buildDetailCard(context, 'Valor Cobrado', currencyFmt.format(valorCobrado), Icons.attach_money, color: Colors.blue),
        _buildDetailCard(context, 'Custo Total da Obra', currencyFmt.format(totalCustoObra), Icons.monetization_on, color: Colors.orange),
        _buildDetailCard(context, 'Lucro (Bruto)', currencyFmt.format(lucro), Icons.trending_up, color: lucro >= 0 ? Colors.green : Colors.red),
        const SizedBox(height: 24),
        _buildFinalizarCard(context),
      ],
    );
  }

  // Integração com mapas via Deep Linking.
  // Utiliza esquemas nativos (geo: ou maps:) para melhor experiência mobile.
  Future<void> _abrirEnderecoNoMapa(BuildContext context, String endereco) async {
    if (endereco.trim().isEmpty || endereco == 'Não informado') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Endereço não disponível para abrir no mapa.')),
      );
      return;
    }

    final query = Uri.encodeComponent(endereco);
    Uri uri;

    if (!kIsWeb && Platform.isAndroid) {
      uri = Uri.parse('geo:0,0?q=$query');
    } else if (!kIsWeb && Platform.isIOS) {
      uri = Uri.parse('maps:?q=$query');
    } else {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    }

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        final webUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
        if (await canLaunchUrl(webUri)) {
          await launchUrl(webUri, mode: LaunchMode.externalApplication);
        } else {
          throw 'Não foi possível encontrar um aplicativo de mapa.';
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao abrir o mapa: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildFinalizarCard(BuildContext context) {
    final status = obraData['status'] as String? ?? 'em_andamento';

    if (status == 'finalizada') {
      return Card(
        color: Colors.green.shade50,
        child: const ListTile(
          leading: Icon(Icons.check_circle, color: Colors.green),
          title: Text('Obra Finalizada', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed: () => _finalizarObra(context),
      icon: const Icon(Icons.flag_circle),
      label: const Text('Finalizar Obra'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }

  // Regras de negócio restritivas para o encerramento do projeto.
  // Garante a integridade operacional impedindo o fechamento com pendências críticas (ferramentas ou tarefas).
  Future<void> _finalizarObra(BuildContext context) async {
    final tarefasPendentesQuery = FirebaseFirestore.instance
        .collection('obras')
        .doc(obraId)
        .collection('tarefas')
        .where('status', isEqualTo: 'pendente')
        .limit(1);

    final tarefasPendentesSnapshot = await tarefasPendentesQuery.get();

    if (tarefasPendentesSnapshot.docs.isNotEmpty && context.mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ação Bloqueada'),
          content: const Text('Não é possível finalizar a obra. Existem tarefas que ainda não foram marcadas como "Concluída".'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    final ferramentasEmUsoQuery = FirebaseFirestore.instance
        .collection('obras')
        .doc(obraId)
        .collection('ferramentas_obra')
        .where('status', isEqualTo: 'levada')
        .limit(1);

    final ferramentasEmUsoSnapshot = await ferramentasEmUsoQuery.get();

    if (ferramentasEmUsoSnapshot.docs.isNotEmpty && context.mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ação Bloqueada'),
          content: const Text('Não é possível finalizar a obra. Existem ferramentas que ainda não foram marcadas como "Retornada".'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finalizar Obra?'),
        content: const Text('Esta ação não pode ser desfeita. Deseja marcar esta obra como finalizada?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          TextButton(onPressed: () async {
            Navigator.of(ctx).pop();
            try {
              await FirebaseFirestore.instance.collection('obras').doc(obraId).update({'status': 'finalizada'});
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao finalizar obra: $e'), backgroundColor: Colors.red));
              }
            }
          }, child: const Text('Finalizar', style: TextStyle(color: Colors.green))),
        ],
      ),
    );
  }

  Widget _buildDetailCard(BuildContext context, String title, String subtitle, IconData icon, {Color? color, VoidCallback? onTap}) {
    final bool isTappable = onTap != null && subtitle != 'Não informado' && subtitle.trim().isNotEmpty;
    final bool isAddressCard = title == 'Endereço';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, size: 40, color: color),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 16,
            color: isTappable ? Theme.of(context).primaryColor : null,
          ),
        ),
        trailing: isTappable
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isAddressCard)
                    IconButton(
                      icon: const Icon(Icons.copy_outlined),
                      color: Theme.of(context).primaryColor,
                      tooltip: 'Copiar endereço',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: subtitle));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Endereço copiado!'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  Icon(Icons.open_in_new, color: Theme.of(context).primaryColor),
                ],
              )
            : null,
        onTap: isTappable ? onTap : null,
      ),
    );
  }
}

class _AnaliseObraTab extends StatefulWidget {
  final String obraId;
  final Map<String, dynamic> obraData;
  final double totalCustoMateriais;
  final double totalCustoCustomizado;

  const _AnaliseObraTab({
    super.key,
    required this.obraId,
    required this.obraData,
    required this.totalCustoMateriais,
    required this.totalCustoCustomizado,
  });

  @override
  State<_AnaliseObraTab> createState() => _AnaliseObraTabState();
}

class _AnaliseObraTabState extends State<_AnaliseObraTab> {
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  Widget build(BuildContext context) {
    final double valorCobrado = (widget.obraData['valorCobrado'] as num?)?.toDouble() ?? 0.0;
    final double custoTotal = widget.totalCustoMateriais + widget.totalCustoCustomizado;
    final double lucro = valorCobrado - custoTotal;
    final double roi = custoTotal > 0 ? (lucro / custoTotal) * 100 : 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                const Text('Resumo Financeiro', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem('Lucro Estimado', _currencyFormat.format(lucro), lucro >= 0 ? Colors.green : Colors.red),
                    _buildStatItem('ROI', '${roi.toStringAsFixed(1)}%', roi >= 0 ? Colors.blue : Colors.red),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        const Text('Comparativo: Cobrado vs Gasto', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: (valorCobrado > custoTotal ? valorCobrado : custoTotal) * 1.2,
              barTouchData: BarTouchData(enabled: true),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      switch (value.toInt()) {
                        case 0: return const Text('Cobrado');
                        case 1: return const Text('Gasto');
                        default: return const Text('');
                      }
                    },
                  ),
                ),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barGroups: [
                BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: valorCobrado, color: Colors.blue, width: 40, borderRadius: BorderRadius.circular(4))]),
                BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: custoTotal, color: Colors.orange, width: 40, borderRadius: BorderRadius.circular(4))]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),

        const Text('Composição dos Custos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (custoTotal > 0)
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 40,
                sections: [
                  PieChartSectionData(
                    value: widget.totalCustoMateriais,
                    title: 'Materiais',
                    color: Colors.green,
                    radius: 50,
                    titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  PieChartSectionData(
                    value: widget.totalCustoCustomizado,
                    title: 'Outros',
                    color: Colors.orange,
                    radius: 50,
                    titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                    
                  ),
                ],
              ),
            ),
          )
        else
          const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('Nenhum custo registrado ainda.'))),
        
        const SizedBox(height: 32),
        
        const Text('Progresso das Tarefas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _buildTarefasProgress(widget.obraId),
        
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildTarefasProgress(String obraId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('obras').doc(obraId).collection('tarefas').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Text('Nenhuma tarefa cadastrada.');

        final total = docs.length;
        final concluida = docs.where((d) => (d.data() as Map<String, dynamic>)['status'] == 'concluida').length;
        final percent = concluida / total;

        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: percent,
                minHeight: 15,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(percent == 1.0 ? Colors.green : Colors.blue),
              ),
            ),
            const SizedBox(height: 8),
            Text('$concluida de $total tarefas concluídas (${(percent * 100).toInt()}%)'),
          ],
        );
      },
    );
  }
}
