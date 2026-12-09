# Close Location Divergence [Harmony Algo]

Close location measures where a candle closed inside its own range: 0 at the low, 1 at the high. A swing low scores the average close location of its last three candles, and swing highs use the mirrored value. A Buy needs a lower closing low whose score is at least 0.10 above the previous swing low. Sell mirrors this at highs.

Swings come from closing prices and turn after a 1.5 × ATR(14) retracement, so the signal appears several bars after the extreme. An amber line links diverging swings and its label shows both scores. Non-diverging pairs get a faint grey line. While a signal is active, a grey line marks the closing invalidation and an amber line a 1R level. The panel records how past signals on the loaded history resolved: 1R first, invalidated first, or no result within 30 bars.

## TradingView

Open the [public TradingView script](https://www.tradingview.com/script/9AAfPsYp-Close-Location-Divergence-Harmony-Algo/) or paste the Community Pine or TXT file into Pine Editor and add it to the chart. Use standard candles. Set the Buy and Sell alerts to trigger once per bar close.

![TradingView Community on BTCUSDT 4h](CloseLocationDivergence-Community-TradingView-BTCUSDT-4h.png)

## MetaTrader 5

In MT5, choose File → Open Data Folder. Copy the EX5 into MQL5/Indicators, refresh Navigator, and attach the indicator. Use the MQ5 if you want to inspect or compile the source in MetaEditor. Popup and push alerts are optional and off by default. Push requires terminal notifications to be configured.

MetaEditor compiled the Community build with zero errors and warnings. On EURUSD H1, GBPUSD H4 and USDJPY D1 cached MT5 history, every bar matched an independent recomputation of the Pine logic, and the open bar emitted no signal. Popup and push delivery were not tested. Different feeds, bar history and sessions can change signals. No prediction or return is guaranteed.

![MT5 Community on GBPUSD H4](CloseLocationDivergence-MT5-GBPUSD-H4.png)

Community source includes editable Harmony Algo branding. See [LICENSE.md](LICENSE.md). Explore premium TradingView indicators at [Harmony Algo](https://harmonyalgo.com).
