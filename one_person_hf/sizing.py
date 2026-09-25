"""
Deterministic sizing + book-risk checks for the one-person book (v2).
Replaces the LLM "Risk Bot": same inputs -> same answer, auditable.
Stdlib only. Usage: python sizing.py  (runs the worked example)
"""
from dataclasses import dataclass
import math


@dataclass
class SizeInput:
    equity_cad: float        # account equity in CAD (mark-to-market)
    entry: float             # planned entry price, instrument currency
    stop: float              # working stop price, instrument currency
    fx_to_cad: float         # 1.0 for CAD names, USDCAD for USD names
    slippage: float = 0.0    # per-share slippage buffer added to stop distance
    risk_pct: float = 0.0075  # risk$ per trade as fraction of equity (constitution)
    notional_cap_pct: float = 0.08  # max position notional / equity
    gap_move_pct: float = 0.0  # stress gap (e.g. 2.5x implied earnings move); 0 = no event in window
    gap_cap_pct: float = 0.015  # max loss / equity if the stress gap happens
    drawdown_multiplier: float = 1.0  # 1.0 normal, 0.5 after -8% DD, 0 after -12% DD


def size_position(p: SizeInput) -> dict:
    per_share_risk_cad = (abs(p.entry - p.stop) + p.slippage) * p.fx_to_cad
    risk_budget = p.equity_cad * p.risk_pct * p.drawdown_multiplier
    by_risk = math.floor(risk_budget / per_share_risk_cad)
    by_notional = math.floor(p.equity_cad * p.notional_cap_pct / (p.entry * p.fx_to_cad))
    if p.gap_move_pct > 0:
        by_gap = math.floor(p.equity_cad * p.gap_cap_pct / (p.entry * p.gap_move_pct * p.fx_to_cad))
    else:
        by_gap = by_risk
    shares = max(0, min(by_risk, by_notional, by_gap))
    candidates = [("risk$", by_risk), ("notional cap", by_notional)]
    if p.gap_move_pct > 0:
        candidates.append(("gap cap", by_gap))
    binding = min(candidates, key=lambda c: c[1])[0]
    return {
        "shares": shares,
        "binding_constraint": binding,
        "by_risk": by_risk,
        "by_notional": by_notional,
        "by_gap": by_gap,
        "risk_cad": round(shares * per_share_risk_cad, 2),
        "risk_pct_equity": round(shares * per_share_risk_cad / p.equity_cad * 100, 3),
        "notional_cad": round(shares * p.entry * p.fx_to_cad, 2),
        "notional_pct_equity": round(shares * p.entry * p.fx_to_cad / p.equity_cad * 100, 2),
        "gap_loss_pct_equity": round(shares * p.entry * p.gap_move_pct * p.fx_to_cad / p.equity_cad * 100, 3),
    }


def n_eff_from_avg_corr(n: int, avg_corr: float) -> float:
    """Effective number of bets for n equal-risk positions with average pairwise correlation."""
    return n / (1 + (n - 1) * avg_corr)


def n_eff_from_risk(risk_contrib: list[float]) -> float:
    """Inverse Herfindahl of risk contributions (use theme-level risk$ when no covariance matrix)."""
    total = sum(abs(r) for r in risk_contrib)
    return 1.0 / sum((abs(r) / total) ** 2 for r in risk_contrib)


if __name__ == "__main__":
    ex = SizeInput(equity_cad=250_000, entry=100.0, stop=92.0, fx_to_cad=1.38,
                   slippage=0.50, gap_move_pct=0.20)
    print("Worked example (earnings inside holding window):", size_position(ex))
    ex_no_event = SizeInput(equity_cad=250_000, entry=100.0, stop=92.0, fx_to_cad=1.38, slippage=0.50)
    print("Same trade, no event in window:", size_position(ex_no_event))
    print("N_eff, 10 names, avg corr 0.4:", round(n_eff_from_avg_corr(10, 0.4), 2))
    print("N_eff, 10 names, avg corr 0.1:", round(n_eff_from_avg_corr(10, 0.1), 2))
    print("N_eff from theme risk$ [1875,1875,1500,900,600]:", round(n_eff_from_risk([1875, 1875, 1500, 900, 600]), 2))
