# WearCover — Vida Útil & Rastreabilidade de Revestimentos

Aplicação **Flutter Web** integrada ao **Cloud Firestore** e **Firebase Hosting** para controle preditivo de desgaste por ultrassom, rastreabilidade por CPF (`EECCSSAA`), geração de relatórios técnicos e análise histórica de trocas de revestimentos de britadores (`BR-01` a `BR-04`).

🌐 **Produção:** [https://wearcover.web.app](https://wearcover.web.app)

---

## Principais Funcionalidades

### 1. Dashboard Geral (Cockpit Executivo)
- Visão consolidada dos britadores **`BR-01` (Mandíbula)**, **`BR-02` (Cônico HP300)** e **`BR-03` / `BR-04` (Cônicos HP200)**.
- KPIs globais da planta: britadores ativos, próxima parada prevista, revestimento limitante e taxa média de desgaste (`mm/h`).
- Seleção interativa por componente instalado exibindo o horímetro da última medição (`Novo` quando `0h`), gráfico de perfil de espessura e data prevista de troca.
- Filtro de regime operacional com cálculo dinâmico para:
  - `8h (1 turno)`
  - `16h (2 turnos)`
  - `18h (2 turnos)` *(padrão atual da operação)*
  - `24h (3 turnos)`

### 2. Revestimentos Ativos & Rastreabilidade CPF (`EECCSSAA`)
- Cadastro de novas montagens com geração automática de **CPF único** (`EE` Equipamento + `CC` Componente + `SS` Sequencial + `AA` Ano), **Fabricante**, **Perfil**, **Nº Doc (Requisição SAP)**, **Horímetro Inicial Tractian / Prod**, **Observações** e medição inicial **M0** (Pontos `A`, `B`, `C`, `D`).
- Registro de medições intermediárias de ultrassom com cálculo automático de desgaste acumulado, taxa global (`mm/h`), taxa de intervalo, limite de descarte (`25%` padrão), ponto limitante e projeção de troca nos 4 regimes.
- Gráfico de linha do **Perfil de Espessura** (`M0`, `Atual` e `Limite de Descarte`).

### 3. Histórico de Trocas & Comparativo de Fornecedores
- Integrado à coleção `historico_trocas` no Firestore.
- **Gráfico de Comparativo por Fornecedor:** barras agrupadas comparando **Mediana (h)** e **Maior Tempo / Recorde (h)** de cada fabricante frente à **Mediana Geral**.
- **Gráfico Cronológico vs. Mediana (±5%):** exibe o desempenho de cada substituição em ordem cronológica (verde acima de `+5%`, azul na mediana `±5%`, vermelho abaixo de `-5%`).
- **Tabela completa:** exibe **Horímetro Tractian LOA** (base padrão dos gráficos) e **Horímetro Prod** (planilha interna da mina), Tonelagem ROM processada, `Ton/h`, Perfil, Fabricante, Nº Doc SAP e Observações.
- Modal dedicado de troca/descarte que atualiza o ciclo ativo e alimenta automaticamente os gráficos do histórico.

### 4. Relatórios Técnicos (Editor HTML & PDF)
- Geração de relatório em **2 páginas A4** (com margens padronizadas):
  - **Página 1:** dividida por componente (ex.: Manto e Bojo), com tabela resumo + horímetro da última medição, gráfico em linha de perfil de espessura, análise técnica, projeções por regime e recomendações.
  - **Página 2:** memória de cálculo detalhada e fórmulas aplicadas ponto a ponto.
- Opção de abrir o **Editor HTML Interativo** (para ajustes diretos no navegador antes de imprimir/salvar em PDF) ou **baixar PDF** diretamente.

### 5. Calculadora Rápida & Tema Claro/Escuro
- Aba **Calculadora Rápida (Avulsa)** para simulações instantâneas com presets de `HP300` e `HP200`.
- Alternância entre **Modo Claro** e **Modo Escuro** na barra superior com persistência via `SharedPreferences`.

---

## Estrutura do Projeto

```text
lib/
├── main.dart                          # Entrada da aplicação, navegação por abas e estado principal
├── firebase_options.dart              # Configuração Firebase (Web/Android/iOS)
├── models/
│   ├── calculo_resultado.dart         # Estruturas de cálculo e regimes operacionais padrão
│   ├── ciclo_revestimento.dart        # Ciclo de vida do revestimento (CPF, specs, medições)
│   ├── equipamento.dart               # Britadores (BR-01 a BR-04) e medidas padrão
│   ├── medicao.dart                   # Medições de ultrassom (A, B, C, D)
│   └── registro_troca.dart            # Registro histórico de trocas (Tractian, Prod, ROM)
├── services/
│   ├── calculo_service.dart           # Motor de cálculo de desgaste, taxas e projeções
│   ├── cpf_service.dart               # Geração e validação do código CPF (EECCSSAA)
│   ├── historico_trocas_service.dart  # Cálculo de mediana, ±5% e ranking por fornecedor
│   ├── html_relatorio_service.dart    # Gerador do relatório HTML editável (2 páginas A4)
│   ├── pdf_service.dart               # Gerador do relatório PDF nativo
│   └── storage_service.dart           # Integração com Cloud Firestore
├── theme/
│   └── app_theme.dart                 # Tema Claro/Escuro e ThemeController
└── widgets/
    ├── card_equipamento.dart          # Cabeçalho do britador selecionado
    ├── card_revestimento.dart         # Card analítico de cada revestimento ativo
    ├── dashboard_cockpit_view.dart    # Cockpit Executivo (BR-01 ao BR-04)
    ├── dialog_descartar_ciclo.dart    # Modal de troca/descarte e lançamento manual
    ├── dialog_nova_medicao.dart       # Modal de nova medição de ultrassom
    ├── dialog_novo_ciclo.dart         # Modal de instalação de novo revestimento
    ├── dialog_relatorio_opcoes.dart   # Modal de configuração do relatório
    ├── grafico_desgaste.dart          # Gráfico de linha (Perfil de Espessura)
    ├── historico_trocas_view.dart     # Aba Histórico de Trocas com gráficos e tabela
    └── tabela_regimes.dart            # Tabela de projeção por regime operacional
test/
├── calculo_service_test.dart
├── cpf_service_test.dart
├── historico_trocas_service_test.dart
├── html_relatorio_service_test.dart
└── widget_test.dart
```

---