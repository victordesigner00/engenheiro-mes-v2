# Módulos de Especialização (Separados do Núcleo)

Este diretório cumpre uma regra central do MES: **nunca misturar regras específicas de uma linguagem, banco ou framework dentro do núcleo universal de engenharia**.

## Como funcionará
Quando um projeto real exigir uma tecnologia específica, criamos um documento separado aqui (ex.: `frontend.md`, `backend.md`, `apis.md`, `bancos-de-dados.md`, `mobile.md`, `sistemas-distribuidos.md`, `infra-devops.md`), sempre:
- referenciando os princípios universais do núcleo (sem duplicá-los);
- explicando as convenções próprias daquela tecnologia;
- indicando riscos específicos e testes obrigatórios daquela área.

## Situação das regras globais já existentes no computador (revisadas na auditoria)
Em `~/.gemini/config/rules/` existem 7 regras condicionais (`api-security.md`, `database.md`, `git.md`, `nextjs-security.md`, `payments.md`, `supabase-security.md`, `testing.md`). Elas **não foram alteradas** nesta `v0.2.0`, mas já foram lidas e mapeadas:
- `api-security.md`, `database.md`, `nextjs-security.md`, `payments.md` e `supabase-security.md` contêm boas práticas úteis, mas algumas já trazem detalhes de projetos anteriores (ex.: Mercado Pago, Gmail, `order_id`, `profile_id`).
- `testing.md` cita comando exclusivo de TypeScript (`tsc --noEmit`) dentro de uma regra geral de testes.
- `git.md` mistura dica de PowerShell (Windows) com exemplos de commit de um projeto específico.

**Próximo passo (separado, quando você aprovar):** reorganizar essas regras como especializações limpas, sem misturá-las ao núcleo universal.
