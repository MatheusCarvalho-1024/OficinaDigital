import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

// Este serviço deve ser utilizado estritamente em ambiente de desenvolvimento ou para demonstração.
class DemoDataService {
  // UID fixo para garantir que os dados gerados sejam visíveis para a conta de demonstração.
  static const String targetUid = 'gas1KtbBdth3RIaq35BSzSKQ6WC3';
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Random _random = Random();

  Future<void> generateFullDemo() async {
    List<String> materialIds = [];
    final materiais = [
      {'nome': 'Cimento CP-II 50kg', 'unidade': 'Saco'},
      {'nome': 'Tijolo Baiano 8 Furos', 'unidade': 'Milheiro'},
      {'nome': 'Areia Média', 'unidade': 'm³'},
      {'nome': 'Brita #1', 'unidade': 'm³'},
      {'nome': 'Cano PVC 100mm', 'unidade': 'Barra'},
      {'nome': 'Fio Flexível 2,5mm', 'unidade': 'Rolo 100m'},
      {'nome': 'Tinta Acrílica Branca 18L', 'unidade': 'Lata'},
      {'nome': 'Argamassa AC-III', 'unidade': 'Saco 20kg'},
      {'nome': 'Piso Porcelanato 60x60', 'unidade': 'm²'},
      {'nome': 'Telha Portuguesa', 'unidade': 'Unidade'},
    ];

    for (var mat in materiais) {
      final doc = await _db.collection('materiais').add({
        ...mat,
        'uid': targetUid,
        // O uso de serverTimestamp é obrigatório para evitar inconsistências entre relógios locais.
        'createdAt': FieldValue.serverTimestamp(),
      });
      materialIds.add(doc.id);
    }

    List<String> ferramentaIds = [];
    final ferramentas = [
      {'nome': 'Furadeira de Impacto Bosch', 'quantidadeTotal': 3},
      {'nome': 'Serra Mármore (Makita)', 'quantidadeTotal': 2},
      {'nome': 'Nível Laser', 'quantidadeTotal': 1},
      {'nome': 'Betoneira 400L', 'quantidadeTotal': 1},
      {'nome': 'Martelete Perfurador', 'quantidadeTotal': 2},
      {'nome': 'Esmerilhadeira 4.1/2', 'quantidadeTotal': 3},
      {'nome': 'Andaime Tubular (Par)', 'quantidadeTotal': 10},
      {'nome': 'Escada Extensível Alumínio', 'quantidadeTotal': 2},
    ];

    for (var fer in ferramentas) {
      final doc = await _db.collection('ferramentas').add({
        ...fer,
        'uid': targetUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      ferramentaIds.add(doc.id);
    }

    final obrasData = [
      {'nome': 'Reforma Apto 402 - Centro', 'cliente': 'Ricardo Silva', 'mes': 1, 'status': 'finalizada', 'valor': 15000.0},
      {'nome': 'Pintura Fachada Ed. Alpha', 'cliente': 'Cond. Alpha', 'mes': 2, 'status': 'finalizada', 'valor': 28000.0},
      {'nome': 'Manutenção Telhado Sítio', 'cliente': 'Maria Oliveira', 'mes': 3, 'status': 'finalizada', 'valor': 8500.0},
      {'nome': 'Reforma Cozinha Industrial', 'cliente': 'Restaurante Sabor', 'mes': 4, 'status': 'em_andamento', 'valor': 32000.0},
      {'nome': 'Construção Muro Condomínio', 'cliente': 'José Santos', 'mes': 4, 'status': 'em_andamento', 'valor': 12000.0},
      {'nome': 'Instalação Elétrica Galpão', 'cliente': 'Logística S.A', 'mes': 5, 'status': 'em_andamento', 'valor': 45000.0},
      {'nome': 'Pintura Interna Escola Step', 'cliente': 'Escola Step', 'mes': 5, 'status': 'em_andamento', 'valor': 18500.0},
      {'nome': 'Reforma Banheiro Suíte', 'cliente': 'Ana Paula', 'mes': 5, 'status': 'em_andamento', 'valor': 7200.0},
      {'nome': 'Troca de Piso Escritório', 'cliente': 'Advocacia Lima', 'mes': 6, 'status': 'em_andamento', 'valor': 14000.0},
      {'nome': 'Instalação Hidráulica Jardim', 'cliente': 'Pedro Rocha', 'mes': 6, 'status': 'em_andamento', 'valor': 5800.0},
      {'nome': 'Reforma Fachada Loja X', 'cliente': 'Grupo Varejo', 'mes': 6, 'status': 'em_andamento', 'valor': 22000.0},
    ];

    for (var o in obrasData) {
      final mes = o['mes'] as int;
      final dtInicio = DateTime(2026, mes, 5);
      final dtTermino = DateTime(2026, mes + 1, 10);

      final obraDoc = await _db.collection('obras').add({
        'uid': targetUid,
        'nomeObra': o['nome'],
        'nomeCliente': o['cliente'],
        'endereco': 'Rua Exemplo, $mes - Bairro Demo',
        'valorCobrado': o['valor'],
        'status': o['status'],
        'dataInicio': Timestamp.fromDate(dtInicio),
        'dataTermino': Timestamp.fromDate(dtTermino),
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Criação de subcoleções simulando um modelo de dados relacional em NoSQL.
      
      await _db.collection('obras').doc(obraDoc.id).collection('custos').add({
        'titulo': 'Mão de Obra Especializada',
        'valor': (o['valor'] as double) * 0.3,
        'descricao': 'Pagamento de subempreiteiros',
        'uid': targetUid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      for (int i = 0; i < 3; i++) {
        final matIdx = _random.nextInt(materiais.length);
        final matId = materialIds[matIdx];
        final matNome = materiais[matIdx]['nome'];
        await _db.collection('obras').doc(obraDoc.id).collection('materiais_obra').add({
          'materialId': matId,
          'nomeMaterial': matNome,
          'quantidadeComprada': _random.nextInt(10) + 1.0,
          'precoPago': _random.nextInt(100) + 20.0,
          'uid': targetUid,
          'dataCompra': FieldValue.serverTimestamp(),
        });
      }

      final tarefas = ['Fundação/Preparação', 'Execução Principal', 'Acabamento', 'Limpeza Final'];
      for (var t in tarefas) {
        await _db.collection('obras').doc(obraDoc.id).collection('tarefas').add({
          'titulo': t,
          'status': o['status'] == 'finalizada' ? 'concluida' : (_random.nextBool() ? 'concluida' : 'pendente'),
          'uid': targetUid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      for (int i = 0; i < 2; i++) {
        final ferIdx = _random.nextInt(ferramentas.length);
        await _db.collection('obras').doc(obraDoc.id).collection('ferramentas_obra').add({
          'ferramentaId': ferramentaIds[ferIdx],
          'nomeFerramenta': ferramentas[ferIdx]['nome'],
          'quantidadeLevada': 1,
          'status': o['status'] == 'finalizada' ? 'retornada' : 'levada',
          'dataLevada': FieldValue.serverTimestamp(),
          'uid': targetUid,
        });
      }
    }
  }
}
