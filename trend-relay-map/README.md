# Trend Relay Map [Harmony Algo]

Trend Relay Map is a trend continuation indicator that marks Buy or Sell on the closed bar when an established trend confirms it is still moving. It needs three successive 8-close blocks whose 25th percentile, median and 75th percentile all shift the same way, with each median step larger than 0.40 × ATR(21).

When that relay appears and price still sits between the newest block's median and its most favorable close, a watch starts. The closing trigger (best close ± 0.10 ATR) and the closing guard (the block median) are frozen. A Buy or Sell needs one close through the trigger within 8 bars. The watch ends without a signal on a close through the guard, on a jump more than 0.90 ATR past the trigger, or on timeout. Signals are at least 12 bars apart.

## TradingView

Open the [public TradingView script](https://www.tradingview.com/script/Y96jBoWL-Trend-Relay-Map-Harmony-Algo/) or paste the Community Pine or TXT file into Pine Editor and add it to the chart. Use standard candles. Set the "Trend Relay Buy" and "Trend Relay Sell" alerts to trigger once per bar close.

## MetaTrader 5

In MT5, choose File → Open Data Folder. Copy the EX5 into MQL5/Indicators, refresh Navigator, and attach the indicator. Use the MQ5 if you want to inspect or compile the source in MetaEditor. Popup and push alerts are optional and off by default. Push requires terminal notifications to be configured.

MetaEditor compiled the Community build with zero errors and warnings. On EURUSD H1, GBPUSD H4 and USDJPY D1 cached MT5 history, every closed bar matched an independent recomputation of the Pine logic, and the open bar emitted no signal. Popup and push delivery were not tested. Different feeds, bar history and sessions can change signals. Signals are deliberately rare, and a continuation can still fail. No prediction or return is guaranteed.

![MT5 Community on GBPUSD H4](TrendRelayMap-MT5-GBPUSD-H4.png)

Community source includes editable Harmony Algo branding. See [LICENSE.md](LICENSE.md). Explore premium TradingView indicators at [Harmony Algo](https://harmonyalgo.com).
