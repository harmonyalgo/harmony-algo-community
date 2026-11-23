# Pullback Effort Shift [Harmony Algo]

Pullback Effort Shift marks a trend-continuation setup after two countertrend blocks. The second block must make less net progress per unit of close-to-close travel. Once the setup qualifies, a dashed line marks the level that price must reclaim.

![AAPL 15-minute TradingView Buy example](PullbackEffortShift-TradingView.png)

![GBPUSD four-hour MetaTrader 5 Buy example](PullbackEffortShift-MT5.png)

## Install and use

- TradingView: open the [public script](https://www.tradingview.com/script/nniwaDKb-Pullback-Effort-Shift-Harmony-Algo/) or paste the Community TXT/Pine file in Pine Editor and add it to a standard candle chart. Use the Buy or Sell alert with Once Per Bar Close.
- MT5: choose File → Open Data Folder and place the EX5 in MQL5/Indicators. Refresh Navigator, then add the indicator to a chart. The MQ5 is the editable source. Popup and mobile push alerts are separately opt-in. MT5 uses equivalent arrows and text.

Both editions use four bars per block, an eight-bar confirmation window and a twelve-bar gap between attempts by default. A Buy/Sell appears only on a confirming close. Signals are selective. Price can reverse after confirmation, and the setup can expire or invalidate. Platform, session and broker data differences can change signals.

## Verification

TradingView compiled and displayed the branded copy on BTCUSDT H4. The Community file adds comments and a visual table to the approved decision and alert logic. MT5 compiled with zero errors and zero warnings. Native EURUSD H1 and GBPUSD H4 checks covered 4,969 closed bars and 16 signals and matched the independent reference on the same MT5 data. Live alert delivery was not tested.

The source watermark can be edited. Explore the current Premium offering at [Harmony Algo](https://harmonyalgo.com/).
