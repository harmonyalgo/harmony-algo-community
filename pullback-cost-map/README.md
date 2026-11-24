# Pullback Cost Map [Harmony Algo]

Track two volume-weighted price references on a standard candlestick chart. The blue line begins at a confirmed structural breakout. An amber line becomes visible when the subsequent correction meets the minimum depth and age. Its average starts on the bar after the impulse peak.

A Buy requires the close to exceed the pullback VWAP and the preceding three-bar high. Sell mirrors these rules. Distance limits avoid entries that are already far beyond the threshold or the pullback extreme. At entry the pullback reference and the invalidation price freeze. An X marks a later close through that price. The signal and its alert share the same closed-bar event.

## TradingView

Open the [public TradingView script](https://www.tradingview.com/script/6jJwYOwR-Pullback-Cost-Map-Harmony-Algo/) or paste the Community Pine or TXT file into Pine Editor and add it to the chart. Configure Buy, Sell or Closing Invalidation alerts once per bar close.

The Community build was compiled on TradingView. All plots and alert flags matched the clean build over 399 closed BTCUSDT 1h bars.

![TradingView Community on BTCUSDT 1h](PullbackCostMap-TradingView.png)

## MetaTrader 5

In MT5, choose File → Open Data Folder. Copy the EX5 into MQL5/Indicators, refresh Navigator, and attach the indicator. Use the MQ5 if you want to inspect or compile the source in MetaEditor. Popup and push alerts are optional and off by default. Push requires terminal notifications to be configured.

The MT5 version defaults to tick volume and can use real volume when the broker provides it. The lines and panel remain, with no shaded fill between the lines in MT5. Different feed volume, bar history and sessions can change signals. Use symbols with consistent volume in the chosen mode. No prediction or return is guaranteed.

MetaEditor compiled the Community build with zero errors and warnings. MT5 charts on EURUSD H1 and GBPUSD H4 were tested on broker history. The open bar emitted no signal, and popup/push delivery was not tested.

![MT5 Community on GBPUSD H4](PullbackCostMap-MT5.png)

Community source includes editable Harmony Algo branding. See [LICENSE.md](LICENSE.md). Explore premium TradingView indicators at [Harmony Algo](https://harmonyalgo.com).
