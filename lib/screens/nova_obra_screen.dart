import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NovaObraScreen extends StatefulWidget {
  const NovaObraScreen({super.key});

  @override
  State<NovaObraScreen> createState() => _NovaObraScreenState();
}

class _NovaObraScreenState extends State<NovaObraScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nomeObraController = TextEditingController();
  final _nomeClienteController = TextEditingController();
  final _enderecoController = TextEditingController();
  final _valorCobradoController = TextEditingController();

  DateTime? _dataInicio;
  DateTime? _dataTermino;

  bool isLoading = false;

  final _dateFmt = DateFormat('dd/MM/yyyy');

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
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usuário não autenticado.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_dataInicio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a data de início.')),
      );
      return;
    }

    setState(() => isLoading = true);
    String? obraId;

    try {
      final obraData = {
        'uid': uid,
        'nomeObra': _nomeObraController.text.trim(),
        'nomeCliente': _nomeClienteController.text.trim().isEmpty
            ? null
            : _nomeClienteController.text.trim(),
        'valorCobrado':
            double.tryParse(_valorCobradoController.text.replaceAll(',', '.')) ?? 0.0,
        'endereco': _enderecoController.text.trim(),
        'dataInicio': Timestamp.fromDate(_dataInicio!),
        'dataTermino': _dataTermino != null ? Timestamp.fromDate(_dataTermino!) : null,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'em_andamento',
      };

      final docRef = await FirebaseFirestore.instance.collection('obras').add(obraData);
      obraId = docRef.id;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }

    if (obraId != null && mounted) {
      // O uso de addPostFrameCallback é essencial para evitar colisões entre a reconstrução do widget e a navegação.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        try {
          // pushReplacementNamed é utilizado para remover a tela de formulário da pilha de navegação.
          await Navigator.of(context, rootNavigator: true)
              .pushReplacementNamed('/obra/detalhes', arguments: obraId);
        } catch (navError) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Falha ao navegar para detalhes da obra')),
            );
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nova Obra'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _nomeObraController,
                decoration: const InputDecoration(
                  labelText: 'Nome da obra',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da obra' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nomeClienteController,
                decoration: const InputDecoration(
                  labelText: 'Cliente (opcional)',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _enderecoController,
                decoration: const InputDecoration(
                  labelText: 'Endereço',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o endereço' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valorCobradoController,
                decoration: const InputDecoration(
                  labelText: 'Valor cobrado (R\$)',
                  border: OutlineInputBorder(),
                ),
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
                  Expanded(
                    child: InkWell(
                      onTap: () => _selecionarData(isInicio: true),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data de início',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          _dataInicio != null ? _dateFmt.format(_dataInicio!) : 'Selecionar',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _selecionarData(isInicio: false),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data de término (opcional)',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          _dataTermino != null ? _dateFmt.format(_dataTermino!) : 'Selecionar',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _salvar,
                  icon: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: const Text('Salvar obra'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
