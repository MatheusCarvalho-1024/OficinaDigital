 # Oficina Digital
App para gestão técnica de canteiros de obra. O projeto resolve o problema de perda de ativos (ferramentas) e falta de previsibilidade financeira em reformas e construções de pequeno/médio porte.

🎯 O que o app resolve
**Controle de Ativos:** Fluxo de check-out/check-in de ferramentas entre o inventário global e obras específicas, evitando perdas e duplicidade de alocação.
**Gestão de Insumos:** Separação entre materiais de catálogo (gerenciados) e despesas *ad-hoc* (insumos de última hora), permitindo o cálculo real do custo por projeto.
**Saúde Financeira:** Dashboards de ROI e lucro bruto comparando o valor orçado vs. o gasto real acumulado durante a execução.
**Operação em Campo:** Persistência offline agressiva via Firestore para garantir que o app funcione em locais com conectividade instável.

## 🛠 Arquitetura e Decisões Técnicas
**UI Reativa:** Implementação baseada em `StreamBuilders` aninhados para refletir mudanças no banco de dados em tempo real sem necessidade de gerenciadores de estado complexos.
**Integridade Referencial:** Regras de negócio que bloqueiam o encerramento de obras caso existam pendências críticas (tarefas não concluídas ou ferramentas não devolvidas ao estoque).       
**Escalabilidade de Dados:** Uso de `collectionGroup` para consultas agregadas em subcoleções, otimizando a busca de ferramentas em uso em todo o ecossistema do usuário.
**Deep Linking:** Integração nativa com Google Maps/Apple Maps para geolocalização dos canteiros via esquemas `geo:` e `maps:`.

## 📦 Módulos Principais
**Painel Geral:** Métricas de faturamento e cronograma de entregas.
**Inventário:** Gestão de catálogo de materiais e ferramentas disponíveis.
**Módulo de Obra:** Detalhamento de custos, notas de campo, tarefas e alocação de equipamentos.
**Análise:** Visualização gráfica da composição de custos e progresso operacional.
