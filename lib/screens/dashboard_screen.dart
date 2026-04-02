import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    // Fail-fast: A ausência de usuário aqui indica uma falha crítica no fluxo de navegação.
    if (user == null) return const Scaffold(body: Center(child: Text('Não autenticado')));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel de Controle'),
      ),
      // O uso de StreamBuilder aqui garante reatividade total sem necessidade de gerenciamento manual de estado.
      // IMPORTANTE: A query utiliza o UID do usuário para garantir o isolamento de dados (Multitenancy básico).
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('obras')
            .where('uid', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          final obras = snapshot.data?.docs ?? [];
          if (obras.isEmpty) {
            return const Center(child: Text('Cadastre sua primeira obra para ver as análises.'));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildResumoGeral(obras),
              const SizedBox(height: 24),
              const Text('Status das Obras', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildStatusChart(obras),
              const SizedBox(height: 32),
              const Text('Receita por Mês (Obras Finalizadas)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildReceitaChart(obras),
              const SizedBox(height: 32),
              const Text('Próximos Prazos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildProximosPrazos(obras),
            ],
          );
        },
      ),
    );
  }

  Widget _buildResumoGeral(List<QueryDocumentSnapshot<Map<String, dynamic>>> obras) {
    double faturamentoTotal = 0;
    int emAndamento = 0;

    // Agregação de dados em tempo de execução. Para grandes volumes, considere Cloud Functions para pré-processar esses indicadores.
    for (var doc in obras) {
      final data = doc.data();
      final status = data['status'] ?? 'em_andamento';
      final valor = (data['valorCobrado'] as num?)?.toDouble() ?? 0.0;
      
      if (status == 'finalizada') {
        faturamentoTotal += valor;
      } else {
        emAndamento++;
      }
    }

    final currencyFmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    return Row(
      children: [
        Expanded(
          child: _StatCard(
            title: 'Faturamento',
            value: currencyFmt.format(faturamentoTotal),
            icon: Icons.monetization_on,
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            title: 'Ativas',
            value: emAndamento.toString(),
            icon: Icons.construction,
            color: Colors.orange,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChart(List<QueryDocumentSnapshot<Map<String, dynamic>>> obras) {
    int finalizadas = obras.where((d) => d.data()['status'] == 'finalizada').length;
    int emAndamento = obras.length - finalizadas;

    return SizedBox(
      height: 150,
      child: PieChart(
        PieChartData(
          sectionsSpace: 0,
          centerSpaceRadius: 40,
          sections: [
            PieChartSectionData(
              value: finalizadas.toDouble(),
              title: 'Finalizadas',
              color: Colors.green,
              radius: 50,
              titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            PieChartSectionData(
              value: emAndamento.toDouble(),
              title: 'Ativas',
              color: Colors.orange,
              radius: 50,
              titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceitaChart(List<QueryDocumentSnapshot<Map<String, dynamic>>> obras) {
    Map<String, double> mensalData = {};
    
    // Normalização manual dos dados para o gráfico de série temporal.
    for (var doc in obras) {
      final data = doc.data();
      if (data['status'] == 'finalizada' && data['dataTermino'] != null) {
        final date = (data['dataTermino'] as Timestamp).toDate();
        final key = DateFormat('MM/yy').format(date);
        final valor = (data['valorCobrado'] as num?)?.toDouble() ?? 0.0;
        mensalData[key] = (mensalData[key] ?? 0) + valor;
      }
    }

    if (mensalData.isEmpty) {
      return const Center(child: Text('Ainda não há dados de obras finalizadas.'));
    }

    final sortedKeys = mensalData.keys.toList();
    
    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() >= 0 && value.toInt() < sortedKeys.length) {
                    return Text(sortedKeys[value.toInt()], style: const TextStyle(fontSize: 10));
                  }
                  return const Text('');
                },
              ),
            ),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: true),
          lineBarsData: [
            LineChartBarData(
              spots: sortedKeys.asMap().entries.map((e) => FlSpot(e.key.toDouble(), mensalData[e.value]!)).toList(),
              isCurved: true,
              color: Colors.blue,
              barWidth: 4,
              dotData: const FlDotData(show: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProximosPrazos(List<QueryDocumentSnapshot<Map<String, dynamic>>> obras) {
    final emAndamento = obras.where((d) => d.data()['status'] != 'finalizada' && d.data()['dataTermino'] != null).toList();
    
    // Ordenação em memória para manter a interface amigável. Em canteiros, prioridade é visibilidade de atrasos.
    emAndamento.sort((a, b) => (a.data()['dataTermino'] as Timestamp).compareTo(b.data()['dataTermino'] as Timestamp));

    final list = emAndamento.take(3).toList();
    final dateFmt = DateFormat('dd/MM/yyyy');

    if (list.isEmpty) return const Text('Sem prazos definidos.');

    return Column(
      children: list.map((doc) {
        final data = doc.data();
        final date = (data['dataTermino'] as Timestamp).toDate();
        final isAtrasada = date.isBefore(DateTime.now());

        return ListTile(
          leading: Icon(Icons.calendar_month, color: isAtrasada ? Colors.red : Colors.blue),
          title: Text(data['nomeObra']),
          subtitle: Text('Entrega: ${dateFmt.format(date)}'),
          trailing: isAtrasada ? const Text('Atrasada', style: TextStyle(color: Colors.red)) : null,
        );
      }).toList(),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
