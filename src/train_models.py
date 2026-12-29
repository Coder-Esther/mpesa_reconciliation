"""Stage 11: compare a simple rule, logistic regression and LightGBM.
Run src/build_features.py first. Takes 10 to 20 minutes.

    python src/train_models.py

Settings are chosen on the validation days. The test days are scored once, at the
end, with the settings already fixed. Writes the scores to model_scores in
data/processed/paysim.duckdb and the results to reports/11_models.md.
"""

import duckdb
import lightgbm as lgb
import numpy as np
import pandas as pd
from sklearn.compose import make_column_transformer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

from common import PAYSIM_DATABASE, to_markdown, write_report

FEATURES = [
    "is_transfer", "amount", "hour", "is_night",
    "receiver_is_new", "receiver_past_count", "receiver_count_last_24h",
    "receiver_past_total", "receiver_past_average",
    "amount_vs_receiver_average", "hours_since_receiver_seen",
]
TIME_FEATURES = ["hour", "is_night"]
# Used once, at the end, only to show what leakage does.
LEAKY = ["sender_old_balance", "sender_new_balance", "receiver_old_balance", "receiver_new_balance"]
# Wide-ranging values. Logistic regression copes better with their logarithm.
SKEWED = [
    "amount", "receiver_past_count", "receiver_count_last_24h", "receiver_past_total",
    "receiver_past_average", "amount_vs_receiver_average", "hours_since_receiver_seen",
] + LEAKY

ALERTS_PER_DAY = 300  # assumption: how many alerts a team can check each day
OTHER_BUDGETS = [100, 1000]


def load_data():
    with duckdb.connect(PAYSIM_DATABASE, read_only=True) as connection:
        data = connection.execute(
            f"""select m.*, {", ".join("p." + column for column in LEAKY)}
            from model_data m join paysim p on p.row_id = m.row_id
            where m.split <> 'left out' order by m.row_id"""
        ).df()
    data[FEATURES + LEAKY] = data[FEATURES + LEAKY].astype(float)
    return {name: part for name, part in data.groupby("split")}


# ---- The three approaches. Each gives a score: higher means more suspicious. ----

def rule_score(data):
    """Night first, then new receivers, then the largest amounts."""
    return data.is_night * 1e10 + data.receiver_is_new * 1e9 + data.amount


def rule_score_without_time(data):
    """New receivers first, then the largest amounts."""
    return data.receiver_is_new * 1e9 + data.amount


def for_logistic(data, features):
    """Blank history becomes 0. receiver_is_new tells the model it was blank."""
    ready = data[features].fillna(0)
    skewed = [f for f in features if f in SKEWED]
    ready[skewed] = np.log1p(ready[skewed])
    return ready


def fit_logistic(train, features, alpha, class_weight):
    """alpha is how strongly the model is kept simple. Higher means simpler."""
    numbers = [f for f in features if f != "hour"]
    model = make_pipeline(
        make_column_transformer((StandardScaler(), numbers), (OneHotEncoder(), ["hour"])),
        LogisticRegression(alpha=alpha, class_weight=class_weight, max_iter=1000),
    )
    model.fit(for_logistic(train, features), train.is_fraud)
    return lambda data: model.predict_proba(for_logistic(data, features))[:, 1]


def fit_lightgbm(train, validation, features, num_leaves, min_child_samples):
    """Trees are added until PR-AUC on the validation days stops improving."""
    model = lgb.LGBMClassifier(
        n_estimators=3000, learning_rate=0.03, metric="average_precision",
        num_leaves=num_leaves, min_child_samples=min_child_samples,
        subsample=0.8, subsample_freq=1, colsample_bytree=0.8,
        random_state=1, deterministic=True, force_row_wise=True, verbose=-1,
    )
    model.fit(
        train[features], train.is_fraud,
        eval_X=validation[features], eval_y=validation.is_fraud,
        callbacks=[lgb.early_stopping(150, verbose=False)],
    )
    return (lambda data: model.predict_proba(data[features])[:, 1]), model


# ---- Measuring ----

def daily_alerts(data, score, budget):
    """The highest-scoring transactions of each day, up to the daily budget."""
    ranked = data.assign(score=np.asarray(score)).sort_values(
        ["day", "score", "row_id"], ascending=[True, False, True]
    )
    return ranked.groupby("day").head(budget)


def measure(data, score, budget=ALERTS_PER_DAY):
    alerts = daily_alerts(data, score, budget)
    return {
        "pr_auc": round(average_precision_score(data.is_fraud, score), 4),
        "alerts": len(alerts),
        "fraud_caught": int(alerts.is_fraud.sum()),
        "precision_percent": round(100 * alerts.is_fraud.mean(), 1),
        "recall_percent": round(100 * alerts.is_fraud.sum() / data.is_fraud.sum(), 1),
    }


def pr_auc_ranges(data, scores, repeats=300):
    """How much could PR-AUC move by luck? Redraw the test hours at random, many times.

    Whole hours are redrawn, because a fraud's transfer and cash-out share an hour.
    """
    random = np.random.default_rng(1)
    rows_by_hour = [np.asarray(rows) for rows in data.reset_index(drop=True).groupby("step").indices.values()]
    fraud = data.is_fraud.to_numpy()
    draws = {name: [] for name in scores}
    for _ in range(repeats):
        picked = np.concatenate([rows_by_hour[i] for i in random.integers(len(rows_by_hour), size=len(rows_by_hour))])
        for name, score in scores.items():
            draws[name].append(average_precision_score(fraud[picked], np.asarray(score)[picked]))
    return pd.DataFrame(draws)


# ---- The comparison ----

def choose_settings(train, validation):
    """Try a few settings and keep the best PR-AUC on the validation days."""
    tried = []
    for alpha in (100, 1):
        for class_weight in (None, "balanced"):
            settings = {"alpha": alpha, "class_weight": class_weight}
            score = fit_logistic(train, FEATURES, **settings)(validation)
            tried.append(("Logistic regression", settings, measure(validation, score)))
    for num_leaves in (7, 15, 31):
        for min_child_samples in (100, 500):
            settings = {"num_leaves": num_leaves, "min_child_samples": min_child_samples}
            predict, _ = fit_lightgbm(train, validation, FEATURES, **settings)
            tried.append(("LightGBM", settings, measure(validation, predict(validation))))

    best = {}
    for name in ("Logistic regression", "LightGBM"):
        best[name] = max((t for t in tried if t[0] == name), key=lambda t: t[2]["pr_auc"])[1]
    table = pd.DataFrame(
        [{"model": name, "settings": ", ".join(f"{k}={v}" for k, v in settings.items()),
          "validation_pr_auc": result["pr_auc"],
          "chosen": "yes" if settings == best[name] else ""} for name, settings, result in tried]
    )
    return best, table


def main():
    parts = load_data()
    train, validation, test, late = (parts[p] for p in ("train", "validation", "test", "late test"))
    best, settings_table = choose_settings(train, validation)
    print(settings_table.to_string(index=False), flush=True)  # progress, as this is slow

    # Final models, with the settings now fixed.
    logistic = fit_logistic(train, FEATURES, **best["Logistic regression"])
    lightgbm, lightgbm_model = fit_lightgbm(train, validation, FEATURES, **best["LightGBM"])
    no_time = [f for f in FEATURES if f not in TIME_FEATURES]
    lightgbm_no_time, _ = fit_lightgbm(train, validation, no_time, **best["LightGBM"])
    approaches = {"Simple rule": rule_score, "Logistic regression": logistic, "LightGBM": lightgbm}

    def compare(data, chosen, budget=ALERTS_PER_DAY):
        return pd.DataFrame([{"approach": name, **measure(data, f(data), budget)} for name, f in chosen.items()])

    test_scores = {name: f(test) for name, f in approaches.items()}
    main_table = compare(test, approaches)

    budgets = pd.concat(
        [compare(test, approaches, budget).assign(alerts_per_day=budget) for budget in sorted([ALERTS_PER_DAY, *OTHER_BUDGETS])]
    )[["alerts_per_day", "approach", "fraud_caught", "precision_percent", "recall_percent"]]

    draws = pr_auc_ranges(test, test_scores)
    range_table = pd.DataFrame(
        [{"approach": name, "pr_auc_low": round(draws[name].quantile(0.025), 4), "pr_auc_high": round(draws[name].quantile(0.975), 4),
          "times_lightgbm_was_better": "" if name == "LightGBM" else f"{(draws['LightGBM'] > draws[name]).mean():.0%}"} for name in approaches]
    )

    by_day = []
    for name, score in test_scores.items():
        for day, alerts in daily_alerts(test, score, ALERTS_PER_DAY).groupby("day"):
            by_day.append({"approach": name, "day": day, "fraud_that_day": int(test.is_fraud[test.day == day].sum()),
                           "fraud_caught": int(alerts.is_fraud.sum()), "precision_percent": round(100 * alerts.is_fraud.mean(), 1)})

    alerts = daily_alerts(test, test_scores["LightGBM"], ALERTS_PER_DAY)
    night_table = pd.DataFrame(
        [{"time_of_day": label, "transactions": int(where.sum()), "fraud": int(test.is_fraud[where].sum()),
          "alerts": int((alerts.is_night == night).sum()), "fraud_caught": int(alerts.is_fraud[alerts.is_night == night].sum())}
         for label, night in (("00:00 to 08:00", 1), ("08:00 to 24:00", 0)) for where in [test.is_night == night]]
    )
    night_table["recall_percent"] = (100 * night_table.fraud_caught / night_table.fraud).round(1)

    without_time = compare(test, {
        "Simple rule": rule_score, "Simple rule without the night part": rule_score_without_time,
        "LightGBM": lightgbm, "LightGBM without hour and night": lightgbm_no_time,
    })

    importance = pd.DataFrame({"feature": FEATURES, "gain": lightgbm_model.booster_.feature_importance("gain")})
    importance["share_percent"] = (100 * importance.gain / importance.gain.sum()).round(1)
    importance = importance.sort_values("gain", ascending=False)[["feature", "share_percent"]]

    # The leakage demonstration, done last so it cannot influence anything above.
    cheating = FEATURES + LEAKY
    leaky_logistic = fit_logistic(train, cheating, **best["Logistic regression"])
    leaky_lightgbm, _ = fit_lightgbm(train, validation, cheating, **best["LightGBM"])
    leak_table = compare(test, {
        "Logistic regression": logistic, "Logistic regression with balances (leaky)": leaky_logistic,
        "LightGBM": lightgbm, "LightGBM with balances (leaky)": leaky_lightgbm,
    })

    # Keep the honest scores for choosing a threshold in stage 12.
    saved = pd.concat([
        part[["row_id", "split", "step", "day", "is_fraud", "amount"]].assign(
            rule=rule_score(part), logistic=logistic(part), lightgbm=lightgbm(part))
        for part in (validation, test, late)
    ])

    with duckdb.connect(PAYSIM_DATABASE) as connection:
        connection.register("saved", saved)
        connection.execute("create or replace table model_scores as select * from saved")

        def section(title, note, table):
            connection.register("report_table", table)
            text = to_markdown(connection.execute("select * from report_table"))
            return f"### {title}\n\n{note}\n\n{text}\n"

        def per_day(data):
            return len(data) / data.day.nunique()

        less_traffic = 100 * (1 - per_day(late) / per_day(test))
        less_rare = late.is_fraud.mean() / test.is_fraud.mean()
        most_precision = 100 * test.groupby("day").is_fraud.sum().clip(upper=ALERTS_PER_DAY).sum() / (ALERTS_PER_DAY * test.day.nunique())
        body = "\n".join([
            section("Main result: test days 15 to 17",
                    f"PR-AUC sums up precision and recall over every possible threshold. Guessing at random would score {test.is_fraud.mean():.4f}, the fraud rate. "
                    f"The other columns assume a team can check {ALERTS_PER_DAY} alerts a day, and picks each day's highest scores. "
                    f"A perfect model would reach {most_precision:.1f}% precision, because some days have fewer than {ALERTS_PER_DAY} frauds.", main_table),
            section("Different numbers of alerts", "More alerts catch more fraud, but more of them are false.", budgets),
            section("Could the difference be luck?",
                    "The test hours were redrawn at random 300 times. The range covers 95% of the results. The last column is how often LightGBM beat that approach on the same hours.", range_table),
            section("Each test day", f"With {ALERTS_PER_DAY} alerts a day.", pd.DataFrame(by_day)),
            section("Where does LightGBM find fraud?", f"With {ALERTS_PER_DAY} alerts a day.", night_table),
            section("How much depends on the time of day?",
                    "In PaySim, fraud runs all night while normal customers sleep. Real fraudsters may not behave this way, so results without the time features matter.", without_time),
            section("Late test: days 18 to 30",
                    f"There are {less_traffic:.0f}% fewer transactions a day here, so fraud is {less_rare:.0f} times less rare ({100 * late.is_fraud.mean():.1f}% of transactions). That alone makes fraud easier to find, and {ALERTS_PER_DAY} alerts cover a much bigger share of the day. So similar or slightly better numbers than the main test do not mean the models did better.", compare(late, approaches)),
            section("What LightGBM relies on", "Each feature's share of the improvement in the model's trees. This shows what the model uses, not what causes fraud.", importance),
            section("What leakage does: the balance columns added once",
                    "Same models and settings, plus the four balance columns. These results are not real. In PaySim the balances reveal the outcome, so a score like this should raise suspicion.", leak_table),
            section("Settings tried", "Chosen by PR-AUC on the validation days 13 and 14. The test days were not used.", settings_table),
        ])

    write_report("11_models.md", "Comparing fraud models", "train_models.py", body,
                 amounts="Amounts are in PaySim's own made-up currency, not KES.")


if __name__ == "__main__":
    main()
