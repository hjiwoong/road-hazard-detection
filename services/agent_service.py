"""
============================================================
services/agent_service.py — AI Agent 대응/신고서 생성 서비스  [수정본]
============================================================
🟥 [AI] 딥러닝 22차시(AI Agent) 코드가 들어가는 곳

역할: 감지+해석+규정을 종합해 → 사용자 안내문 + 자동 신고서 생성

🔧 이번 수정에서 고친 것
   ① 🔴 report_draft 의 severity 타입 보증 (LLM 이 "5" 를 줘도 안전)
   ② 🔴 JSON 파싱 실패 방어
   ③ 🔴 진짜 AI 실패 시 폴백
   ④ report_draft 필드 누락 방어 (6개 필드를 항상 채운다)
   ⑤ 안 쓰는 import os 제거
   ⑥ mock 에서 d["severity"] → d.get("severity") 로 방어

🔴 왜 ①이 중요한가
   앱의 ReportDraft.fromJson 은
     severity: json['severity'] as int? ?? 3
   인데, LLM 이 "5"(문자열)를 주면 as int? 에서 터진다.
   (?? 는 null 만 막는다. 타입 불일치는 못 막는다)

💡 Agent의 핵심 = "감지 결과에 따라 무엇을 할지 스스로 판단"
   심각도 낮으면 안내만, 높으면 신고서까지 자동 작성.

📤 출력 형식 (앱이 기대하는 형식)
   {
     "guidance": "감속하여 우회하세요...",   # 사용자 안내문 (str)
     "report_draft": {                       # 자동 신고서 (없으면 null)
       "hazard_type": "포트홀",
       "location": "...", "severity": 5,     # ← severity 는 반드시 int
       "description": "...", "regulation": "도로법 제55조",
       "recommended_action": "24시간 내 응급 복구"
     },
     "should_report": True                   # Agent 판단
   }
============================================================
"""
import json

USE_REAL_AI = False

FALLBACK_ON_ERROR = True

REPORT_THRESHOLD = 3

def _as_int(v, default=3, lo=1, hi=5):
    try:
        n = int(float(v))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, n))

def _normalize(result, detections, analysis, regulations):
    if not isinstance(result, dict):
        result = {}

    analysis = analysis or {}
    regulations = regulations or []

    should_report = bool(result.get("should_report", False))

    guidance = str(result.get("guidance") or "안전 운전하세요.")

    draft = result.get("report_draft")
    if should_report and isinstance(draft, dict):
        top_type = ""
        if detections:
            top = max(detections, key=lambda d: _as_int(d.get("severity"), 0, lo=0))
            top_type = str(top.get("type", ""))
        reg_title = regulations[0].get("title", "관련 규정") if regulations else "관련 규정"

        report_draft = {
            "hazard_type": str(draft.get("hazard_type") or top_type or "도로 위험"),
            "location": str(draft.get("location")
                            or analysis.get("location_hint") or "위치 확인 중"),
            "severity": _as_int(draft.get("severity"),
                                default=_as_int(analysis.get("ai_severity"), 3)),
            "description": str(draft.get("description")
                               or analysis.get("description") or ""),
            "regulation": str(draft.get("regulation") or reg_title),
            "recommended_action": str(draft.get("recommended_action")
                                      or "관할 기관 확인 후 조치 권장"),
        }
    else:
        report_draft = None

    return {
        "guidance": guidance,
        "report_draft": report_draft,
        "should_report": should_report,
    }

def _mock_generate(detections: list, analysis: dict, regulations: list):
    analysis = analysis or {}

    if not detections:
        return {
            "guidance": "감지된 위험이 없습니다. 안전 운전하세요.",
            "report_draft": None,
            "should_report": False,
        }

    top = max(detections, key=lambda d: _as_int(d.get("severity"), 0, lo=0))
    severity = _as_int(analysis.get("ai_severity"),
                       default=_as_int(top.get("severity"), 3))
    should_report = severity >= REPORT_THRESHOLD

    reg_title = regulations[0].get("title", "관련 규정") if regulations else "관련 규정"
    top_type = str(top.get("type", "위험"))

    guidance = (
        f"전방에 {top_type}이(가) 있습니다. 감속하여 안전하게 우회하세요. "
    )
    if should_report:
        guidance += f"심각도가 높아 신고를 권장합니다. ({reg_title} 참고)"

    report_draft = {
        "hazard_type": top_type,
        "location": analysis.get("location_hint", "위치 확인 중"),
        "severity": severity,
        "description": analysis.get("description", ""),
        "regulation": reg_title,
        "recommended_action": "24시간 내 응급 복구 조치 권장",
    } if should_report else None

    return {
        "guidance": guidance,
        "report_draft": report_draft,
        "should_report": should_report,
    }

def _real_generate(detections: list, analysis: dict, regulations: list):
    from openai import OpenAI
    client = OpenAI()

    analysis = analysis or {}
    regulations = regulations or []

    detected = ", ".join(
        f"{d.get('type', '위험')}(심각도{d.get('severity', '?')})"
        for d in detections or []
    )
    reg_text = "\n".join(
        f"- {r.get('title', '')}: {r.get('content', '')}" for r in regulations
    )

    prompt = f"""당신은 도로 위험 대응 AI Agent입니다.
아래 정보를 종합해 판단하고 대응하세요.

[감지된 위험] {detected}
[상황 해석] {analysis.get('description', '')}
[관련 규정]
{reg_text}

다음을 판단해 JSON으로만 답하세요:
1. 이 위험을 신고해야 하는가? (심각도·위험성 고려)
2. 사용자에게 줄 안내문 (행동 요령)
3. 신고가 필요하면 신고서 초안

{{
  "should_report": true/false,
  "guidance": "사용자 안내문 (2~3문장)",
  "report_draft": {{
    "hazard_type": "위험 종류",
    "location": "위치",
    "severity": 1~5 사이 정수 (반드시 숫자로),
    "description": "상황 설명",
    "regulation": "근거 규정",
    "recommended_action": "권고 조치"
  }}
}}
신고가 불필요하면 report_draft는 null."""

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[{"role": "user", "content": prompt}],
        response_format={"type": "json_object"},
        max_tokens=600,
    )

    content = response.choices[0].message.content

    try:
        return json.loads(content)
    except (json.JSONDecodeError, TypeError) as e:
        print(f"⚠️ [Agent] JSON 파싱 실패: {e}")
        print(f"   받은 내용: {str(content)[:200]}")
        return {}

def generate_response(detections: list, analysis: dict, regulations: list):
    if not USE_REAL_AI:
        return _normalize(
            _mock_generate(detections, analysis, regulations),
            detections, analysis, regulations,
        )

    try:
        return _normalize(
            _real_generate(detections, analysis, regulations),
            detections, analysis, regulations,
        )
    except Exception as e:
        print(f"❌ [Agent] 생성 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [Agent] 가짜 생성으로 대체합니다 (FALLBACK_ON_ERROR=True)")
        return _normalize(
            _mock_generate(detections, analysis, regulations),
            detections, analysis, regulations,
        )
