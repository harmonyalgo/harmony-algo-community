# Failed Breakout Retest [Harmony Algo]

A reversal overlay for a breakout that closes outside a recent extreme, returns inside, then rejects a separate retest of the same level. Sell marks an upper breakout that failed. Buy marks the mirror image below a prior low. The signal is confirmed at candle close.

[Official TradingView script](https://www.tradingview.com/script/mKc6n6zx-Failed-Breakout-Retest-Harmony-Algo/) · [Free downloads](https://harmonyalgo.com/free-indicators/failed-breakout-retest/)

## Installation

- **TradingView:** Open the Community TXT or Pine source, paste it into Pine Editor, and add it to a standard candle chart. Select the Buy or Sell condition when creating an alert.
- **MetaTrader 5:** Open **File → Open Data Folder → MQL5 → Indicators**, copy the EX5 there, and refresh Navigator. Add the indicator to a chart. The MQ5 source can also be compiled in MetaEditor. Pop-up and push alerts are off by default and can be enabled separately. Push alerts require a configured MetaQuotes ID.

## Defaults and limits

The reference is the high or low of the previous 48 candles, fixed when a close breaks it by 0.20 of prior 21-bar ATR. Price has 12 candles to return inside and 18 more to reject a retest. The retest starts on the inside side of the level, reaches within 0.15 ATR and closes between 0.15 and 1.25 ATR inside with a directional body of at least 0.10 ATR. A renewed close 0.20 ATR outside cancels the setup. The indicator handles one setup at a time. Fast moves that skip the retest can pass without a label.

The MT5 signals use the same closed-bar rules and their own broker data. Chart objects and session-gap line spacing can differ. The indicator places no orders and supplies no exit rule or performance forecast.

## Verification

- TradingView: Community script compiled. All 413 aligned AAPL 15-minute closed bars matched the official build's two label and two alert conditions, including three signal events.
- MT5: MetaEditor reported zero errors and warnings for the Community EX5. Attached in the native terminal, EURUSD H1 and GBPUSD H4 returned 4,969 closed bars and 31 events. Both MT5 variants matched the independent reference and each other. Sampled open bars emitted no signal. Completed signal values remained stable on repeat reads. Actual popup or push delivery was not tested.
- Community branding is editable in the source. See [Harmony Algo](https://harmonyalgo.com/) for the Premium TradingView product.

![TradingView Community on AAPL 15m](FailedBreakoutRetest-TradingView.png)
![MetaTrader 5 Community on GBPUSD H4](FailedBreakoutRetest-MT5.png)
