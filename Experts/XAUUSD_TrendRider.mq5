//+------------------------------------------------------------------+
//|                                          XAUUSD_TrendRider.mq5   |
//|                 Expert Advisor trend-following para XAUUSD (Gold)|
//+------------------------------------------------------------------+
#property copyright "XAUUSD TrendRider"
#property version   "1.00"
#property strict

#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>
#include <Trade/SymbolInfo.mqh>

CTrade          trade;
CPositionInfo   pos;
CSymbolInfo     sym;

//--- parametros de entrada
input string   InpSymbolOverride   = "";          // Simbolo (vazio = grafico atual, ex: XAUUSD)
input double   InpLot              = 0.01;        // Lote por ordem
input int      InpMagic            = 20260417;    // Magic number
input int      InpMaxPositions     = 8;           // Maximo de posicoes simultaneas
input int      InpMinSecondsBetween= 20;          // Intervalo minimo entre entradas (segundos)

//--- periodos dos indicadores
input ENUM_TIMEFRAMES InpTF        = PERIOD_M5;   // Timeframe de analise
input int      InpEmaFast          = 21;          // EMA rapida
input int      InpEmaSlow          = 55;          // EMA lenta
input int      InpEmaTrend         = 200;         // EMA de tendencia principal
input int      InpAdxPeriod        = 14;          // Periodo ADX
input double   InpAdxMin           = 20.0;        // ADX minimo (tendencia forte)
input int      InpAtrPeriod        = 14;          // Periodo ATR
input int      InpRsiPeriod        = 14;          // Periodo RSI
input double   InpRsiBuyMax        = 70.0;        // RSI teto para comprar
input double   InpRsiSellMin       = 30.0;        // RSI piso para vender

//--- gestao de risco dinamica
input double   InpAtrSLMult        = 2.0;         // Multiplicador ATR para SL
input double   InpAtrTPMult        = 3.5;         // Multiplicador ATR para TP
input bool     InpUseTrailing      = true;        // Ativar trailing stop
input double   InpAtrTrailMult     = 2.0;         // Multiplicador ATR no trailing
input bool     InpCloseOnReversal  = true;        // Fechar tudo ao reverter tendencia

//--- controle de sessao
input bool     InpUseTimeFilter    = false;       // Filtrar por horario
input int      InpHourStart        = 8;           // Hora inicio (servidor)
input int      InpHourEnd          = 22;          // Hora fim (servidor)

//--- handles dos indicadores
int hEmaFast = INVALID_HANDLE;
int hEmaSlow = INVALID_HANDLE;
int hEmaTrend= INVALID_HANDLE;
int hAdx     = INVALID_HANDLE;
int hAtr     = INVALID_HANDLE;
int hRsi     = INVALID_HANDLE;

string TradeSymbol = "";
datetime lastEntryTime = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   TradeSymbol = (InpSymbolOverride == "") ? _Symbol : InpSymbolOverride;

   if(!sym.Name(TradeSymbol))
     {
      Print("Falha ao selecionar simbolo: ", TradeSymbol);
      return(INIT_FAILED);
     }
   sym.RefreshRates();

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(TradeSymbol);
   trade.SetDeviationInPoints(30);
   trade.SetAsyncMode(false);

   hEmaFast = iMA(TradeSymbol, InpTF, InpEmaFast, 0, MODE_EMA, PRICE_CLOSE);
   hEmaSlow = iMA(TradeSymbol, InpTF, InpEmaSlow, 0, MODE_EMA, PRICE_CLOSE);
   hEmaTrend= iMA(TradeSymbol, InpTF, InpEmaTrend,0, MODE_EMA, PRICE_CLOSE);
   hAdx     = iADX(TradeSymbol, InpTF, InpAdxPeriod);
   hAtr     = iATR(TradeSymbol, InpTF, InpAtrPeriod);
   hRsi     = iRSI(TradeSymbol, InpTF, InpRsiPeriod, PRICE_CLOSE);

   if(hEmaFast==INVALID_HANDLE || hEmaSlow==INVALID_HANDLE || hEmaTrend==INVALID_HANDLE ||
      hAdx==INVALID_HANDLE || hAtr==INVALID_HANDLE || hRsi==INVALID_HANDLE)
     {
      Print("Falha ao criar handles de indicadores");
      return(INIT_FAILED);
     }

   Print("XAUUSD_TrendRider iniciado em ", TradeSymbol, " TF=", EnumToString(InpTF));
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   if(hEmaFast!=INVALID_HANDLE)  IndicatorRelease(hEmaFast);
   if(hEmaSlow!=INVALID_HANDLE)  IndicatorRelease(hEmaSlow);
   if(hEmaTrend!=INVALID_HANDLE) IndicatorRelease(hEmaTrend);
   if(hAdx!=INVALID_HANDLE)      IndicatorRelease(hAdx);
   if(hAtr!=INVALID_HANDLE)      IndicatorRelease(hAtr);
   if(hRsi!=INVALID_HANDLE)      IndicatorRelease(hRsi);
  }

//+------------------------------------------------------------------+
bool GetBuf(int handle, int buffer, int shift, double &val)
  {
   double tmp[];
   if(CopyBuffer(handle, buffer, shift, 1, tmp) != 1) return(false);
   val = tmp[0];
   return(true);
  }

//+------------------------------------------------------------------+
bool ReadIndicators(double &emaFast, double &emaSlow, double &emaTrend,
                    double &adx, double &plusDI, double &minusDI,
                    double &atr, double &rsi)
  {
   if(!GetBuf(hEmaFast, 0, 0, emaFast))  return(false);
   if(!GetBuf(hEmaSlow, 0, 0, emaSlow))  return(false);
   if(!GetBuf(hEmaTrend,0, 0, emaTrend)) return(false);
   if(!GetBuf(hAdx,  0, 0, adx))         return(false);
   if(!GetBuf(hAdx,  1, 0, plusDI))      return(false);
   if(!GetBuf(hAdx,  2, 0, minusDI))     return(false);
   if(!GetBuf(hAtr,  0, 0, atr))         return(false);
   if(!GetBuf(hRsi,  0, 0, rsi))         return(false);
   return(true);
  }

//+------------------------------------------------------------------+
int TrendDirection(double emaFast, double emaSlow, double emaTrend,
                   double adx, double plusDI, double minusDI, double rsi, double price)
  {
   if(adx < InpAdxMin) return(0);

   bool bullish = (emaFast > emaSlow) && (price > emaTrend) && (plusDI > minusDI) && (rsi < InpRsiBuyMax);
   bool bearish = (emaFast < emaSlow) && (price < emaTrend) && (minusDI > plusDI) && (rsi > InpRsiSellMin);

   if(bullish) return(+1);
   if(bearish) return(-1);
   return(0);
  }

//+------------------------------------------------------------------+
int CountOwnPositions(int &buys, int &sells)
  {
   buys = 0; sells = 0;
   int total = PositionsTotal();
   for(int i=0; i<total; i++)
     {
      if(!pos.SelectByIndex(i)) continue;
      if(pos.Symbol() != TradeSymbol) continue;
      if(pos.Magic()  != InpMagic)    continue;
      if(pos.PositionType() == POSITION_TYPE_BUY)  buys++;
      else if(pos.PositionType() == POSITION_TYPE_SELL) sells++;
     }
   return(buys + sells);
  }

//+------------------------------------------------------------------+
bool WithinSession()
  {
   if(!InpUseTimeFilter) return(true);
   MqlDateTime t; TimeToStruct(TimeCurrent(), t);
   if(InpHourStart <= InpHourEnd)
      return(t.hour >= InpHourStart && t.hour < InpHourEnd);
   return(t.hour >= InpHourStart || t.hour < InpHourEnd);
  }

//+------------------------------------------------------------------+
double NormalizeLot(double lot)
  {
   double step = sym.LotsStep();
   double mn   = sym.LotsMin();
   double mx   = sym.LotsMax();
   if(step <= 0) step = 0.01;
   lot = MathRound(lot/step) * step;
   if(lot < mn) lot = mn;
   if(lot > mx) lot = mx;
   return(NormalizeDouble(lot, 2));
  }

//+------------------------------------------------------------------+
void OpenTrade(int direction, double atr)
  {
   sym.RefreshRates();
   double price = (direction > 0) ? sym.Ask() : sym.Bid();
   double slDist = InpAtrSLMult * atr;
   double tpDist = InpAtrTPMult * atr;

   double minStop = sym.StopsLevel() * sym.Point();
   if(slDist < minStop) slDist = minStop + sym.Point();
   if(tpDist < minStop) tpDist = minStop + sym.Point();

   double sl = (direction > 0) ? price - slDist : price + slDist;
   double tp = (direction > 0) ? price + tpDist : price - tpDist;

   sl = NormalizeDouble(sl, sym.Digits());
   tp = NormalizeDouble(tp, sym.Digits());

   double lot = NormalizeLot(InpLot);
   bool ok = false;
   if(direction > 0)
      ok = trade.Buy(lot, TradeSymbol, 0.0, sl, tp, "TrendRider BUY");
   else
      ok = trade.Sell(lot, TradeSymbol, 0.0, sl, tp, "TrendRider SELL");

   if(ok) lastEntryTime = TimeCurrent();
   else   PrintFormat("Falha ao abrir %s: ret=%d %s", (direction>0?"BUY":"SELL"), trade.ResultRetcode(), trade.ResultComment());
  }

//+------------------------------------------------------------------+
void ManagePositions(int direction, double atr)
  {
   int total = PositionsTotal();
   double trailDist = InpAtrTrailMult * atr;
   double minStop = sym.StopsLevel() * sym.Point();
   if(trailDist < minStop) trailDist = minStop + sym.Point();

   for(int i = total - 1; i >= 0; i--)
     {
      if(!pos.SelectByIndex(i)) continue;
      if(pos.Symbol() != TradeSymbol) continue;
      if(pos.Magic()  != InpMagic)    continue;

      ulong ticket = pos.Ticket();
      long type = pos.PositionType();

      if(InpCloseOnReversal && direction != 0)
        {
         if(type == POSITION_TYPE_BUY  && direction < 0) { trade.PositionClose(ticket); continue; }
         if(type == POSITION_TYPE_SELL && direction > 0) { trade.PositionClose(ticket); continue; }
        }

      if(!InpUseTrailing) continue;

      sym.RefreshRates();
      double newSL = 0.0;
      double curSL = pos.StopLoss();
      double curTP = pos.TakeProfit();

      if(type == POSITION_TYPE_BUY)
        {
         newSL = NormalizeDouble(sym.Bid() - trailDist, sym.Digits());
         if(newSL > curSL && (sym.Bid() - newSL) >= minStop)
            trade.PositionModify(ticket, newSL, curTP);
        }
      else if(type == POSITION_TYPE_SELL)
        {
         newSL = NormalizeDouble(sym.Ask() + trailDist, sym.Digits());
         if((curSL == 0 || newSL < curSL) && (newSL - sym.Ask()) >= minStop)
            trade.PositionModify(ticket, newSL, curTP);
        }
     }
  }

//+------------------------------------------------------------------+
void OnTick()
  {
   if(!sym.RefreshRates()) return;

   double emaFast, emaSlow, emaTrend, adx, plusDI, minusDI, atr, rsi;
   if(!ReadIndicators(emaFast, emaSlow, emaTrend, adx, plusDI, minusDI, atr, rsi)) return;
   if(atr <= 0) return;

   double price = (sym.Ask() + sym.Bid()) / 2.0;
   int direction = TrendDirection(emaFast, emaSlow, emaTrend, adx, plusDI, minusDI, rsi, price);

   ManagePositions(direction, atr);

   if(direction == 0) return;
   if(!WithinSession()) return;
   if(TimeCurrent() - lastEntryTime < InpMinSecondsBetween) return;

   int buys=0, sells=0;
   int opened = CountOwnPositions(buys, sells);
   if(opened >= InpMaxPositions) return;

   if(direction > 0 && buys  < InpMaxPositions) OpenTrade(+1, atr);
   if(direction < 0 && sells < InpMaxPositions) OpenTrade(-1, atr);
  }
//+------------------------------------------------------------------+
