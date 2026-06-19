import { useMemo, useState } from "react";

const codexDays = [
  66, 72, 58, 80, 35, 50, 61, 69, 43, 71, 55, 38, 92, 84, 78,
  52, 49, 96, 100, 73, 68, 45, 37, 26, 21, 32, 18, 24, 20, 16,
];

const claudeDays = [
  38, 44, 32, 56, 41, 52, 36, 40, 28, 47, 34, 65, 58, 42, 50,
  37, 29, 48, 46, 30, 26, 22, 18, 20, 16, 14, 12, 15, 11, 9,
];

const detailData = {
  gpt: {
    title: "GPT / Codex",
    subtitle: "Codex CLI",
    accent: "cyan",
    today: "276.0万",
    total: "3,842.1万",
    bars: [
      { label: "日 5 小时额度", value: 3, remain: "97%", reset: "16:43 重置" },
      { label: "周额度", value: 8, remain: "92%", reset: "4天 03:12" },
      { label: "今日 token", value: 72, remain: "276.0万", reset: "较昨日 +18%" },
    ],
    split: [
      { label: "输入", value: "235.6万" },
      { label: "缓存命中", value: "173.4万" },
      { label: "输出", value: "2.9万" },
    ],
  },
  claude: {
    title: "Claude Code",
    subtitle: "Cloak",
    accent: "lime",
    today: "12.7万",
    total: "456.8万",
    bars: [
      { label: "当前会话额度", value: 1, remain: "99%", reset: "17:10 重置" },
      { label: "周额度", value: 2, remain: "98%", reset: "6月22日 18:00" },
      { label: "Sonnet 周额度", value: 0, remain: "100%", reset: "暂无压力" },
    ],
    split: [
      { label: "输入", value: "0.4万" },
      { label: "缓存写入", value: "4.8万" },
      { label: "输出", value: "0.1万" },
    ],
  },
};

const formatDay = (index) => `6月${index + 1}日`;

function Icon({ name }) {
  return <span className="material-symbols-rounded" aria-hidden="true">{name}</span>;
}

function StatusPill() {
  return (
    <div className="status-pill">
      <span className="pulse" />
      本地实时
    </div>
  );
}

function Header({ view, onHome }) {
  return (
    <header className="topbar">
      <button className="brand-button" onClick={onHome} aria-label="返回首页">
        <span className="brand">vibe radar</span>
      </button>
      {view === "home" ? <StatusPill /> : <button className="back-button" onClick={onHome}><Icon name="arrow_back" />返回首页</button>}
      <div className="toolbar">
        <button aria-label="刷新数据"><Icon name="refresh" /></button>
        <button aria-label="设置"><Icon name="settings" /></button>
      </div>
    </header>
  );
}

function RadarHero() {
  return (
    <section className="radar-hero" aria-label="今日已消耗">
      <div className="source-side left">
        <span className="source-dot cyan" />
        <strong>Codex</strong>
        <b>263.3万</b>
        <small>95.4%</small>
      </div>
      <div className="radar">
        <div className="radar-ring outer" />
        <div className="radar-ring mid" />
        <div className="radar-ring inner" />
        <div className="radar-arc codex" />
        <div className="radar-arc claude" />
        <div className="radar-cross vertical" />
        <div className="radar-cross horizontal" />
        <div className="radar-center">
          <span>今日已消耗</span>
          <strong>276.0万</strong>
          <em>token</em>
        </div>
      </div>
      <div className="source-side right">
        <span className="source-dot lime" />
        <strong>Claude</strong>
        <b>12.7万</b>
        <small>4.6%</small>
      </div>
    </section>
  );
}

function MiniBars({ accent }) {
  const bars = accent === "cyan" ? [18, 32, 22, 44, 64, 35, 50, 26, 61, 72, 49, 30] : [12, 18, 30, 42, 24, 52, 38, 20, 16, 28, 18, 10];
  return (
    <div className={`mini-bars ${accent}`} aria-hidden="true">
      {bars.map((height, index) => <span key={index} style={{ height: `${height}%` }} />)}
    </div>
  );
}

function AccountRow({ id, data, onOpen }) {
  const previewBars = data.bars.slice(0, id === "gpt" ? 2 : 3);

  return (
    <button className={`account-row ${data.accent}`} onClick={() => onOpen(id)}>
      <div className={`account-mark ${data.accent}`}>
        <span>{id === "gpt" ? "GPT" : "CC"}</span>
      </div>
      <div className="account-name">
        <strong>{data.title}</strong>
        <span>{data.subtitle}</span>
        <small><span className="pulse" />运行中</small>
      </div>
      <div className="account-metrics">
        {previewBars.map((item) => (
          <div className="quota-preview" key={item.label}>
            <span>{item.label}</span>
            <strong>{item.remain}</strong>
            <small>{item.reset}</small>
          </div>
        ))}
        <div className="token-preview">
          <span>今日 token</span>
          <strong>{data.today}</strong>
          <MiniBars accent={data.accent} />
        </div>
      </div>
      <Icon name="chevron_right" />
    </button>
  );
}

function MonthHeatmap({ onOpen }) {
  const [hovered, setHovered] = useState(18);

  return (
    <section className="month-section">
      <div className="section-head">
        <h2>月视图 <span>6月</span></h2>
        <button onClick={onOpen}>点击查看每日详情 <Icon name="calendar_month" /></button>
      </div>
      <div className="heatmap">
        <div className="heatmap-labels">
          <span><i className="source-dot cyan" />Codex</span>
          <span><i className="source-dot lime" />Claude</span>
        </div>
        <div className="heatmap-grid">
          <div className="day-numbers">
            {codexDays.map((_, index) => <span key={index}>{index + 1}</span>)}
          </div>
          <div className="cells-row">
            {codexDays.map((value, index) => (
              <button
                key={index}
                className={`heat-cell cyan ${index === hovered ? "active" : ""}`}
                onMouseEnter={() => setHovered(index)}
                onFocus={() => setHovered(index)}
                onClick={onOpen}
                style={{ "--level": value }}
                aria-label={`${formatDay(index)} Codex ${value}万 token`}
              />
            ))}
          </div>
          <div className="cells-row">
            {claudeDays.map((value, index) => (
              <button
                key={index}
                className={`heat-cell lime ${index === hovered ? "active" : ""}`}
                onMouseEnter={() => setHovered(index)}
                onFocus={() => setHovered(index)}
                onClick={onOpen}
                style={{ "--level": value }}
                aria-label={`${formatDay(index)} Claude ${value}万 token`}
              />
            ))}
          </div>
          <div className="heat-tooltip" style={{ "--x": hovered + 1 }}>
            <strong>{formatDay(hovered)} · {codexDays[hovered] + claudeDays[hovered]}万 token</strong>
            <span><i className="source-dot cyan" />Codex {codexDays[hovered]}万</span>
            <span><i className="source-dot lime" />Claude {claudeDays[hovered]}万</span>
          </div>
        </div>
      </div>
      <div className="month-total">
        <span>总计（6月至今）</span>
        <b><i className="source-dot cyan" />Codex 3,842.1万</b>
        <b><i className="source-dot lime" />Claude 456.8万</b>
      </div>
    </section>
  );
}

function Home({ onDetail, onMonth }) {
  return (
    <>
      <RadarHero />
      <section className="accounts" aria-label="平台额度详情">
        <AccountRow id="gpt" data={detailData.gpt} onOpen={onDetail} />
        <AccountRow id="claude" data={detailData.claude} onOpen={onDetail} />
      </section>
      <MonthHeatmap onOpen={onMonth} />
    </>
  );
}

function DetailView({ account, onMonth }) {
  const data = detailData[account];
  return (
    <section className="detail-view">
      <div className="detail-title">
        <div className={`account-mark ${data.accent}`}><span>{account === "gpt" ? "GPT" : "CC"}</span></div>
        <div>
          <h1>{data.title}</h1>
          <p>{data.subtitle} · 自动采集</p>
        </div>
      </div>
      <div className="detail-hero">
        <span>今日 token</span>
        <strong>{data.today}</strong>
        <small>6月累计 {data.total}</small>
      </div>
      <div className="quota-list">
        {data.bars.map((bar) => (
          <div className="quota-bar" key={bar.label}>
            <div>
              <span>{bar.label}</span>
              <strong>{bar.remain}</strong>
              <small>{bar.reset}</small>
            </div>
            <div className="track"><i style={{ width: `${Math.max(2, bar.value)}%` }} /></div>
          </div>
        ))}
      </div>
      <div className="split-grid">
        {data.split.map((item) => (
          <div key={item.label}>
            <span>{item.label}</span>
            <strong>{item.value}</strong>
          </div>
        ))}
      </div>
      <button className="detail-month" onClick={onMonth}>
        查看月视图里的每日消耗
        <Icon name="calendar_month" />
      </button>
    </section>
  );
}

function MonthDetail() {
  const rows = useMemo(() => codexDays.map((codex, index) => ({
    day: index + 1,
    codex,
    claude: claudeDays[index],
    total: codex + claudeDays[index],
  })).sort((a, b) => b.total - a.total), []);

  return (
    <section className="month-detail">
      <div className="detail-title compact">
        <div>
          <h1>6月每日 token 消耗</h1>
          <p>Codex 与 Claude Code · 自动采集</p>
        </div>
        <strong>4,298.9万</strong>
      </div>
      <div className="calendar-board">
        {codexDays.map((value, index) => (
          <div className={`calendar-day ${index === 18 ? "selected" : ""}`} key={index}>
            <span>{index + 1}</span>
            <i style={{ height: `${Math.max(18, value)}%` }} />
            <b>{value + claudeDays[index]}</b>
          </div>
        ))}
      </div>
      <div className="daily-table">
        {rows.slice(0, 6).map((row) => (
          <div key={row.day}>
            <span>6月{row.day}日</span>
            <strong>{row.total}万 token</strong>
            <small>Codex {row.codex}万 · Claude {row.claude}万</small>
          </div>
        ))}
      </div>
    </section>
  );
}

function Footer() {
  return (
    <footer className="footer">
      <span><Icon name="check_circle" />采集正常</span>
      <span>刚刚同步</span>
      <span>仅本机</span>
      <button aria-label="关于"><Icon name="info" /></button>
    </footer>
  );
}

export function App() {
  const [view, setView] = useState("home");

  const openDetail = (account) => setView(account);
  const goHome = () => setView("home");

  return (
    <main className="stage">
      <div className="popover-shell">
        <Header view={view} onHome={goHome} />
        <div className="content">
          {view === "home" && <Home onDetail={openDetail} onMonth={() => setView("month")} />}
          {(view === "gpt" || view === "claude") && <DetailView account={view} onMonth={() => setView("month")} />}
          {view === "month" && <MonthDetail />}
        </div>
        <Footer />
      </div>
    </main>
  );
}
