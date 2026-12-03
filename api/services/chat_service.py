"""
============================================================
services/chat_service.py — AI 고객센터 응답 서비스
============================================================
🟥 [AI] 딥러닝 20차시(LLM) 코드가 들어가는 곳

역할: 사용자의 질문에 답하고, 다음에 물어볼 만한 질문을 제안한다

  - Flutter 96h 때: USE_REAL_AI = False → 키워드 매칭 (뼈대 테스트)
  - 딥러닝 20차시 후: USE_REAL_AI = True → LLM 이 진짜 대화

💡 다른 services/ 파일들과 구조가 똑같다
   USE_REAL_AI 스위치 / _mock_* / _real_* / _normalize / 공개 함수

📤 출력 형식 (앱이 기대하는 형식)
   {
     "reply": "사진으로 감지하거나 직접 신고할 수 있습니다...",  # 답변 (str)
     "suggestions": ["처리는 얼마나 걸리나요?", "..."]           # 추천 질문 (list)
   }

📝 ⬇️ 채팅 내용은 아래 _FAQ 만 고치면 된다 ⬇️
============================================================
"""
import json

USE_REAL_AI = False
FALLBACK_ON_ERROR = True

MAX_SUGGESTIONS = 3

USE_RAG_FOR_LAW = False

_LAW_KEYWORDS = [
    "법", "법규", "법령", "규정", "조례", "조항", "시행령",
    "근거", "의무", "책임", "보상", "배상", "처벌", "기준은",
]

_FAQ = [
    {
        "keywords": ["연락처", "전화", "문의처", "번호", "담당부서", "운영시간",
                     "몇시", "언제까지", "상담"],
        "answer": (
            "담당 부서 연락처입니다.\n\n"
            "📞 대표전화  02-000-0000\n"
            "📞 긴급신고  국번없이 120\n"
            "🕐 운영시간  평일 09:00 ~ 18:00\n"
            "             (점심 12:00 ~ 13:00 제외)\n"
            "📍 주소      서울특별시 ○○구 ○○로 000\n\n"
            "※ 야간·주말에도 앱 신고는 접수되며, 다음 근무일에 확인합니다.\n"
            "※ 도로 위 사고 등 급한 상황은 119 로 연락해 주세요."
        ),
        "follow": ["신고는 어떻게 하나요?", "처리는 얼마나 걸리나요?"],
    },
    {
        "keywords": ["내 신고", "내신고", "조회", "확인", "목록", "이력", "내역"],
        "answer": (
            "화면 아래 [내 신고] 탭에서 볼 수 있습니다.\n\n"
            "위쪽 [전체 / 접수 / 처리중 / 완료] 버튼으로 상태별로 걸러 볼 수 있고, "
            "오른쪽 위 새로고침 버튼으로 최신 상태를 받아옵니다.\n\n"
            "※ 로그인한 상태에서 한 신고만 표시됩니다."
        ),
        "follow": ["신고 상태는 무슨 뜻인가요?", "신고를 취소할 수 있나요?"],
    },
    {
        "keywords": ["신고", "등록", "올리", "찍", "촬영"],
        "answer": (
            "위험 신고는 두 가지 방법이 있습니다.\n\n"
            "① 사진으로 감지 — 홈에서 [사진으로 위험 감지]를 누르고 "
            "도로 사진을 찍거나 고르면 AI가 위험을 찾아 신고서를 만들어 줍니다.\n\n"
            "② 직접 신고 — 홈에서 [위험 직접 신고]를 누르고 "
            "종류·심각도·위치를 직접 골라 신고합니다."
        ),
        "follow": ["처리는 얼마나 걸리나요?", "심각도는 어떻게 정하나요?"],
    },
    {
        "keywords": ["상태", "접수", "처리중", "완료", "진행"],
        "answer": (
            "신고 상태는 세 단계입니다.\n\n"
            "🔴 접수 — 신고가 들어왔고 담당자 확인을 기다리는 중입니다.\n"
            "🟠 처리중 — 담당 부서가 확인해 조치를 진행하고 있습니다.\n"
            "🟢 완료 — 조치가 끝났습니다.\n\n"
            "[내 신고] 탭에서 상태별로 걸러 볼 수 있습니다."
        ),
        "follow": ["처리는 얼마나 걸리나요?", "내 신고는 어디서 보나요?"],
    },
    {
        "keywords": ["얼마나", "기간", "며칠", "언제", "오래"],
        "answer": (
            "심각도에 따라 다릅니다.\n\n"
            "· 심각도 4~5 (긴급) — 24시간 이내 응급 조치를 목표로 합니다.\n"
            "· 심각도 1~3 — 순차적으로 처리되며 보통 1~2주가 걸립니다.\n\n"
            "처리 상황은 [내 신고] 탭에서 확인하실 수 있습니다."
        ),
        "follow": ["심각도는 어떻게 정하나요?", "신고 상태는 무슨 뜻인가요?"],
    },
    {
        "keywords": ["심각도", "등급", "위험도", "긴급"],
        "answer": (
            "심각도는 1~5 단계입니다.\n\n"
            "1~2 — 경미 (작은 균열 등)\n"
            "3 — 보통\n"
            "4~5 — 긴급 (차량 손상이나 사고 위험)\n\n"
            "직접 신고할 때는 슬라이더로 직접 고르고, "
            "사진 감지에서는 AI가 판단해 제안합니다. "
            "4 이상은 긴급으로 분류되어 우선 처리됩니다."
        ),
        "follow": ["어떤 위험을 신고할 수 있나요?", "처리는 얼마나 걸리나요?"],
    },
    {
        "keywords": ["종류", "포트홀", "균열", "맨홀", "낙하물", "결빙", "무엇을"],
        "answer": (
            "다섯 가지를 신고할 수 있습니다.\n\n"
            "· 포트홀 — 도로가 파여 생긴 구멍\n"
            "· 균열 — 도로 표면이 갈라진 곳\n"
            "· 맨홀 — 뚜껑이 파손되거나 튀어나온 맨홀\n"
            "· 낙하물 — 도로에 떨어진 물건\n"
            "· 결빙 — 얼어붙은 노면\n\n"
            "사진으로 감지하면 AI가 종류를 자동으로 판단합니다."
        ),
        "follow": ["신고는 어떻게 하나요?", "심각도는 어떻게 정하나요?"],
    },
    {
        "keywords": ["위치", "gps", "지도", "안 잡", "안잡", "좌표"],
        "answer": (
            "위치를 못 가져올 때는 이렇게 확인해 보세요.\n\n"
            "① 휴대폰 설정에서 위치(GPS)가 켜져 있는지\n"
            "② 앱에 위치 권한을 허용했는지\n"
            "③ 실내라면 창가나 실외로 이동 (GPS 신호가 약할 수 있습니다)\n\n"
            "그래도 안 되면 잠시 후 [위치 다시 가져오기]를 눌러 주세요."
        ),
        "follow": ["사진이 안 올라가요", "신고는 어떻게 하나요?"],
    },
    {
        "keywords": ["사진", "이미지", "업로드", "카메라", "갤러리", "안 올라"],
        "answer": (
            "사진 업로드가 안 될 때는 이렇게 확인해 보세요.\n\n"
            "· 파일 형식 — jpg, png, webp 만 올릴 수 있습니다\n"
            "· 파일 크기 — 10MB 이하여야 합니다\n"
            "· 권한 — 카메라·사진 접근을 허용했는지 확인해 주세요\n\n"
            "앱이 자동으로 사진을 압축해 보내므로 보통은 크기 문제가 없습니다."
        ),
        "follow": ["위치가 안 잡혀요", "신고는 어떻게 하나요?"],
    },
    {
        "keywords": ["비밀번호", "패스워드", "암호"],
        "answer": (
            "비밀번호는 다음 조건을 모두 만족해야 합니다.\n\n"
            "· 8자 이상\n"
            "· 영문 대문자 1개 이상\n"
            "· 영문 소문자 1개 이상\n"
            "· 숫자 1개 이상\n"
            "· 특수문자 1개 이상\n\n"
            "예) Test1234!"
        ),
        "follow": ["구글 로그인은 어떻게 하나요?", "로그아웃은 어떻게 하나요?"],
    },
    {
        "keywords": ["로그인", "가입", "계정", "구글", "로그아웃"],
        "answer": (
            "이메일 또는 구글 계정으로 이용할 수 있습니다.\n\n"
            "· 이메일 — 회원가입 후 이메일과 비밀번호로 로그인합니다.\n"
            "· 구글 — 로그인 화면의 [Google로 계속하기]를 누르면 됩니다.\n\n"
            "로그아웃은 홈 화면 오른쪽 위 ⋮ 메뉴에서 할 수 있습니다."
        ),
        "follow": ["비밀번호 조건이 어떻게 되나요?", "내 정보는 어디서 보나요?"],
    },
    {
        "keywords": ["취소", "삭제", "수정", "잘못"],
        "answer": (
            "죄송합니다. 현재 앱에서는 신고를 직접 취소하거나 수정할 수 없습니다.\n\n"
            "잘못 신고하신 경우 관할 기관에서 확인 후 처리하므로 "
            "그대로 두셔도 괜찮습니다.\n\n"
            "급한 정정이 필요하시면 담당 부서로 연락해 주세요."
        ),
        "follow": ["내 신고는 어디서 보나요?", "신고 상태는 무슨 뜻인가요?"],
    },
    {
        "keywords": ["내 정보", "내정보", "프로필", "이메일 변경"],
        "answer": (
            "홈 화면 오른쪽 위 ⋮ 메뉴에서 [내 정보]를 누르면 "
            "이메일·로그인 방식·가입일과 지금까지 신고한 건수를 볼 수 있습니다."
        ),
        "follow": ["로그아웃은 어떻게 하나요?", "내 신고는 어디서 보나요?"],
    },
    {
        "keywords": ["안녕", "하이", "hello", "반가"],
        "answer": (
            "안녕하세요! 도로 위험 감지 고객센터입니다. 🙂\n"
            "신고 방법이나 처리 상황에 대해 궁금한 점을 물어보세요."
        ),
        "follow": ["신고는 어떻게 하나요?", "처리는 얼마나 걸리나요?"],
    },
    {
        "keywords": ["고마", "감사", "잘 알", "알겠", "됐"],
        "answer": (
            "도움이 되었다니 다행입니다. 🙂\n"
            "안전한 도로를 위해 신고해 주셔서 감사합니다."
        ),
        "follow": ["신고는 어떻게 하나요?"],
    },
]

_FALLBACK = {
    "answer": (
        "죄송합니다. 잘 이해하지 못했습니다. 😢\n"
        "아래 질문 중에서 골라 보시거나, 다른 표현으로 다시 물어봐 주세요."
    ),
    "follow": [
        "신고는 어떻게 하나요?",
        "처리는 얼마나 걸리나요?",
        "내 신고는 어디서 보나요?",
    ],
}

GREETING = (
    "안녕하세요! 도로 위험 감지 고객센터입니다. 🙂\n"
    "무엇을 도와드릴까요?"
)
GREETING_SUGGESTIONS = [
    "신고는 어떻게 하나요?",
    "처리는 얼마나 걸리나요?",
    "내 신고는 어디서 보나요?",
]

def _is_law_question(message: str) -> bool:
    text = (message or "").lower().replace(" ", "")
    return any(k.replace(" ", "") in text for k in _LAW_KEYWORDS)

def _rag_answer(message: str):
    from services.rag_service import search_by_text

    docs = search_by_text(message, k=2)
    if not docs:
        return None

    lines = ["관련 규정을 찾았습니다.\n"]
    for d in docs:
        lines.append(f"📄 {d['title']}")
        if d.get("source"):
            lines.append(f"   (출처: {d['source']})")
        lines.append(f"   {d['content']}\n")
    lines.append("※ 자세한 내용은 담당 부서로 문의해 주세요.")
    return "\n".join(lines)

def _normalize(result):
    if not isinstance(result, dict):
        result = {}

    reply = str(result.get("reply") or _FALLBACK["answer"])

    raw = result.get("suggestions")
    if isinstance(raw, list):
        sugg = [str(x) for x in raw if x][:MAX_SUGGESTIONS]
    elif raw:
        sugg = [str(raw)]
    else:
        sugg = []

    return {"reply": reply, "suggestions": sugg}

def _mock_reply(message: str, history: list, context: dict | None = None):
    text = (message or "").lower().replace(" ", "")

    if USE_RAG_FOR_LAW and _is_law_question(message):
        rag = _rag_answer(message)
        if rag:
            return {
                "reply": rag,
                "suggestions": ["신고는 어떻게 하나요?", "처리는 얼마나 걸리나요?"],
            }

    best = None
    best_score = 0
    for item in _FAQ:
        score = 0
        for kw in item["keywords"]:
            if kw.lower().replace(" ", "") in text:
                score += 1
        if score > best_score:
            best_score = score
            best = item

    if best is None:
        return {"reply": _FALLBACK["answer"], "suggestions": _FALLBACK["follow"]}

    reply = best["answer"]

    if context and context.get("total"):
        if any(k in text for k in ["내신고", "내역", "조회", "확인", "목록", "상태"]):
            reply += (
                f"\n\n───────────────\n"
                f"📋 현재 회원님의 신고 현황\n"
                f"   전체 {context['total']}건"
                f" · 접수 {context.get('접수', 0)}건"
                f" · 처리중 {context.get('처리중', 0)}건"
                f" · 완료 {context.get('완료', 0)}건"
            )

    return {"reply": reply, "suggestions": best["follow"]}

def _real_reply(message: str, history: list, context: dict | None = None):
    from openai import OpenAI
    client = OpenAI()

    knowledge = "\n\n".join(
        f"[{', '.join(f['keywords'][:3])}]\n{f['answer']}" for f in _FAQ
    )

    law_ctx = ""
    if USE_RAG_FOR_LAW and _is_law_question(message):
        try:
            from services.rag_service import search_by_text
            docs = search_by_text(message, k=3)
            if docs:
                law_ctx = "\n\n[검색된 법규 — 이 내용을 근거로 답하세요]\n" + "\n".join(
                    f"· {d['title']} ({d['source']}): {d['content']}" for d in docs
                )
        except Exception as e:
            print(f"⚠️ [Chat] 법규 검색 건너뜀: {e}")

    ctx = ""
    if context and context.get("total"):
        ctx = (
            f"\n\n[이 사용자의 신고 현황] 전체 {context['total']}건, "
            f"접수 {context.get('접수', 0)}건, "
            f"처리중 {context.get('처리중', 0)}건, "
            f"완료 {context.get('완료', 0)}건"
        )

    system = f"""당신은 '도로 위험 감지' 앱의 고객센터 상담원입니다.
아래 안내 자료를 근거로만 답하세요. 자료에 없는 내용은 지어내지 말고
"담당 부서로 문의해 주세요" 라고 안내하세요.

말투: 친절한 존댓말, 3~5문장 이내로 간결하게.

[안내 자료]
{knowledge}{ctx}{law_ctx}

답변은 아래 JSON 형식으로만 출력하세요:
{{
  "reply": "답변 내용",
  "suggestions": ["이어서 물어볼 만한 질문 2~3개"]
}}"""

    messages = [{"role": "system", "content": system}]
    for h in (history or [])[-6:]:
        role = "assistant" if h.get("role") == "bot" else "user"
        messages.append({"role": role, "content": str(h.get("text", ""))})
    messages.append({"role": "user", "content": message})

    response = client.chat.completions.create(
        model="gpt-4o-mini",
        messages=messages,
        response_format={"type": "json_object"},
        max_tokens=500,
    )

    content = response.choices[0].message.content
    try:
        return json.loads(content)
    except (json.JSONDecodeError, TypeError) as e:
        print(f"⚠️ [Chat] JSON 파싱 실패: {e}")
        print(f"   받은 내용: {str(content)[:200]}")
        return {}

def chat(message: str, history: list, context: dict | None = None):
    if not USE_REAL_AI:
        return _normalize(_mock_reply(message, history, context))

    try:
        return _normalize(_real_reply(message, history, context))
    except Exception as e:
        print(f"❌ [Chat] 응답 생성 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [Chat] 키워드 매칭으로 대체합니다 (FALLBACK_ON_ERROR=True)")
        return _normalize(_mock_reply(message, history, context))
