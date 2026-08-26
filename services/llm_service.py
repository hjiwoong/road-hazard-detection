"""
============================================================
services/llm_service.py — 멀티모달 LLM 해석 서비스  [수정본]
============================================================
🟥 [AI] 딥러닝 20차시(LLM + 멀티모달 LLM) 코드가 들어가는 곳

역할: 감지된 사진을 "보고" 상황을 자연어로 해석 + 심각도 판정

🔧 이번 수정에서 고친 것
   ① 🔴 ai_severity 타입 보증 — LLM 이 "5"(문자열)를 줘도 앱이 안 죽게
   ② 🔴 JSON 파싱 실패 방어 — LLM 응답이 깨져도 500 이 안 나게
   ③ 🔴 진짜 AI 실패 시 폴백 (API 키 없음·요금 초과·네트워크)
   ④ risk_factors 가 목록이 아닐 때 보정
   ⑤ 안 쓰는 import os 제거
   ⑥ mock 에서 d["type"] → d.get("type") 로 방어

🔴 왜 ①이 중요한가
   앱의 Analysis.fromJson 은 이렇다:
     aiSeverity: json['ai_severity'] as int? ?? 3

   ?? 3 이 있으니 안전해 보이지만 아니다.
   LLM 이 "5" 를 주면 as int? 에서 '문자열을 int 로 우겼다'며 터진다.
   (?? 는 null 일 때만 작동한다. 타입이 다른 건 못 막는다)

   🔴 LLM 은 JSON 모드로 요청해도 숫자를 문자열로 주는 일이 흔하다.
      서버에서 int 로 확정해서 내보내야 한다.

📤 출력 형식 (앱이 기대하는 형식)
   {
     "description": "깊은 포트홀이 도로 중앙에...",  # 상황 설명 (str)
     "ai_severity": 5,                              # AI 판정 심각도 1~5 (int)
     "location_hint": "도심 2차선 도로",             # 위치 힌트 (str)
     "risk_factors": ["차량 손상", "우천 시 위험"]    # 위험 요인 (list[str])
   }
============================================================
"""
import json
import base64

USE_REAL_AI = False

FALLBACK_ON_ERROR = True

def _as_int(v, default=3, lo=1, hi=5):
    try:
        n = int(float(v))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, n))

def _normalize(result, detections):
    if not isinstance(result, dict):
        result = {}

    fallback_sev = max(
        (_as_int(d.get("severity"), 3) for d in detections or []),
        default=3,
    )

    raw_factors = result.get("risk_factors")
    if isinstance(raw_factors, list):
        factors = [str(x) for x in raw_factors if x is not None]
    elif raw_factors:
        factors = [str(raw_factors)]
    else:
        factors = []

    return {
        "description": str(result.get("description") or "해석을 생성하지 못했습니다."),
        "ai_severity": _as_int(result.get("ai_severity"), default=fallback_sev),
        "location_hint": str(result.get("location_hint") or "위치 확인 중"),
        "risk_factors": factors,
    }

def _mock_interpret(image_path: str, detections: list):
    types = ", ".join(str(d.get("type", "위험")) for d in detections)
    max_sev = max(
        (_as_int(d.get("severity"), 3) for d in detections),
        default=3,
    )
    return {
        "description": f"전방 도로에 {types}이(가) 감지되었습니다. "
                       f"특히 심각도가 높은 위험이 있어 감속 및 우회가 권장됩니다.",
        "ai_severity": max_sev,
        "location_hint": "도심 도로",
        "risk_factors": ["차량 하부 손상 위험", "타이어 파손 가능", "우천 시 위험 증가"],
    }

def _encode_image(image_path: str) -> str:
    with open(image_path, "rb") as f:
        return base64.b64encode(f.read()).decode("utf-8")

def _real_interpret(image_path: str, detections: list):
    from openai import OpenAI
    client = OpenAI()

    img_b64 = _encode_image(image_path)
    detected_types = ", ".join(str(d.get("type", "위험")) for d in detections)

    prompt = f"""당신은 도로 안전 전문가입니다.
이 도로 사진에서 {detected_types}이(가) 감지되었습니다.
사진을 보고 아래 JSON 형식으로만 답하세요:
{{
  "description": "상황을 2~3문장으로 설명 (심각도, 위치, 위험성)",
  "ai_severity": 1~5 사이 정수 (5가 가장 위험, 반드시 숫자로),
  "location_hint": "도로 종류/위치 추정 (예: 도심 2차선)",
  "risk_factors": ["구체적 위험 요인들"]
}}"""

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[{
            "role": "user",
            "content": [
                {"type": "text", "text": prompt},
                {"type": "image_url",
                 "image_url": {"url": f"data:image/jpeg;base64,{img_b64}"}},
            ],
        }],
        response_format={"type": "json_object"},
        max_tokens=500,
    )

    content = response.choices[0].message.content

    try:
        return json.loads(content)
    except (json.JSONDecodeError, TypeError) as e:
        print(f"⚠️ [LLM] JSON 파싱 실패: {e}")
        print(f"   받은 내용: {str(content)[:200]}")
        return {}

def interpret_situation(image_path: str, detections: list):
    if not USE_REAL_AI:
        return _normalize(_mock_interpret(image_path, detections), detections)

    try:
        return _normalize(_real_interpret(image_path, detections), detections)
    except Exception as e:
        print(f"❌ [LLM] 해석 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [LLM] 가짜 해석으로 대체합니다 (FALLBACK_ON_ERROR=True)")
        return _normalize(_mock_interpret(image_path, detections), detections)
