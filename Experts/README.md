# XAUUSD TrendRider EA (MT5)

Expert Advisor para MetaTrader 5 focado em **XAUUSD (Ouro)**, operando a cada tick,
seguindo a tendência do mercado e usando os próprios indicadores do EA para calcular
Stop Loss e Take Profit.

> Aviso: trading envolve risco. Nenhum EA garante lucro. Faça **backtest** e teste em
> **conta demo** antes de usar em conta real, e ajuste parâmetros ao seu broker.

## Instalação no MT5 (feita no SEU computador)

1. No MetaTrader 5, menu `Arquivo → Abrir Pasta de Dados`.
2. Copie `XAUUSD_TrendRider.mq5` para `MQL5/Experts/`.
3. Abra o MetaEditor (F4), selecione o arquivo e pressione **Compile** (F7).
4. No MT5, arraste o EA `XAUUSD_TrendRider` para um gráfico de **XAUUSD** (M5 recomendado).
5. Habilite **AutoTrading** (botão no topo do MT5).
6. Em "Comum", marque *Allow Algo Trading*.

## Lógica do EA

- **Timeframe de análise:** configurável (default M5), mas as decisões rodam a cada tick.
- **Tendência:** EMA 21 > EMA 55 e preço > EMA 200 → compra; abaixo → venda.
- **Confirmação de força:** ADX ≥ 20 e +DI/-DI alinhados com a tendência.
- **Filtro de exaustão:** RSI evita comprar topo (>70) e vender fundo (<30).
- **Multiplicação de operações:** até `InpMaxPositions` ordens simultâneas, com cooldown
  entre entradas (`InpMinSecondsBetween`).
- **SL/TP dinâmicos via ATR:**
  - SL = `InpAtrSLMult × ATR` (default 2.0).
  - TP = `InpAtrTPMult × ATR` (default 3.5).
- **Trailing stop** opcional baseado em ATR.
- **Inversão de tendência:** se `InpCloseOnReversal = true`, fecha posições contra-tendência.

## Parâmetros principais

| Parâmetro | Default | Descrição |
|---|---|---|
| `InpLot` | 0.01 | Lote fixo por ordem |
| `InpMaxPositions` | 8 | Máximo de posições simultâneas |
| `InpMinSecondsBetween` | 20 | Intervalo mínimo entre entradas (s) |
| `InpTF` | M5 | Timeframe dos indicadores |
| `InpEmaFast/Slow/Trend` | 21/55/200 | Períodos das EMAs |
| `InpAdxPeriod` / `InpAdxMin` | 14 / 20 | ADX e limite mínimo |
| `InpAtrPeriod` | 14 | Período ATR |
| `InpAtrSLMult` / `InpAtrTPMult` | 2.0 / 3.5 | Multiplicadores SL/TP |
| `InpUseTrailing` / `InpAtrTrailMult` | true / 2.0 | Trailing por ATR |
| `InpCloseOnReversal` | true | Fecha ao inverter tendência |

## Recomendações

- Rode primeiro o **Strategy Tester** no modo "Every tick based on real ticks" em XAUUSD M5.
- Otimize `InpAdxMin`, `InpAtrSLMult`, `InpAtrTPMult`, `InpMaxPositions` para seu broker.
- Confira que sua conta tem margem suficiente para múltiplas posições simultâneas.
