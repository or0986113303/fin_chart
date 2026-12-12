import '../models/moon_phase.dart';
import 'app_strings.dart';

/// Traditional Chinese texts, the default language.
///
/// This is the text resource of scripts/check_language.sh: CJK is allowed in
/// the content of string literals here and nowhere else. Comments and code
/// (including expressions inside interpolations) stay English.
final class AppStringsZhHant extends AppStrings {
  const AppStringsZhHant();

  @override
  String get languageName => '繁體中文';
  @override
  String get menuTooltip => '選單';
  @override
  String get language => '語言';
  @override
  String get aboutMenu => '關於';
  @override
  String appVersion(String version, String build) => '$version（建置 $build）';
  @override
  String get developmentBuild => '開發版本';

  @override
  String get watchlistTitle => '自選商品';
  @override
  String get refresh => '重新整理';
  @override
  String get addSymbol => '加入商品';
  @override
  String get remove => '移除';
  @override
  String get retry => '重試';
  @override
  String get liveReconnecting => '即時連線中斷，重新連線中';
  @override
  String pricesError(String market, String detail) =>
      '無法取得 $market 的報價：$detail';
  @override
  String get emptyWatchlistHint => '按右下角「＋」加入商品';
  @override
  String symbolAlreadyInWatchlist(String symbol) => '$symbol 已在自選清單中';
  @override
  String get searchHint => '輸入商品代碼，例如 BTCUSDT';
  @override
  String get searchNoMatch => '找不到符合的商品；按 Enter 可直接加入輸入的代碼';

  @override
  String get indicators => '指標';
  @override
  String get noData => '沒有資料';
  @override
  String get fitPrices => '價格範圍貼合 K 線';
  @override
  String ohlcLegend(String open, String high, String low, String close) =>
      '開 $open  高 $high  低 $low  收 $close';
  @override
  String bandLegend(String label, String upper, String middle, String lower) =>
      '$label 上 $upper  中 $middle  下 $lower';
  @override
  String moonPhaseName(MoonPhase phase) => switch (phase) {
        MoonPhase.newMoon => '新月',
        MoonPhase.fullMoon => '滿月',
      };
  @override
  String moonPhaseLegend(String name, String moment) => '$name $moment UTC';

  @override
  String networkError(String detail) => '無法連線到行情伺服器：$detail';
  @override
  String serverError(int status, String detail) => '行情伺服器回應 $status：$detail';

  @override
  String get panePrice => '主圖（K 線）';
  @override
  String get paneVolume => '成交量';
  @override
  String get paneDelta => 'Delta／CVD';
  @override
  String get paneRsi => 'RSI';
  @override
  String get paneMacd => 'MACD';
  @override
  String get paneMvrv => 'MVRV Z';

  @override
  String get holdersTitle => '持幣分布';
  @override
  String get holdersHint => '長期與短期持有者，或各錢包規模持有的 BTC 與 ETH';
  @override
  String get holdersFormTime => '持有時間';
  @override
  String get holdersFormAmount => '錢包規模';
  @override
  String get holdersMoreThanYear => '一年以上';
  @override
  String get holdersLessThanYear => '一年以內';
  @override
  String get holdersUnsupported => '僅支援 BTC 與 ETH';
  @override
  String get holdersBtcOnly => '錢包規模僅支援 BTC';
  @override
  String get holdersLoading => '載入中…';
  @override
  String get holdersUnavailable => '無法取得數值，點此重試';
  @override
  String holdersDay(String date) => date;
  @override
  String holdersDaily(String date) => '$date（全日）';
  @override
  String holdersLatest(String date) => '最新 $date';
  @override
  String get stablecoinTitle => '穩定幣增發／贖回';
  @override
  String get stablecoinHint => '每日 USDT 與 USDC 的增發與贖回量';
  @override
  String get stablecoinFormIssuedRedeemed => '增發／贖回';
  @override
  String get stablecoinFormNet => '淨變化';
  @override
  String get stablecoinLoading => '載入中…';
  @override
  String get stablecoinUnavailable => '無法取得數值，點此重試';
  @override
  String stablecoinDay(String date) => date;
  @override
  String stablecoinDaily(String date) => '$date（全日）';
  @override
  String stablecoinWeek(String date) => '$date 當週';
  @override
  String stablecoinLatest(String date) => '最新 $date';
  @override
  String get mvrvLoading => '載入中…';
  @override
  String get mvrvUnavailable => '無法取得數值，點此重試';
  @override
  String get mvrvUnsupported => '此資產沒有鏈上數據';

  @override
  String get moonPhasesTitle => '月相';

  @override
  String get moonPhasesHint => '在所有圖表標出新月與滿月';

  @override
  String get dateLinesTitle => '日期分隔線';

  @override
  String get dateLinesHint => '依時間週期標出日、週、月或年的起點，套用於所有圖表';
  @override
  String mvrvLatest(String value, String date) => '最新 $value（$date）';
  @override
  String get cvdLabelNone => 'CVD';
  @override
  String get cvdLabelDaily => 'CVD（每日）';
  @override
  String get cvdLabelWeekly => 'CVD（每週）';

  @override
  String get marketKindSpot => '現貨';

  @override
  String get marketKindPerpetual => '永續合約';

  @override
  String sourceAndKind(String source, String kind) => '$source · $kind';

  @override
  String chartTitleSemantics(String symbol, String source, String kind) =>
      '$symbol，$source，$kind';

  @override
  String get perpetualMark => '永續';

  @override
  String get searchAll => '全部';

  @override
  String searchFailed(String source) => '無法搜尋 $source';

  @override
  String get searchRetry => '重試';

  @override
  String get rowNotLive => '未即時更新';

  @override
  String listingTitle(String symbol, String source, String? kind) =>
      kind == null ? '$symbol · $source' : '$symbol · $source · $kind';

  @override
  String paneOff(String pane) => '$pane（未開啟）';
  @override
  String get moveUp => '上移';
  @override
  String get moveDown => '下移';
  @override
  String get apply => '套用';
  @override
  String get applyMacd => '套用 MACD 參數';
  @override
  String get maSectionTitle => '均線指標';
  @override
  String get noIndicators => '尚未加入任何指標';
  @override
  String get maPeriodLabel => '週期（例如 50、100、200）';
  @override
  String get addMovingAverage => '新增均線';
  @override
  String maPeriodError(int min, int max) => '週期需為 $min–$max 的整數';
  @override
  String get maDuplicate => '相同的均線已存在';
  @override
  String get bollingerTitle => '布林通道（主圖）';
  @override
  String get period => '週期';
  @override
  String get bollingerMultiplier => '標準差倍數';
  @override
  String bollingerError(
    int min,
    int max,
    String minMultiplier,
    String maxMultiplier,
  ) =>
      '週期需為 $min–$max，倍數需為 $minMultiplier–$maxMultiplier';
  @override
  String get volumeTitle => '成交量（副圖）';
  @override
  String get volumeMaPeriod => '成交量均線週期';
  @override
  String periodRangeError(int min, int max) => '週期需為 $min–$max';
  @override
  String get deltaSectionTitle => '成交量差 Delta／CVD（同一副圖）';
  @override
  String get deltaHistogram => 'Delta 柱狀圖';
  @override
  String get deltaHistogramHint => '每根 K 線的主動買量減主動賣量';
  @override
  String get cvdLine => 'CVD 累積線';
  @override
  String get cvdLineHint => 'Delta 的累計，從載入的第一根 K 線或每個時段（UTC）開始';
  @override
  String get cvdResetNone => '不重置';
  @override
  String get cvdResetDaily => '每日';
  @override
  String get cvdResetWeekly => '每週';
  @override
  String get rsiTitle => 'RSI（副圖）';
  @override
  String get rsiPeriod => 'RSI 週期';
  @override
  String get macdTitle => 'MACD（副圖）';
  @override
  String get macdFast => '快線';
  @override
  String get macdSlow => '慢線';
  @override
  String get macdSignal => '訊號';
  @override
  String macdError(int min, int max) => '週期需為 $min–$max，且快線小於慢線';
  @override
  String get paneOrderTitle => '圖表順序';
  @override
  String get paneOrderHint => '由上到下排列；未開啟的副圖不會顯示，但會保留位置';
  @override
  String get resetChart => '重設此圖表';
  @override
  String resetChartMessage(String symbol) =>
      '$symbol 的指標會回到預設組，所有週期的圖表都會回到預設視圖。';
  @override
  String get makeDefault => '設為預設';
  @override
  String makeDefaultMessage(String symbol) =>
      '之後第一次開啟的商品會使用 $symbol 的指標設定；其他商品維持不變。';
  @override
  String get cancel => '取消';
  @override
  String get confirm => '確定';
  @override
  String get sort => '排序';
  @override
  String get sortManual => '手動順序';
  @override
  String get sortNameAsc => '名稱 A 到 Z';
  @override
  String get sortNameDesc => '名稱 Z 到 A';
  @override
  String get sortPriceAsc => '價格由低到高';
  @override
  String get sortPriceDesc => '價格由高到低';
  @override
  String get sortChangeAsc => '漲跌幅由低到高';
  @override
  String get sortChangeDesc => '漲跌幅由高到低';
  @override
  String get rowMenu => '更多操作';
  @override
  String get listAll => '全部';
  @override
  String get newGroup => '新增群組';
  @override
  String get renameGroup => '重新命名群組';
  @override
  String get deleteGroup => '刪除群組';
  @override
  String deleteGroupMessage(String name) => '要刪除群組「$name」嗎？其中的商品仍會留在「全部」。';
  @override
  String get groupName => '群組名稱';
  @override
  String get groupNameEmpty => '請輸入群組名稱';
  @override
  String get groupNameDuplicate => '這個名稱已被使用';
  @override
  String groupNameTooLong(int max) => '名稱最多 $max 個字';
  @override
  String get save => '儲存';
  @override
  String get emptyGroupHint => '這個群組還沒有商品；可以按 + 新增，或從「全部」的列選單加入。';
  @override
  String get groups => '群組';
  @override
  String get noGroupsHint => '還沒有群組；請先在清單上方按「新增群組」。';
  @override
  String symbolAlreadyInGroup(String symbol, String group) =>
      '$symbol 已在「$group」中';
  @override
  String get toolHorizontalLine => '水平線';
  @override
  String get toolTrendLine => '趨勢線';

  @override
  String get toolFibonacci => '斐波那契回撤';
  @override
  String get toolText => '文字';

  @override
  String get toolVerticalLine => '垂直線';
  @override
  String get deleteDrawing => '刪除繪圖';
  @override
  String get noteAddTitle => '新增文字';
  @override
  String get noteEditTitle => '編輯文字';
  @override
  String get noteHint => '輸入文字';
  @override
  String get drawingStyleTooltip => '樣式';
  @override
  String get drawingStyleTitle => '繪圖樣式';
  @override
  String get drawingColorLabel => '顏色';
  @override
  String get drawingWidthLabel => '線寬';
  @override
  String get drawingTextSizeLabel => '文字大小';
  @override
  String drawingColorOption(int n) => '顏色 $n';
  @override
  String drawingSizeOption(int n) => '大小 $n';
  @override
  String get alert => '警示';
  @override
  String get alertOff => '關閉';
  @override
  String get alertOnce => '一次';
  @override
  String get alertEveryTime => '每次';
  @override
  String get alerts => '警示清單';
  @override
  String get noAlertsHint => '還沒有警示；在圖表上選取一條線，再開啟它的警示。';
  @override
  String get alertStateWaiting => '等待中';
  @override
  String get alertStateTriggered => '已觸發';
  @override
  String get alertStateOff => '已關閉';
  @override
  String get horizontalLine => '水平線';
  @override
  String get trendLine => '趨勢線';
  @override
  String get openChart => '開啟圖表';
  @override
  String get deleteAlert => '刪除警示';
  @override
  String get notificationsOff => '通知已關閉：警示只會在 App 顯示於前景時出現。';
  @override
  String get allowNotifications => '允許通知';
  @override
  String get alertChannelName => '價格警示';
  @override
  String alertTitle(String symbol) => '$symbol 價格警示';
  @override
  String alertBody(String level, String price) => '已到達 $level，目前 $price';
  @override
  String alertFired(String symbol, String level, String price) =>
      '$symbol 已到達 $level（目前 $price）';
}
