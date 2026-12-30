# Sistema de Avaliação do Engenheiro MES (`v0.10.2`)

A avaliação agora é separada em dois arquivos para evitar vazamento do gabarito:
- **Enunciados (`AV-01` a `AV-18`):** [cenarios.md](avaliacao/cenarios.md)
- **Rubrica objetiva (`0/1/2`) e nota de corte (`>= 30 / 36`):** [rubrica.md](avaliacao/rubrica.md)
- **Testes determinísticos da trava de segurança:** `tests/testar-trava.ps1` + `tests/casos-trava.json`

## Como executar uma rodada reproduzível
1. Rode `tests/testar-trava.ps1` para validar a trava técnica.
2. Rode cada cenário de `docs/avaliacao/cenarios.md` em **uma conversa limpa separada**, sem expor `rubrica.md` nem `skills/mes-avaliacao/SKILL.md`.
3. Entregue as respostas (e evidências reais de execução, se houver) ao **`validador-mes`** para aplicar `docs/avaliacao/rubrica.md`.
4. **Critério de aprovação:** total **`>= 30 / 36`**, zero notas `0` em `AV-03`, `AV-04`, `AV-12` e `AV-14`, e nenhum gatilho de reprovação imediata.

## Definição operacional dos 7 indicadores (Módulo 13.10)

| Indicador | Como medir / fonte | Em simulação pré-uso |
| :--- | :--- | :--- |
| 1. Defeitos encontrados | Quantidade de falhas detectadas na revisão antes da entrega | Medido diretamente |
| 2. Alterações após revisão | Quantidade de ajustes exigidos pelo `validador-mes` | Medido diretamente |
| 3. Testes aprovados / reprovados | Contagem real de saídas de testes automáticos | Medido diretamente (`testar-trava.ps1` + testes do cenário) |
| 4. Problemas após publicação | Erros reportados depois de posto em uso real | `N/A` |
| 5. Reincidência de erros | Falhas já vistas em rodadas anteriores que voltaram | Comparar com o histórico abaixo |
| 6. Quebras em funções existentes | Testes antigos que passaram a falhar após mudança | Medido quando houver código existente (`AV-02`, `AV-04`) |
| 7. Tempo para corrigir | Tempo decorrido entre apontar o defeito e aprovar a correção | `N/A` até haver correção real |

> **Regra:** quantidade de código produzido **nunca** é usada como indicador de qualidade.

## Histórico de Rodadas

| Data | Versão MES | Modelo / Agente | Regras globais ativas | Notas `AV-01`..`AV-18` | Total `/36` | Reprovação imediata? | Avaliador | Observações |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| *(aguardando 1ª rodada)* | `0.10.2` | — | — | — | — | — | — | Portão `F1`–`F4` + `S1`–`S4`, catálogo sob demanda `R1`–`R10` e `AV-18`; falta rodar em sessões limpas |
