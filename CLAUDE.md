# CLAUDE.md — Política do projeto

Este repositório é um trabalho acadêmico de modelagem de banco de dados OLTP para uma locadora de veículos. É a Parte I da Avaliação 01 de Modelagem de Data Warehouse.

## Pipeline obrigatório

Qualquer trabalho técnico neste repo DEVE seguir a ordem abaixo. Nunca pule etapas.

1. **Fase conceitual** → delegar ao subagente `modelador-conceitual`
2. **Revisão da fase conceitual** → delegar ao subagente `revisor-adversarial`
3. **Humano aprova ou pede iteração** (não prosseguir sem aprovação)
4. **Fase lógica + física** → delegar ao subagente `projetista-relacional`
5. **Revisão das fases lógica e física** → delegar ao subagente `revisor-adversarial` (uma vez para cada)
6. **Humano aprova ou pede iteração**
7. **Consolidação final** → delegar ao subagente `documentador`

## Regras de roteamento

- Pedidos do tipo "modele X", "desenhe as entidades", "faça o ER" → `modelador-conceitual`
- Pedidos envolvendo "tabelas", "SQL", "DDL", "chaves estrangeiras", "normalização" → `projetista-relacional`
- Pedidos do tipo "revise", "verifique", "tem problema", "quebra alguma coisa" → `revisor-adversarial`
- Pedidos do tipo "gera o PDF", "prepara entrega", "monta o README" → `documentador`

## Quando NÃO usar subagentes

- Perguntas conceituais do humano ("o que é uma entidade fraca?") — responda direto, não delegue.
- Correções pequenas de digitação ou formato — faça direto.
- Dúvidas sobre o enunciado — leia `docs/enunciado.md` e responda direto.

## Humano no loop

Após cada subagente terminar, pare e mostre o resultado ao humano. NÃO encadeie subagentes automaticamente sem aprovação entre eles. A única exceção é o `revisor-adversarial`, que pode ser chamado imediatamente após cada fase para acelerar.

## Artefatos canônicos

| Fase       | Arquivo produzido                  | Produzido por           |
| ---------- | ---------------------------------- | ----------------------- |
| Conceitual | `conceitual/modelo-conceitual.md`  | `modelador-conceitual`  |
| Lógico     | `logico/esquema-logico.md`         | `projetista-relacional` |
| Físico     | `fisico/schema.sql`                | `projetista-relacional` |
| Dicionário | `dicionario/dicionario-dados.md`   | `projetista-relacional` |
| Revisões   | `docs/revisao-*.md`                | `revisor-adversarial`   |
| Relatório  | `docs/relatorio-final.md` + `.pdf` | `documentador`          |
| README     | `README.md` na raiz                | `documentador`          |

## Regras de commit

Depois de cada fase aprovada pelo humano:

```
git add .
git commit -m "feat({fase}): {resumo curto}"
```

## Identificação do grupo

O arquivo `docs/grupo.md` contém os nomes completos e DREs. Todo artefato deve referenciá-lo no cabeçalho. O enunciado é explícito: arquivos sem identificação do grupo são descartados.

## Referências bibliográficas de apoio

Colocadas em `docs/referencias/` quando necessário:

- Elmasri & Navathe, 7ª ed. — caps. 3, 4, 6, 7, 9, 10, 14
