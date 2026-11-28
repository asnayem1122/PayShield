from __future__ import annotations

import json
import os
from typing import Literal

import httpx

from app.core.config import Settings
from app.db.models import Transaction
from app.schemas import CopilotSummaryResponse

_DISCLAIMER_EN = "Read-only evidence summary. Does not alter risk_score or decision."
_DISCLAIMER_BN = (
    "শুধুমাত্র পঠনযোগ্য প্রমাণ সারসংক্ষেপ। risk_score বা decision পরিবর্তন করে না।"
)

_CHECKLIST_BY_RULE_EN: dict[str, str] = {
    "AMT_MODERATE": "Confirm sender intent for 25,000.00+ BDT transfer.",
    "AMT_ELEVATED": "Verify source of funds for elevated 50,000.00+ BDT transfer.",
    "AMT_HIGH": "Obtain Ops Lead sign-off for high-value >= 100,000.00 BDT transfer.",
    "STRUCTURING_BAND": "Check for split-transaction structuring just below tier thresholds.",
    "ROUND_AMOUNT": "Verify invoice or settlement purpose for exact 10,000.00 BDT multiple.",
    "OFF_HOURS_DHAKA": "Confirm customer activity during 02:00-05:00 Asia/Dhaka window.",
    "VELOCITY_10M": "Review rapid 10-minute transaction burst for automated or compromised activity.",
    "NEW_DEVICE": "Verify new device fingerprint against customer session logs.",
    "NEW_COUNTERPARTY": "Confirm beneficiary counterparty relationship with the account holder.",
}

_CHECKLIST_BY_RULE_BN: dict[str, str] = {
    "AMT_MODERATE": "২৫,০০০.০০+ টাকা লেনদেনের জন্য প্রেরকের উদ্দেশ্য নিশ্চিত করুন।",
    "AMT_ELEVATED": "৫০,০০০.০০+ টাকা লেনদেনের তহবিলের উৎস যাচাই করুন।",
    "AMT_HIGH": "১,০০,০০০.০০+ টাকা উচ্চ-মূল্যের লেনদেনের জন্য Ops Lead অনুমোদন নিন।",
    "STRUCTURING_BAND": "নির্ধারিত সীমার ঠিক নিচে বিভক্ত লেনদেন (structuring) হয়েছে কিনা পরীক্ষা করুন।",
    "ROUND_AMOUNT": "১০,০০০.০০ টাকার গুণিতক লেনদেনের চালান বা উদ্দেশ্য যাচাই করুন।",
    "OFF_HOURS_DHAKA": "রাত ০২:০০–০৫:০০ (Asia/Dhaka) সময়ে গ্রাহকের সক্রিয়তা নিশ্চিত করুন।",
    "VELOCITY_10M": "১০ মিনিটের মধ্যে দ্রুত একাধিক লেনদেনের কারণ পর্যালোচনা করুন।",
    "NEW_DEVICE": "গ্রাহকের সাম্প্রতিক সেশন লগের সাথে নতুন ডিভাইস আইডি যাচাই করুন।",
    "NEW_COUNTERPARTY": "হিসাবধারীর সাথে নতুন প্রাপকের (counterparty) সম্পর্ক নিশ্চিত করুন।",
}

_DEFAULT_LLM_ENDPOINT = "https://api.openai.com/v1/chat/completions"


def build_deterministic_copilot_summary(
    *,
    case_id: str,
    tx: Transaction,
    lang: Literal["en", "bn"],
) -> CopilotSummaryResponse:
    rules = json.loads(tx.triggered_rules_json)
    rule_parts = [f"{r['code']} (+{r['weight']})" for r in rules]
    amount_str = f"{tx.amount_paisa:.2f}"

    if lang == "bn":
        if rule_parts:
            reasons_text = ", ".join(rule_parts)
            summary = (
                f"লেনদেনটি {tx.decision} হিসেবে চিহ্নিত হয়েছে (স্কোর {tx.risk_score}/100, "
                f"পরিমাণ {amount_str} BDT)। কারণ: {reasons_text}।"
            )
        else:
            summary = (
                f"লেনদেনটি {tx.decision} হিসেবে চিহ্নিত হয়েছে (স্কোর {tx.risk_score}/100, "
                f"পরিমাণ {amount_str} BDT)। কোনো ঝুঁকি নিয়ম ট্রিগার হয়নি।"
            )
        checklist = [
            _CHECKLIST_BY_RULE_BN.get(
                r["code"], f"{r['code']} প্রমাণের ভিত্তিতে গ্রাহক যাচাই সম্পন্ন করুন।"
            )
            for r in rules
        ] or ["নিয়মিত অডিট লগ সংরক্ষণ করুন।"]
        return CopilotSummaryResponse(
            case_id=case_id,
            lang="bn",
            summary=summary,
            verification_checklist=checklist,
            source="deterministic_fallback",
            disclaimer=_DISCLAIMER_BN,
        )

    if rule_parts:
        reasons_text = ", ".join(rule_parts)
        summary = (
            f"Transaction flagged as {tx.decision} (score {tx.risk_score}/100, "
            f"amount {amount_str} BDT) due to {reasons_text}."
        )
    else:
        summary = (
            f"Transaction evaluated as {tx.decision} (score {tx.risk_score}/100, "
            f"amount {amount_str} BDT) with no triggered risk rules."
        )
    checklist = [
        _CHECKLIST_BY_RULE_EN.get(
            r["code"], f"Verify evidence for triggered rule {r['code']}."
        )
        for r in rules
    ] or ["Archive standard audit trail; no anomaly rules triggered."]

    return CopilotSummaryResponse(
        case_id=case_id,
        lang="en",
        summary=summary,
        verification_checklist=checklist,
        source="deterministic_fallback",
        disclaimer=_DISCLAIMER_EN,
    )


async def generate_copilot_summary(
    *,
    case_id: str,
    tx: Transaction,
    lang: Literal["en", "bn"],
    settings: Settings,
) -> CopilotSummaryResponse:
    api_key = (settings.copilot_api_key or "").strip()
    if not api_key:
        return build_deterministic_copilot_summary(case_id=case_id, tx=tx, lang=lang)

    endpoint = os.getenv("PAYSHIELD_COPILOT_ENDPOINT", _DEFAULT_LLM_ENDPOINT)
    model = os.getenv("PAYSHIELD_COPILOT_MODEL", "gpt-4o-mini")
    rules = json.loads(tx.triggered_rules_json)
    prompt_payload = {
        "decision": tx.decision,
        "risk_score": tx.risk_score,
        "amount_bdt": f"{tx.amount_paisa:.2f}",
        "tx_timestamp_dhaka": tx.tx_timestamp_dhaka,
        "triggered_rules": rules,
        "lang": lang,
    }

    try:
        async with httpx.AsyncClient(
            timeout=settings.copilot_timeout_seconds
        ) as client:
            resp = await client.post(
                endpoint,
                headers={"Authorization": f"Bearer {api_key}"},
                json={
                    "model": model,
                    "temperature": 0,
                    "response_format": {"type": "json_object"},
                    "messages": [
                        {
                            "role": "system",
                            "content": (
                                "You are a read-only fraud evidence narrator. "
                                "Never recalculate amounts or change risk_score/decision. "
                                "Return JSON with keys 'summary' (string) and "
                                "'verification_checklist' (list of strings)."
                            ),
                        },
                        {"role": "user", "content": json.dumps(prompt_payload)},
                    ],
                },
            )
            resp.raise_for_status()
            data = resp.json()
            content = data["choices"][0]["message"]["content"]
            parsed = json.loads(content)
            summary = str(parsed["summary"]).strip()
            checklist = [str(item).strip() for item in parsed["verification_checklist"]]
            if not summary or not checklist:
                raise ValueError("Empty LLM copilot response fields")
            return CopilotSummaryResponse(
                case_id=case_id,
                lang=lang,
                summary=summary,
                verification_checklist=checklist,
                source="llm",
                disclaimer=_DISCLAIMER_BN if lang == "bn" else _DISCLAIMER_EN,
            )
    except (httpx.HTTPError, KeyError, IndexError, TypeError, ValueError, json.JSONDecodeError):
        return build_deterministic_copilot_summary(case_id=case_id, tx=tx, lang=lang)
