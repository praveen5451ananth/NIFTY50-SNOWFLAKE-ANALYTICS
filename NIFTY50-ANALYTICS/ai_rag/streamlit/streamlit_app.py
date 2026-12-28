"""NIFTY50 AI — Stock Market Intelligence Assistant (Streamlit in Snowflake).

Pages: AI Chat Assistant · Market Intelligence · Portfolio Strategy · Pipeline Intelligence · Knowledge Explorer.
All numbers come from Snowflake queries at runtime; nothing is hardcoded.
"""

from __future__ import annotations

import json
import sys
import uuid
from pathlib import Path

# Local development from the repository: make ../python and ../config importable.
# In Streamlit in Snowflake all modules are deployed flat next to this file.
_ROOT = Path(__file__).resolve().parent
for _p in (_ROOT / ".." / "python",):
    if _p.exists() and str(_p) not in sys.path:
        sys.path.insert(0, str(_p.resolve()))

import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
import streamlit as st
from plotly.subplots import make_subplots

import ai_logger
import knowledge_retriever
import query_router
from analyst_service import run_template
from guardrails import DISCLAIMER, mask_error
from snowflake_session import load_config, run_query

CFG = load_config()
NAVY, EMERALD, WHITE = "#0B1F3A", "#10B981", "#FFFFFF"
PALETTE = [EMERALD, "#1E3A8A", "#F59E0B", "#0EA5E9", "#EF4444", "#8B5CF6", "#14B8A6", "#64748B", "#EC4899", "#84CC16", "#A16207", "#334155"]

st.set_page_config(page_title="NIFTY50 AI", page_icon="📈", layout="wide")

st.markdown(
    f"""
<style>
  .stApp {{ background-color: #F7FAFC; }}
  [data-testid="stSidebar"] {{ background-color: {NAVY}; }}
  [data-testid="stSidebar"] * {{ color: {WHITE} !important; }}
  [data-testid="stSidebar"] input, [data-testid="stSidebar"] [data-baseweb="select"] * {{ color: {NAVY} !important; }}
  h1, h2, h3 {{ color: {NAVY}; font-family: 'Inter', 'Segoe UI', sans-serif; }}
  .hero {{ background: linear-gradient(90deg, {NAVY} 0%, #12305A 70%, {EMERALD} 140%); color: {WHITE};
           padding: 18px 24px; border-radius: 14px; margin-bottom: 14px; }}
  .hero h1 {{ color: {WHITE}; margin: 0; font-size: 1.6rem; }}
  .hero p {{ color: #CFE9DF; margin: 4px 0 0 0; }}
  div[data-testid="stMetric"] {{ background: {WHITE}; border: 1px solid #E2E8F0; border-left: 5px solid {EMERALD};
           border-radius: 10px; padding: 10px 14px; box-shadow: 0 1px 2px rgba(11,31,58,.06); }}
  div[data-testid="stMetricValue"] {{ color: {NAVY}; }}
  .src {{ font-size: .82rem; color: #475569; }}
  .pill {{ display:inline-block; background:#E6F7F1; color:{NAVY}; border-radius:999px; padding:2px 10px;
           margin:2px 4px 2px 0; font-size:.78rem; border:1px solid #B7E8D6; }}
  .stButton>button {{ border-radius: 8px; border: 1px solid {EMERALD}; color: {NAVY}; }}
  .stButton>button:hover {{ background: {EMERALD}; color: {WHITE}; }}
</style>""",
    unsafe_allow_html=True,
)


# ----------------------------------------------------------------------------
# Session / identity
# ----------------------------------------------------------------------------
def current_user() -> str | None:
    try:
        return st.user.user_name
    except Exception:
        return None


def is_admin() -> bool:
    user = (current_user() or "").upper()
    return user in {u.upper() for u in CFG["app"].get("admin_users", [])}


if "session_id" not in st.session_state:
    st.session_state.session_id = str(uuid.uuid4())
st.session_state.setdefault("messages", [])
st.session_state.setdefault("feedback", {})


def hero(title: str, subtitle: str) -> None:
    st.markdown(f"<div class='hero'><h1>{title}</h1><p>{subtitle}</p></div>", unsafe_allow_html=True)


def style_fig(fig: go.Figure, height: int = 380) -> go.Figure:
    fig.update_layout(height=height, margin=dict(l=10, r=10, t=40, b=10), plot_bgcolor=WHITE, paper_bgcolor=WHITE,
                      font=dict(color=NAVY), legend=dict(orientation="h", y=-0.18), colorway=PALETTE)
    fig.update_xaxes(gridcolor="#EEF2F7")
    fig.update_yaxes(gridcolor="#EEF2F7")
    return fig


def fmt_num(v, digits=2, suffix=""):
    if v is None or (isinstance(v, float) and pd.isna(v)):
        return "—"
    return f"{float(v):,.{digits}f}{suffix}"


# ----------------------------------------------------------------------------
# Cached data access (bind parameters only)
# ----------------------------------------------------------------------------
@st.cache_data(ttl=600, show_spinner=False)
def q(sql: str, params: tuple = ()) -> pd.DataFrame:
    return run_query(sql, list(params))


@st.cache_data(ttl=600, show_spinner=False)
def template(name: str, params_json: str = "{}") -> pd.DataFrame:
    return run_template(name, json.loads(params_json)).data


def to_dt(df: pd.DataFrame, *cols: str) -> pd.DataFrame:
    for c in cols:
        if c in df.columns:
            df[c] = pd.to_datetime(df[c])
    return df


def render_chart(df: pd.DataFrame, chart: dict | None, key: str) -> None:
    if not chart or df is None or df.empty:
        return
    x, ys, color = chart.get("x"), [y for y in chart.get("y", []) if y in df.columns], chart.get("color")
    if x not in df.columns or not ys:
        return
    data = df.copy()
    if color and color not in data.columns:
        color = None
    if chart["type"] == "line":
        if "DATE" in x.upper() or "MONTH" in x.upper():
            data[x] = pd.to_datetime(data[x])
        if len(ys) > 1 and not color:
            fig = px.line(data, x=x, y=ys)
        elif len(ys) > 1:
            long = data.melt(id_vars=[x, color], value_vars=ys, var_name="SERIES", value_name="VALUE")
            long["SERIES"] = long[color].astype(str) + " · " + long["SERIES"]
            fig = px.line(long, x=x, y="VALUE", color="SERIES")
        else:
            fig = px.line(data, x=x, y=ys[0], color=color)
    else:
        if len(ys) > 1:
            long = data.melt(id_vars=[x], value_vars=ys, var_name="SERIES", value_name="VALUE")
            fig = px.bar(long, x=x, y="VALUE", color="SERIES", barmode="group")
        else:
            fig = px.bar(data, x=x, y=ys[0], color=color, barmode="group")
    st.plotly_chart(style_fig(fig, 360), width="stretch", key=key)


# ----------------------------------------------------------------------------
# Shared: render an assistant response (sources, SQL, chart, feedback)
# ----------------------------------------------------------------------------
def render_evidence(meta: dict, key: str) -> None:
    df = meta.get("data")
    if df is not None and not df.empty:
        render_chart(df, meta.get("chart"), key=f"chart_{key}")
    chunks = meta.get("chunks") or []
    if chunks:
        pills = "".join(f"<span class='pill'>[{i}] {c['title']}</span>" for i, c in enumerate(chunks, start=1))
        st.markdown(f"<div class='src'>Sources: {pills}</div>", unsafe_allow_html=True)
    with st.expander("Evidence, SQL and source details", expanded=False):
        cols = st.columns(4)
        cols[0].caption(f"Intent: **{meta.get('intent')}**")
        cols[1].caption(f"Route: **{meta.get('route')}**")
        cols[2].caption(f"Model: **{meta.get('model') or '—'}**")
        cols[3].caption(f"Latency: **{meta.get('latency_ms', 0) / 1000:.1f}s**")
        if meta.get("sql"):
            st.markdown(f"**[SQL]** `{meta.get('sql_source')}` · tables: {', '.join(meta.get('tables') or [])}")
            st.code(meta["sql"], language="sql")
            if meta.get("params"):
                st.caption(f"Bind parameters: {meta['params']}")
            if df is not None:
                st.dataframe(df.head(500), width="stretch", hide_index=True)
                if len(df) > 500:
                    st.caption(f"Showing 500 of {len(df):,} rows.")
        for i, c in enumerate(chunks, start=1):
            st.markdown(f"**[{i}] {c['title']}** — `{c['document_type']}` · source `{c['source'] or 'n/a'}` · "
                        f"as of {c['as_of_date'] or 'n/a'} · chunk `{c['chunk_id']}`")
            st.markdown(f"<div class='src'>{c['text'][:1200]}</div>", unsafe_allow_html=True)
            if is_admin():
                st.caption(f"cosine={c['cosine_similarity']} · reranker={c['reranker_score']} · text_match={c['text_match']}")
        if meta.get("notes") and is_admin():
            st.caption("Diagnostics: " + " | ".join(meta["notes"]))


def render_feedback(log_id: str | None, key: str) -> None:
    if not log_id:
        return
    if log_id in st.session_state.feedback:
        st.caption("Thanks for the feedback.")
        return
    choice = st.feedback("thumbs", key=f"fb_{key}")
    if choice is not None:
        ai_logger.log_feedback(log_id, st.session_state.session_id, current_user(), 1 if choice == 1 else -1)
        st.session_state.feedback[log_id] = choice
        st.toast("Feedback recorded")


def response_meta(resp) -> dict:
    sql = resp.sql_result
    return {
        "intent": resp.intent, "route": resp.route, "model": resp.model, "latency_ms": resp.latency_ms,
        "log_id": resp.log_id, "status": resp.status, "notes": resp.notes,
        "chunks": [c.__dict__ for c in resp.chunks],
        "sql": sql.sql if sql is not None else None, "sql_source": sql.source if sql is not None else None,
        "tables": sql.tables if sql is not None else [], "params": sql.params if sql is not None else [],
        "data": sql.data.head(10000) if sql is not None else None, "chart": sql.chart if sql is not None else None,
    }


def ask(question: str, history: list[dict], page: str, filters: dict | None = None, k: int | None = None):
    with st.spinner("Retrieving evidence from Snowflake and generating a grounded answer…"):
        return query_router.answer_question(question, history, st.session_state.session_id, current_user(),
                                            page=page, filters=filters, search_limit=k)


# ============================================================================
# Page 1 — AI Chat Assistant
# ============================================================================
SUGGESTED = [
    "Explain the overall project architecture.",
    "Which sector had the highest CAGR in the available historical data?",
    "Compare IT and Healthcare annual performance.",
    "Show the top five companies by historical return.",
    "Plot historical closing prices for Infosys.",
    "Compare CORE4_EQUAL and IT_HC_5050 strategies.",
    "Why did the portfolio require rebalancing?",
    "What is the latest watermark date?",
    "Explain the difference between stream offsets, watermarks and file manifests.",
    "How many records were inserted and updated in the latest relevant batch?",
]


def page_chat():
    hero("NIFTY50 AI — Stock Market Intelligence Assistant",
         "Grounded answers from Cortex Search, Cortex Analyst and verified Snowflake SQL · historical data only")
    with st.sidebar:
        st.markdown("### Chat settings")
        doc_types = st.multiselect("Restrict knowledge categories", query_router.DOC_TYPES, key="chat_doc_types")
        ref = query_router.reference_data()
        sector = st.selectbox("Sector filter", [""] + [s["SECTOR_CODE"] for s in ref["sectors"]], key="chat_sector")
        company = st.selectbox("Company filter", [""] + [c["SYMBOL"] for c in ref["companies"]], key="chat_company")
        k = st.slider("Documents to retrieve", 1, CFG["search"]["max_results"], CFG["search"]["default_results"])
        if st.button("🗑️ Clear chat", width="stretch"):
            st.session_state.messages = []
            st.rerun()
    filters = {k_: v for k_, v in {"DOCUMENT_TYPE": doc_types, "SECTOR_CODE": sector, "COMPANY_SYMBOL": company}.items() if v}

    pending = None
    with st.expander("💡 Suggested questions", expanded=not st.session_state.messages):
        cols = st.columns(2)
        for i, sq in enumerate(SUGGESTED):
            if cols[i % 2].button(sq, key=f"sugg_{i}", width="stretch"):
                pending = sq

    for i, msg in enumerate(st.session_state.messages):
        with st.chat_message(msg["role"], avatar="🧑‍💼" if msg["role"] == "user" else "📈"):
            st.markdown(msg["content"])
            if msg["role"] == "assistant" and msg.get("meta"):
                render_evidence(msg["meta"], key=str(i))
                render_feedback(msg["meta"].get("log_id"), key=str(i))

    typed = st.chat_input("Ask about NIFTY 50 sectors, companies, strategies, the pipeline or the architecture…")
    question = typed or pending
    if question:
        history = [{"role": m["role"], "content": m["content"]} for m in st.session_state.messages]
        st.session_state.messages.append({"role": "user", "content": question})
        with st.chat_message("user", avatar="🧑‍💼"):
            st.markdown(question)
        with st.chat_message("assistant", avatar="📈"):
            resp = ask(question, history, "CHAT", filters or None, k)
            st.markdown(resp.answer)
            meta = response_meta(resp)
            idx = str(len(st.session_state.messages))
            render_evidence(meta, key=idx)
            render_feedback(resp.log_id, key=idx)
        st.session_state.messages.append({"role": "assistant", "content": resp.answer, "meta": meta})
    st.caption(DISCLAIMER)


# ============================================================================
# Page 2 — Market Intelligence
# ============================================================================
def page_market():
    hero("Market Intelligence", "Historical NIFTY 50 sector and company performance (equal-weight baskets)")
    avail = template("data_availability").iloc[0]
    c = st.columns(6)
    c[0].metric("First trade date", str(avail["FIRST_TRADE_DATE"]))
    c[1].metric("Latest trade date", str(avail["LATEST_TRADE_DATE"]))
    c[2].metric("Trading days", f"{int(avail['TRADING_DAYS']):,}")
    c[3].metric("Companies", int(avail["COMPANIES"]))
    c[4].metric("Sectors", int(avail["SECTORS"]))
    c[5].metric("Price symbols", int(avail["SYMBOLS"]))

    min_d, max_d = pd.to_datetime(avail["FIRST_TRADE_DATE"]).date(), pd.to_datetime(avail["LATEST_TRADE_DATE"]).date()
    sectors = q("SELECT sector_code, sector_name FROM NIFTY50_DB.CLEAN.DIM_SECTOR WHERE sector_code <> 'UNMAPPED' ORDER BY sector_name")
    companies = q("SELECT symbol, company_name, sector_code FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT ORDER BY company_name")

    with st.sidebar:
        st.markdown("### Market filters")
        sector_choice = st.selectbox("Sector", ["All"] + sectors["SECTOR_NAME"].tolist(), key="mkt_sector")
        sector_code = None if sector_choice == "All" else sectors.loc[sectors["SECTOR_NAME"] == sector_choice, "SECTOR_CODE"].iloc[0]
        comp_df = companies if sector_code is None else companies[companies["SECTOR_CODE"] == sector_code]
        labels = (comp_df["COMPANY_NAME"] + " (" + comp_df["SYMBOL"] + ")").tolist()
        default_idx = next((i for i, l in enumerate(labels) if "(INFY)" in l), 0)
        company_label = st.selectbox("Company", labels, index=min(default_idx, max(len(labels) - 1, 0)), key="mkt_company")
        symbol = company_label.split("(")[-1].rstrip(")") if company_label else None
        date_range = st.date_input("Date range", value=(min_d, max_d), min_value=min_d, max_value=max_d, key="mkt_dates")
    start, end = (date_range if isinstance(date_range, tuple) and len(date_range) == 2 else (min_d, max_d))

    tab_sector, tab_company, tab_ithc = st.tabs(["Sector performance", "Company returns & prices", "IT vs Healthcare"])

    with tab_sector:
        sc = q("""SELECT sector_code, sector_name, cagr_pct, annualized_volatility_pct, sharpe_ratio, max_drawdown_pct,
                  ending_wealth_from_100, start_date, end_date FROM NIFTY50_DB.ANALYTICS.SECTOR_SCORECARD
                  WHERE sector_code <> 'UNMAPPED' ORDER BY cagr_pct DESC""")
        left, right = st.columns(2)
        fig = px.bar(sc, x="SECTOR_NAME", y="CAGR_PCT", color="CAGR_PCT", color_continuous_scale=[[0, "#EF4444"], [0.35, "#CBD5E1"], [1, EMERALD]],
                     title=f"Full-history CAGR % ({sc['START_DATE'].min()} → {sc['END_DATE'].max()})", text_auto=".1f")
        left.plotly_chart(style_fig(fig), width="stretch")
        fig = px.scatter(sc, x="ANNUALIZED_VOLATILITY_PCT", y="CAGR_PCT", size=sc["SHARPE_RATIO"].clip(lower=0.05),
                         color="SECTOR_NAME", hover_data=["MAX_DRAWDOWN_PCT", "SHARPE_RATIO"], title="Risk vs return (bubble = Sharpe)")
        right.plotly_chart(style_fig(fig), width="stretch")

        sel_codes = [sector_code] if sector_code else sc["SECTOR_CODE"].tolist()
        marks = ",".join("?" for _ in sel_codes)
        daily = to_dt(q(f"""SELECT trade_date, sector_name, sector_daily_return, benchmark_wealth_index
                    FROM NIFTY50_DB.ANALYTICS.SECTOR_DAILY_PERFORMANCE
                    WHERE sector_code IN ({marks}) AND trade_date BETWEEN ? AND ? ORDER BY trade_date""",
                    tuple(sel_codes) + (str(start), str(end))), "TRADE_DATE")
        if not daily.empty:
            daily["GROWTH_OF_100"] = daily.groupby("SECTOR_NAME")["SECTOR_DAILY_RETURN"].transform(lambda r: 100 * (1 + r.fillna(0)).cumprod())
            bench = daily.drop_duplicates("TRADE_DATE")[["TRADE_DATE", "BENCHMARK_WEALTH_INDEX"]].copy()
            bench["GROWTH_OF_100"] = 100 * bench["BENCHMARK_WEALTH_INDEX"] / bench["BENCHMARK_WEALTH_INDEX"].iloc[0]
            bench["SECTOR_NAME"] = "Equal-weight benchmark"
            plot = pd.concat([daily[["TRADE_DATE", "SECTOR_NAME", "GROWTH_OF_100"]], bench[["TRADE_DATE", "SECTOR_NAME", "GROWTH_OF_100"]]])
            fig = px.line(plot, x="TRADE_DATE", y="GROWTH_OF_100", color="SECTOR_NAME", log_y=True,
                          title=f"Growth of 100 from {start} to {end} (log scale, rebased to the selected range)")
            st.plotly_chart(style_fig(fig, 440), width="stretch")
        annual = q("""SELECT trade_year, sector_name, annual_return_pct FROM NIFTY50_DB.ANALYTICS.SECTOR_ANNUAL_PERFORMANCE
                      WHERE sector_code <> 'UNMAPPED' AND trade_year BETWEEN ? AND ?""", (start.year, end.year))
        if not annual.empty:
            pivot = annual.pivot_table(index="SECTOR_NAME", columns="TRADE_YEAR", values="ANNUAL_RETURN_PCT")
            fig = px.imshow(pivot, color_continuous_scale=[[0, "#EF4444"], [0.5, WHITE], [1, EMERALD]], color_continuous_midpoint=0,
                            aspect="auto", text_auto=".0f", title="Annual return % by sector and year")
            st.plotly_chart(style_fig(fig, 460), width="stretch")
        st.dataframe(sc, width="stretch", hide_index=True)
        st.caption("Source: ANALYTICS.SECTOR_SCORECARD, SECTOR_DAILY_PERFORMANCE, SECTOR_ANNUAL_PERFORMANCE. *_PCT columns are percentages.")

    with tab_company:
        if symbol:
            perf = template("company_performance", json.dumps({"symbol": symbol}))
            if not perf.empty:
                p = perf.iloc[0]
                m = st.columns(6)
                m[0].metric("Cumulative return", fmt_num(p["CUMULATIVE_RETURN_PCT"], 1, "%"))
                m[1].metric("CAGR", fmt_num(p["CAGR_PCT"], 2, "%"))
                m[2].metric("Volatility", fmt_num(p["ANNUALIZED_VOLATILITY_PCT"], 2, "%"))
                m[3].metric("Sharpe (approx.)", fmt_num(p["SHARPE_RATIO"], 2))
                m[4].metric("Max drawdown", fmt_num(p["MAX_DRAWDOWN_PCT"], 1, "%"))
                m[5].metric("Return rank", f"{int(p['OVERALL_RETURN_RANK'])} / {len(q('SELECT symbol FROM NIFTY50_DB.ANALYTICS.COMPANY_PERFORMANCE'))}")
                st.caption(f"Full history {p['START_DATE']} → {p['END_DATE']} ({int(p['TRADING_DAYS']):,} trading days) · source ANALYTICS.COMPANY_PERFORMANCE")
            else:
                st.info("No performance record is available for this company in ANALYTICS.COMPANY_PERFORMANCE.")
            prices = to_dt(template("price_history", json.dumps({"symbol": symbol, "start_date": str(start), "end_date": str(end)})), "TRADE_DATE")
            if prices.empty:
                st.warning("No prices for the selected company and date range.")
            else:
                fig = make_subplots(rows=2, cols=1, shared_xaxes=True, row_heights=[0.7, 0.3], vertical_spacing=0.04)
                fig.add_trace(go.Scatter(x=prices["TRADE_DATE"], y=prices["CLOSE_PRICE"], name="Close (INR)", line=dict(color=NAVY)), 1, 1)
                fig.add_trace(go.Scatter(x=prices["TRADE_DATE"], y=prices["VWAP"], name="VWAP", line=dict(color=EMERALD, width=1)), 1, 1)
                fig.add_trace(go.Bar(x=prices["TRADE_DATE"], y=prices["VOLUME"], name="Volume", marker_color=EMERALD), 2, 1)
                fig.update_layout(title=f"{company_label}: closing price and volume ({prices['TRADE_DATE'].min().date()} → {prices['TRADE_DATE'].max().date()})")
                st.plotly_chart(style_fig(fig, 520), width="stretch")
                big = prices[prices["DAILY_RETURN"].abs() > 0.3]
                if not big.empty:
                    st.caption("⚠️ Daily moves larger than ±30% on " + ", ".join(str(d.date()) for d in big["TRADE_DATE"].head(8))
                               + " are likely corporate actions (splits/bonuses); prices are as reported (see CLEAN.V_CORPORATE_ACTIONS_DETECTED).")
        cp = q("""SELECT symbol, company_name, sector_name, current_sector_code, cumulative_return_pct, cagr_pct,
                  annualized_volatility_pct, sharpe_ratio, max_drawdown_pct, overall_return_rank
                  FROM NIFTY50_DB.ANALYTICS.COMPANY_PERFORMANCE ORDER BY overall_return_rank""")
        if sector_code:
            cp = cp[cp["CURRENT_SECTOR_CODE"] == sector_code]
        left, right = st.columns(2)
        fig = px.scatter(cp, x="ANNUALIZED_VOLATILITY_PCT", y="CAGR_PCT", color="SECTOR_NAME", hover_name="COMPANY_NAME",
                         hover_data=["SYMBOL", "SHARPE_RATIO", "MAX_DRAWDOWN_PCT"], title="Company CAGR % vs volatility %")
        left.plotly_chart(style_fig(fig), width="stretch")
        top = cp.nsmallest(15, "OVERALL_RETURN_RANK")
        fig = px.bar(top, x="CAGR_PCT", y="SYMBOL", orientation="h", color="SECTOR_NAME", title="Top companies by return (CAGR %)")
        fig.update_yaxes(autorange="reversed")
        right.plotly_chart(style_fig(fig), width="stretch")
        st.dataframe(cp.drop(columns=["CURRENT_SECTOR_CODE"]), width="stretch", hide_index=True)

    with tab_ithc:
        score = template("it_vs_healthcare_scorecard")
        cols = st.columns(len(score) or 1)
        for i, (_, r) in enumerate(score.iterrows()):
            with cols[i]:
                st.markdown(f"#### {r['SECTOR_NAME']}")
                a, b, c_ = st.columns(3)
                a.metric("CAGR", fmt_num(r["CAGR_PCT"], 2, "%"))
                b.metric("Volatility", fmt_num(r["ANNUALIZED_VOLATILITY_PCT"], 2, "%"))
                c_.metric("Max drawdown", fmt_num(r["MAX_DRAWDOWN_PCT"], 1, "%"))
        annual = template("sector_annual", json.dumps({"sector_codes": ["IT", "HEALTHCARE"]}))
        annual = annual[(annual["TRADE_YEAR"] >= start.year) & (annual["TRADE_YEAR"] <= end.year)]
        fig = px.bar(annual, x="TRADE_YEAR", y="ANNUAL_RETURN_PCT", color="SECTOR_NAME", barmode="group",
                     color_discrete_sequence=[EMERALD, NAVY], title="Annual return % — IT vs Healthcare")
        st.plotly_chart(style_fig(fig, 420), width="stretch")
        era = q("""SELECT era_name, sector_name, cagr_pct, annual_volatility_pct, first_date, last_date
                   FROM NIFTY50_DB.ANALYTICS.V_IT_VS_HEALTHCARE_ERA ORDER BY era_id, sector_name""")
        fig = px.bar(era, x="ERA_NAME", y="CAGR_PCT", color="SECTOR_NAME", barmode="group",
                     color_discrete_sequence=[EMERALD, NAVY], title="CAGR % by market era")
        st.plotly_chart(style_fig(fig, 400), width="stretch")
        st.dataframe(score, width="stretch", hide_index=True)
        st.caption("Sources: ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD, SECTOR_ANNUAL_PERFORMANCE, V_IT_VS_HEALTHCARE_ERA.")
    st.caption(DISCLAIMER)


# ============================================================================
# Page 3 — Portfolio Strategy Intelligence
# ============================================================================
def page_portfolio():
    hero("Portfolio Strategy Intelligence", "Simulated sector-allocation strategies: rebalanced vs buy-and-hold")
    strategies = q("""SELECT d.strategy_id, d.strategy_name, d.description, d.rebalance_frequency, d.drift_threshold,
                      d.transaction_cost_bps, d.initial_capital FROM NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY d ORDER BY 1""")
    with st.sidebar:
        st.markdown("### Strategy")
        sid = st.selectbox("Strategy", strategies["STRATEGY_ID"].tolist(), key="pf_strategy")
    s = strategies[strategies["STRATEGY_ID"] == sid].iloc[0]
    score = template("strategy_scorecard")
    sc = score[score["STRATEGY_ID"] == sid].iloc[0]
    st.markdown(f"**{s['STRATEGY_NAME']}** — {s['DESCRIPTION']}  \nReview frequency **{s['REBALANCE_FREQUENCY']}**, "
                f"drift threshold **{s['DRIFT_THRESHOLD'] * 100:.1f} pp**, cost **{s['TRANSACTION_COST_BPS']:.0f} bps**, "
                f"initial capital **INR {s['INITIAL_CAPITAL']:,.0f}** · simulated {sc['START_DATE']} → {sc['END_DATE']}")
    m = st.columns(6)
    m[0].metric("Ending value (INR)", fmt_num(sc["ENDING_VALUE"], 0), f"{(sc['ENDING_VALUE'] / sc['BUY_HOLD_ENDING_VALUE'] - 1) * 100:+.1f}% vs buy-and-hold")
    m[1].metric("CAGR", fmt_num(sc["CAGR_PCT"], 2, "%"), f"{sc['CAGR_PCT'] - sc['BUY_HOLD_CAGR_PCT']:+.2f} pp vs B&H")
    m[2].metric("Volatility", fmt_num(sc["VOLATILITY_PCT"], 2, "%"), f"{sc['VOLATILITY_PCT'] - sc['BUY_HOLD_VOLATILITY_PCT']:+.2f} pp", delta_color="inverse")
    m[3].metric("Sharpe (approx.)", fmt_num(sc["SHARPE_RATIO"], 2), f"{sc['SHARPE_RATIO'] - sc['BUY_HOLD_SHARPE_RATIO']:+.2f}")
    m[4].metric("Rebalances executed", f"{int(sc['REBALANCES_EXECUTED'])} / {int(sc['REVIEWS_HELD'])} reviews")
    m[5].metric("Total transaction cost", f"INR {sc['TOTAL_TRANSACTION_COST']:,.2f}")

    daily = to_dt(template("portfolio_history", json.dumps({"strategy_id": sid})), "TRADE_DATE")
    fig = go.Figure()
    fig.add_trace(go.Scatter(x=daily["TRADE_DATE"], y=daily["PORTFOLIO_VALUE"], name="Rebalanced", line=dict(color=EMERALD, width=2)))
    fig.add_trace(go.Scatter(x=daily["TRADE_DATE"], y=daily["BUY_HOLD_VALUE"], name="Buy-and-hold", line=dict(color=NAVY, width=2)))
    reb = daily[daily["IS_REBALANCE_DAY"] == True]  # noqa: E712
    fig.add_trace(go.Scatter(x=reb["TRADE_DATE"], y=reb["PORTFOLIO_VALUE"], mode="markers", name="Rebalance executed",
                             marker=dict(color="#F59E0B", size=8, symbol="diamond")))
    fig.update_layout(title="Portfolio value (INR): rebalanced vs buy-and-hold", yaxis_type="log")
    st.plotly_chart(style_fig(fig, 460), width="stretch")

    hold = to_dt(q("""SELECT trade_date, sector_code, actual_weight, target_weight, drift
                      FROM NIFTY50_DB.STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY WHERE strategy_id = ? ORDER BY trade_date""", (sid,)), "TRADE_DATE")
    left, right = st.columns(2)
    weekly = (hold.set_index("TRADE_DATE").groupby("SECTOR_CODE")[["ACTUAL_WEIGHT", "TARGET_WEIGHT", "DRIFT"]]
              .resample("W").last().reset_index())
    fig = px.area(weekly, x="TRADE_DATE", y=weekly["ACTUAL_WEIGHT"] * 100, color="SECTOR_CODE", title="Actual allocation % over time (weekly)")
    fig.update_yaxes(title="Actual weight %", range=[0, 100])
    left.plotly_chart(style_fig(fig), width="stretch")
    thr = s["DRIFT_THRESHOLD"] * 100
    fig = px.line(weekly, x="TRADE_DATE", y=weekly["DRIFT"] * 100, color="SECTOR_CODE", title="Drift vs target (percentage points)")
    fig.add_hline(y=thr, line_dash="dash", line_color="#EF4444", annotation_text=f"+{thr:.0f} pp threshold")
    fig.add_hline(y=-thr, line_dash="dash", line_color="#EF4444", annotation_text=f"-{thr:.0f} pp")
    fig.update_yaxes(title="Drift (pp)")
    right.plotly_chart(style_fig(fig), width="stretch")

    latest = template("allocation_drift", json.dumps({"strategy_id": sid}))
    left, right = st.columns([1, 1])
    fig = px.bar(latest.melt(id_vars=["SECTOR_CODE"], value_vars=["ACTUAL_WEIGHT_PCT", "TARGET_WEIGHT_PCT"], var_name="WEIGHT", value_name="PCT"),
                 x="SECTOR_CODE", y="PCT", color="WEIGHT", barmode="group", color_discrete_sequence=[EMERALD, NAVY],
                 title=f"Actual vs target weight on {latest['TRADE_DATE'].max() if not latest.empty else '—'}")
    left.plotly_chart(style_fig(fig, 340), width="stretch")
    right.markdown("##### Latest allocation")
    right.dataframe(latest[["SECTOR_CODE", "ACTUAL_WEIGHT_PCT", "TARGET_WEIGHT_PCT", "DRIFT_PP", "SLEEVE_VALUE"]], width="stretch", hide_index=True)
    right.caption("Drift = actual − target weight; a review rebalances when max |drift| ≥ the threshold.")

    events = template("rebalance_events", json.dumps({"strategy_id": sid, "limit": 200}))
    st.markdown("#### Executed rebalancing events")
    if not events.empty:
        per_date = events.groupby("REVIEW_DATE", as_index=False).agg(TRANSACTION_COST=("TRANSACTION_COST", "sum"), MAX_ABS_DRIFT_PP=("MAX_ABS_DRIFT_PP", "max"))
        per_date["YEAR"] = pd.to_datetime(per_date["REVIEW_DATE"]).dt.year
        left, right = st.columns(2)
        fig = px.bar(per_date.groupby("YEAR", as_index=False)["TRANSACTION_COST"].sum(), x="YEAR", y="TRANSACTION_COST",
                     color_discrete_sequence=[EMERALD], title="Transaction cost by year (INR)")
        left.plotly_chart(style_fig(fig, 320), width="stretch")
        fig = px.scatter(per_date, x="REVIEW_DATE", y="MAX_ABS_DRIFT_PP", size="TRANSACTION_COST", color_discrete_sequence=[NAVY],
                         title="Max drift at each executed rebalance (pp)")
        fig.add_hline(y=thr, line_dash="dash", line_color="#EF4444")
        right.plotly_chart(style_fig(fig, 320), width="stretch")
        st.dataframe(events, width="stretch", hide_index=True)

    st.markdown("#### Strategy scorecard")
    st.dataframe(score, width="stretch", hide_index=True)
    st.caption("Sources: STRATEGY.STRATEGY_SCORECARD, FACT_PORTFOLIO_DAILY, FACT_PORTFOLIO_HOLDING_DAILY, FACT_REBALANCE_EVENT.")

    st.markdown("#### 🤖 AI explanation")
    if st.button(f"Explain {sid} results", type="primary"):
        resp = ask(f"Explain the historical results of strategy {sid} versus buy-and-hold: performance, risk, why and how often it "
                   f"rebalanced, and the transaction cost impact.", [], "PORTFOLIO", {"STRATEGY_ID": sid}, 5)
        st.session_state[f"pf_ai_{sid}"] = (resp.answer, response_meta(resp))
    if f"pf_ai_{sid}" in st.session_state:
        answer, meta = st.session_state[f"pf_ai_{sid}"]
        st.markdown(answer)
        render_evidence(meta, key=f"pf_{sid}")
        render_feedback(meta.get("log_id"), key=f"pf_{sid}")
    st.caption(DISCLAIMER)


# ============================================================================
# Page 4 — Pipeline Intelligence
# ============================================================================
def page_pipeline():
    hero("Pipeline Intelligence", "Batch processing, CDC, watermarks, file manifest and AI refresh health")
    admin = is_admin()
    health = q("SELECT * FROM NIFTY50_DB.UTIL.V_PIPELINE_HEALTH").iloc[0]
    wm = template("watermark")
    m = st.columns(6)
    m[0].metric("Latest pipeline status", str(health["LATEST_PIPELINE_STATUS"]))
    m[1].metric("Successful runs", int(health["SUCCESSFUL_PIPELINE_RUNS"] or 0))
    m[2].metric("Failed runs", int(health["FAILED_PIPELINE_RUNS"] or 0))
    m[3].metric("Latest watermark", str(wm["WATERMARK_DATE"].max()) if not wm.empty else "—")
    m[4].metric("Latest trade date", str(health["LATEST_STOCK_TRADE_DATE"]))
    m[5].metric("Files registered", f"{int(health['TOTAL_FILES'] or 0)} ({int(health['FAILED_FILES'] or 0)} failed)")
    st.caption(f"Latest run started {health['LATEST_PIPELINE_START_TIME']} · total runs {int(health['TOTAL_PIPELINE_RUNS'])} "
               f"(runs counted in neither status are other states such as RUNNING) · source UTIL.V_PIPELINE_HEALTH")

    runs = to_dt(q("""SELECT run_id, pipeline_name, run_status, start_time, end_time,
                       DATEDIFF('second', start_time, end_time) AS duration_seconds, triggered_by, environment, error_message
                       FROM NIFTY50_DB.UTIL.PIPELINE_RUN ORDER BY start_time DESC LIMIT 200"""), "START_TIME")
    runs["ERROR_MESSAGE"] = runs["ERROR_MESSAGE"].apply(lambda e: mask_error(e, admin))
    left, right = st.columns(2)
    fig = px.scatter(runs, x="START_TIME", y="DURATION_SECONDS", color="RUN_STATUS", title="Pipeline runs (duration seconds)",
                     color_discrete_map={"SUCCESS": EMERALD, "FAILED": "#EF4444"}, hover_data=["RUN_ID", "TRIGGERED_BY"])
    left.plotly_chart(style_fig(fig, 340), width="stretch")
    status_counts = runs.groupby("RUN_STATUS", as_index=False).size()
    fig = px.pie(status_counts, names="RUN_STATUS", values="size", hole=0.55, title="Run status mix",
                 color="RUN_STATUS", color_discrete_map={"SUCCESS": EMERALD, "FAILED": "#EF4444"})
    right.plotly_chart(style_fig(fig, 340), width="stretch")

    tabs = st.tabs(["Batches & CDC", "Steps", "File manifest", "Rejected records", "AI refresh", "Run log"])
    with tabs[0]:
        batches = to_dt(q("""SELECT batch_id, batch_type, batch_status, start_time, end_time, file_count, rows_loaded, rows_inserted,
                             rows_updated, rows_unchanged, rows_deleted, rows_rejected, rows_processed
                             FROM NIFTY50_DB.UTIL.BATCH_AUDIT ORDER BY start_time DESC LIMIT 500"""), "START_TIME")
        latest = template("latest_batch")
        if not latest.empty:
            b = latest.iloc[0]
            c = st.columns(5)
            c[0].metric("Latest data batch", str(b["BATCH_ID"]))
            c[1].metric("Inserted", int(b["ROWS_INSERTED"] or 0))
            c[2].metric("Updated", int(b["ROWS_UPDATED"] or 0))
            c[3].metric("Unchanged", int(b["ROWS_UNCHANGED"] or 0))
            c[4].metric("Rejected", int(b["ROWS_REJECTED"] or 0))
            st.caption(f"Latest batch that processed data: {b['BATCH_TYPE']} · {b['BATCH_STATUS']} · {b['START_TIME']}")
        active = batches[(batches["ROWS_LOADED"].fillna(0) + batches["ROWS_PROCESSED"].fillna(0)) > 0]
        if not active.empty:
            long = active.melt(id_vars=["BATCH_ID"], value_vars=["ROWS_INSERTED", "ROWS_UPDATED", "ROWS_UNCHANGED", "ROWS_REJECTED"],
                               var_name="TYPE", value_name="ROWS")
            fig = px.bar(long, x="BATCH_ID", y="ROWS", color="TYPE", log_y=True, barmode="group", title="CDC outcome per batch (log scale)")
            st.plotly_chart(style_fig(fig, 340), width="stretch")
        status_mix = batches.groupby(["BATCH_TYPE", "BATCH_STATUS"], as_index=False).size()
        st.markdown("##### Batch status mix")
        st.dataframe(status_mix.rename(columns={"size": "BATCHES"}), width="stretch", hide_index=True)
        st.markdown("##### CDC change log summary")
        st.dataframe(q("SELECT * FROM NIFTY50_DB.AI.V_CDC_CHANGE_SUMMARY ORDER BY last_changed_at DESC LIMIT 200"),
                     width="stretch", hide_index=True)
        st.markdown("##### All batches")
        st.dataframe(batches, width="stretch", hide_index=True)
    with tabs[1]:
        steps = to_dt(q("""SELECT run_id, step_name, attempt, step_status, start_time, end_time,
                           DATEDIFF('millisecond', start_time, end_time) / 1000 AS duration_seconds
                           FROM NIFTY50_DB.UTIL.STEP_AUDIT ORDER BY start_time DESC LIMIT 2000"""), "START_TIME")
        if not steps.empty:
            left, right = st.columns(2)
            fig = px.box(steps, x="STEP_NAME", y="DURATION_SECONDS", color_discrete_sequence=[EMERALD], title="Step duration distribution (s)")
            left.plotly_chart(style_fig(fig, 360), width="stretch")
            last_run = steps.iloc[0]["RUN_ID"]
            lr = steps[steps["RUN_ID"] == last_run].sort_values("START_TIME")
            fig = px.bar(lr, x="DURATION_SECONDS", y="STEP_NAME", orientation="h", color="STEP_STATUS",
                         color_discrete_map={"SUCCESS": EMERALD, "FAILED": "#EF4444"}, title=f"Latest run steps ({last_run[:8]}…)")
            right.plotly_chart(style_fig(fig, 360), width="stretch")
            st.dataframe(steps.head(300), width="stretch", hide_index=True)
    with tabs[2]:
        files = q("""SELECT file_id, file_name, file_type, source_system, file_status, row_count, rows_loaded, file_size_bytes,
                     min_business_date, max_business_date, batch_id, registered_at, loaded_at, error_message
                     FROM NIFTY50_DB.UTIL.FILE_MANIFEST ORDER BY file_id DESC""")
        files["ERROR_MESSAGE"] = files["ERROR_MESSAGE"].apply(lambda e: mask_error(e, admin))
        st.dataframe(files, width="stretch", hide_index=True)
        st.caption("FILE_MD5 is used by the pipeline for duplicate-file protection (not displayed).")
    with tabs[3]:
        rej = q("SELECT * FROM NIFTY50_DB.AI.V_DQ_REJECTION_SUMMARY ORDER BY last_rejected_at DESC")
        if rej.empty:
            st.success("No rejected records.")
        else:
            st.metric("Rejected records (all batches)", f"{int(rej['REJECTED_ROWS'].sum()):,}")
            st.dataframe(rej, width="stretch", hide_index=True)
            st.caption("Counts only; rejected record payloads are not exposed to the app.")
        dq = q("SELECT check_status, COUNT(*) AS checks FROM NIFTY50_DB.UTIL.DQ_RESULTS GROUP BY 1")
        st.caption("DQ_RESULTS: " + (", ".join(f"{r.CHECK_STATUS}={r.CHECKS}" for r in dq.itertuples()) if not dq.empty else "no checks recorded"))
    with tabs[4]:
        st.dataframe(q("""SELECT triggered_by, status, started_at, ended_at, docs_inserted, docs_updated, docs_deactivated,
                          chunks_deleted, chunks_inserted, LEFT(message, 160) AS message
                          FROM NIFTY50_DB.AI.AI_REFRESH_AUDIT ORDER BY started_at DESC LIMIT 50"""), width="stretch", hide_index=True)
    with tabs[5]:
        st.dataframe(runs, width="stretch", hide_index=True)
        if not admin:
            st.caption("Error details are restricted to administrators.")

    st.markdown("#### 🤖 Ask AI about pipeline health")
    cols = st.columns(3)
    preset = None
    for i, pq in enumerate(["Show the latest pipeline execution status.", "What is the latest watermark date?",
                            "How many records were inserted and updated in the latest relevant batch?"]):
        if cols[i].button(pq, key=f"pl_q{i}", width="stretch"):
            preset = pq
    with st.form("pipeline_ai"):
        typed = st.text_input("Your question", placeholder="e.g. Explain what a NO_DATA batch means")
        submitted = st.form_submit_button("Ask")
    question = preset or (typed if submitted and typed else None)
    if question:
        resp = ask(question, [], "PIPELINE")
        st.session_state["pl_ai"] = (question, resp.answer, response_meta(resp))
    if "pl_ai" in st.session_state:
        qtext, answer, meta = st.session_state["pl_ai"]
        st.markdown(f"**Q:** {qtext}")
        st.markdown(answer)
        render_evidence(meta, key="pl")
        render_feedback(meta.get("log_id"), key="pl")


# ============================================================================
# Page 5 — Knowledge Explorer
# ============================================================================
RAG_DOT = f"""digraph G {{ rankdir=LR; node [shape=box, style="rounded,filled", fontname="Helvetica", fontsize=11, color="{NAVY}", fillcolor="#E6F7F1"];
  Q [label="User question", fillcolor="{NAVY}", fontcolor="white"]; G [label="Guardrails\\n(injection, read-only)"];
  R [label="Intent router\\nAI_COMPLETE JSON"]; S [label="Cortex Search\\nAI_DOCUMENT_CHUNKS"]; T [label="SQL templates\\n(bind params)"];
  A [label="Cortex Analyst\\nsemantic view"]; V [label="SQL validator\\nallow-list + EXPLAIN"]; L [label="AI_COMPLETE\\ngrounded answer"];
  U [label="Answer + citations\\n+ chart", fillcolor="{EMERALD}", fontcolor="white"]; K [label="AI_KNOWLEDGE_BASE\\n(from CLEAN/ANALYTICS/STRATEGY/UTIL + docs)"];
  Q -> G -> R; R -> S [label="DOCUMENT/HYBRID"]; R -> T [label="ANALYTICAL"]; R -> A [label="long tail"]; A -> V;
  K -> S [style=dashed, label="chunks + embeddings"]; S -> L; T -> L; V -> L; L -> U; }}"""


def page_knowledge():
    hero("Knowledge Explorer", "What the assistant knows, where it came from, and how retrieval works")
    kb = q("""SELECT document_type, COUNT(*) AS documents, COUNT_IF(is_active) AS active, MAX(updated_at) AS last_updated
              FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE GROUP BY 1 ORDER BY 2 DESC""")
    ch = q("SELECT COUNT(*) AS chunks, ROUND(AVG(LENGTH(chunk_text))) AS avg_chars FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS").iloc[0]
    m = st.columns(4)
    m[0].metric("Knowledge categories", len(kb))
    m[1].metric("Active documents", int(kb["ACTIVE"].sum()))
    m[2].metric("Indexed chunks", int(ch["CHUNKS"]))
    m[3].metric("Avg chunk size (chars)", int(ch["AVG_CHARS"]))
    fig = px.bar(kb, x="DOCUMENT_TYPE", y="ACTIVE", color_discrete_sequence=[EMERALD], title="Active documents per knowledge category")
    st.plotly_chart(style_fig(fig, 320), width="stretch")

    tabs = st.tabs(["Search playground", "Document browser", "Glossary", "How RAG works", "Sources & diagnostics"])
    with tabs[0]:
        with st.form("kb_search"):
            query = st.text_input("Search query", value="How are watermarks different from stream offsets?")
            c = st.columns(4)
            types = c[0].multiselect("Document types", query_router.DOC_TYPES)
            ref = query_router.reference_data()
            sector = c[1].selectbox("Sector", [""] + [s["SECTOR_CODE"] for s in ref["sectors"]])
            company = c[2].selectbox("Company", [""] + [x["SYMBOL"] for x in ref["companies"]])
            k = c[3].slider("Results", 1, CFG["search"]["max_results"], 5)
            go_ = st.form_submit_button("Search", type="primary")
        if go_ and query.strip():
            filters = {k_: v for k_, v in {"DOCUMENT_TYPE": types, "SECTOR_CODE": sector, "COMPANY_SYMBOL": company}.items() if v}
            with st.spinner("Querying Cortex Search…"):
                results = knowledge_retriever.search(query, filters, k)
            if is_admin():
                st.code(json.dumps({"query": query, "filter": knowledge_retriever.build_filter(filters), "limit": k}, indent=2), language="json")
            if not results:
                st.warning("No chunks matched. Try removing filters.")
            for i, r in enumerate(results, start=1):
                with st.container(border=True):
                    st.markdown(f"**{i}. {r.title}** · `{r.document_type}` · source `{r.source}` · chunk `{r.chunk_id}`")
                    if is_admin():
                        st.caption(f"cosine similarity {r.cosine_similarity:.3f} · reranker {r.reranker_score:.3f} · text match {r.text_match:.3g}"
                                   if r.cosine_similarity is not None else "scores unavailable")
                    st.write(r.text)
    with tabs[1]:
        c = st.columns([1, 2])
        dtype = c[0].selectbox("Category", ["All"] + kb["DOCUMENT_TYPE"].tolist())
        text = c[1].text_input("Title or content contains")
        docs = q("""SELECT document_id, document_type, title, source_schema, source_table, source_key, sector_code, company_symbol,
                    strategy_id, as_of_date, updated_at, LENGTH(content) AS chars
                    FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE
                    WHERE is_active AND (? = 'All' OR document_type = ?)
                      AND (? = '' OR title ILIKE '%' || ? || '%' OR content ILIKE '%' || ? || '%')
                    ORDER BY document_type, title LIMIT 500""", (dtype, dtype, text, text, text))
        st.dataframe(docs, width="stretch", hide_index=True)
        if not docs.empty:
            pick = st.selectbox("Open document", docs["DOCUMENT_ID"].tolist())
            doc = q("SELECT title, content FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE WHERE document_id = ?", (pick,)).iloc[0]
            st.markdown(f"#### {doc['TITLE']}")
            st.text(doc["CONTENT"][:8000])
            chunks = q("""SELECT chunk_id, chunk_index, chunk_count, LENGTH(chunk_text) AS chars, chunk_text
                          FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS WHERE document_id = ? ORDER BY chunk_index""", (pick,))
            st.markdown(f"**Chunks ({len(chunks)})**")
            st.dataframe(chunks, width="stretch", hide_index=True)
    with tabs[2]:
        gl = q("""SELECT title, content FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE
                  WHERE is_active AND document_type IN ('GLOSSARY', 'METHODOLOGY') ORDER BY document_type, title""")
        for r in gl.itertuples():
            with st.expander(r.TITLE):
                st.markdown(r.CONTENT)
    with tabs[3]:
        st.graphviz_chart(RAG_DOT, width="stretch")
        st.markdown("""
**How an answer is produced**
1. **Guardrails** reject prompt-injection attempts, write requests and secret requests, and cap question length.
2. **Intent routing** (AI_COMPLETE with a JSON schema) decides whether the question needs documents, numbers or both, and extracts the company, sector, strategy and dates.
3. **Retrieval** — *Cortex Search* embeds the question with `snowflake-arctic-embed-l-v2.0`, compares it with the chunk vectors (vector similarity), combines it with keyword matching and re-ranks.
4. **Numbers** come from Snowflake SQL only: predefined templates with bind parameters, or Cortex Analyst SQL over the semantic view that passes the validator (single SELECT, allow-listed tables, row cap, timeout).
5. **Generation** — AI_COMPLETE receives the rules, the delimited evidence and a short history, and must cite `[n]` / `[SQL]` or say the data does not support an answer.

**Key terms** — *Tokens* are word pieces a model reads; *chunking* splits long documents (≈1,500 characters, 200 overlap) so each passage is focused; *embeddings* are numeric vectors capturing meaning; *vector similarity* measures how close two meanings are.
""")
    with tabs[4]:
        st.markdown("##### Source tables behind the knowledge base")
        st.dataframe(q("""SELECT source_schema, source_table, document_type, COUNT(*) AS documents, MAX(as_of_date) AS as_of_date
                          FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE WHERE is_active GROUP BY 1, 2, 3 ORDER BY 1, 2"""),
                     width="stretch", hide_index=True)
        st.markdown("##### Uploaded documentation (@AI_DOCS_STAGE)")
        st.dataframe(q("""SELECT relative_path, parse_status, file_size_bytes, LENGTH(content) AS chars, parsed_at
                          FROM NIFTY50_DB.AI.AI_STAGED_DOCUMENTS ORDER BY relative_path"""), width="stretch", hide_index=True)
        if is_admin():
            st.markdown("##### Assistant usage (last 30 days)")
            usage = q("""SELECT intent, status, COUNT(*) AS questions, ROUND(AVG(latency_ms)) AS avg_latency_ms,
                         ROUND(AVG(search_results), 1) AS avg_chunks
                         FROM NIFTY50_DB.AI.AI_QUERY_LOG WHERE created_at >= DATEADD('day', -30, CURRENT_TIMESTAMP())
                         GROUP BY 1, 2 ORDER BY 3 DESC""")
            st.dataframe(usage, width="stretch", hide_index=True)
            fb = q("""SELECT IFF(rating > 0, 'Helpful', 'Not helpful') AS rating, COUNT(*) AS votes
                      FROM NIFTY50_DB.AI.AI_RESPONSE_FEEDBACK GROUP BY 1""")
            st.dataframe(fb, width="stretch", hide_index=True)
        else:
            st.caption("Retrieval diagnostics and usage statistics are visible to administrators.")


# ----------------------------------------------------------------------------
# Navigation
# ----------------------------------------------------------------------------
with st.sidebar:
    st.markdown("## 📈 NIFTY50 AI")
    st.caption(f"Signed in as {current_user() or 'local user'}{' · admin' if is_admin() else ''}")

nav = st.navigation([
    st.Page(page_chat, title="AI Chat Assistant", icon="💬", url_path="chat", default=True),
    st.Page(page_market, title="Market Intelligence", icon="📊", url_path="market"),
    st.Page(page_portfolio, title="Portfolio Strategy", icon="💼", url_path="portfolio"),
    st.Page(page_pipeline, title="Pipeline Intelligence", icon="🛠️", url_path="pipeline"),
    st.Page(page_knowledge, title="Knowledge Explorer", icon="📚", url_path="knowledge"),
])
nav.run()
