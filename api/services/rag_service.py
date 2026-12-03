"""
============================================================
services/rag_service.py — RAG 규정·대처법 검색 서비스  [수정본]
============================================================
🟥 [AI] 딥러닝 21차시(RAG) 코드가 들어가는 곳

역할: 감지·해석 상황에 맞는 법규·대처법·신고절차를 지식베이스에서 검색

🔧 이번 수정에서 고친 것
   ① 🔴 knowledge/ 폴더가 비었을 때 방어
        → 문서 0개로 벡터DB 를 만들려다 터지던 자리
   ② 🔴 진짜 AI 실패 시 폴백 (임베딩 API 오류·패키지 미설치)
   ③ 출력 형식 보증 (title/source/content 가 항상 문자열)
   ④ mock 에서 d["type"] → d.get("type") 로 방어

🔴 왜 ①이 중요한가
   _build_vectorstore 는 knowledge/ 폴더의 파일을 읽는다.
   폴더가 없거나 비어 있으면 docs=[] → chunks=[] 가 되고,
   Chroma.from_documents([]) 가 예외를 던진다.

   딥러닝 21차시에 스위치만 켜고 문서를 아직 안 넣었다면
   바로 이 상황이 된다. 흔한 실수라 미리 막아둔다.

📤 출력 형식 (앱이 기대하는 형식)
   [
     {
       "title": "도로법 시행령 제55조",     # 문서 제목 (str)
       "source": "도로법",                  # 출처 (str)  ← RAG 의 핵심!
       "content": "도로 관리청은 포트홀..."  # 내용 요약 (str)
     }, ...
   ]

📁 RAG용 문서: knowledge/ 폴더에 도로 규정·대처법 텍스트를 넣는다.
============================================================
"""
import os

USE_REAL_AI = False

FALLBACK_ON_ERROR = True

KNOWLEDGE_DIR = "knowledge"
PERSIST_DIR = "chroma_db"

def _normalize(regulations):
    out = []
    for r in regulations or []:
        if not isinstance(r, dict):
            continue
        out.append({
            "title": str(r.get("title") or "관련 규정"),
            "source": str(r.get("source") or ""),
            "content": str(r.get("content") or ""),
        })
    return out

_MOCK_KNOWLEDGE = {
    "포트홀": [
        {"title": "도로법 시행령 제55조", "source": "도로법",
         "content": "도로 관리청은 포트홀 등 도로 파손 발견 시 24시간 이내 "
                    "응급 복구 조치를 시행해야 한다."},
        {"title": "포트홀 응급 대처 가이드", "source": "국토부 안전매뉴얼",
         "content": "운전자는 포트홀 발견 시 급제동·급조향을 피하고 서행하며, "
                    "충분한 안전 거리를 확보한다."},
    ],
    "맨홀": [
        {"title": "맨홀 관리 지침", "source": "국토부",
         "content": "맨홀 뚜껑 파손·이탈 시 즉시 관할 지자체에 신고하고 "
                    "차량·보행자 접근을 차단한다."},
    ],
    "균열": [
        {"title": "도로 균열 관리 기준", "source": "도로 유지관리 매뉴얼",
         "content": "균열 폭 3mm 이상은 보수 대상. 방치 시 포트홀로 확대될 수 있다."},
    ],
}
_MOCK_COMMON = {
    "title": "도로 파손 신고 절차", "source": "안전신문고",
    "content": "안전신문고 앱으로 위치·사진을 첨부해 신고. 접수 후 관할 지자체가 처리한다.",
}

def _mock_search(detections: list, analysis: dict):
    results = []
    seen = set()
    for d in detections or []:
        for doc in _MOCK_KNOWLEDGE.get(d.get("type"), []):
            if doc["title"] not in seen:
                results.append(doc)
                seen.add(doc["title"])
    results.append(_MOCK_COMMON)
    return results[:3]

_vectorstore = None

def _load_documents():
    from langchain_core.documents import Document

    docs = []
    if not os.path.exists(KNOWLEDGE_DIR):
        print(f"⚠️ [RAG] '{KNOWLEDGE_DIR}/' 폴더가 없습니다.")
        return docs

    for fname in sorted(os.listdir(KNOWLEDGE_DIR)):
        if fname.endswith((".txt", ".md")):
            path = os.path.join(KNOWLEDGE_DIR, fname)
            with open(path, encoding="utf-8") as f:
                text = f.read().strip()
            if text:
                docs.append(Document(
                    page_content=text,
                    metadata={"source": fname},
                ))
    return docs

def _build_vectorstore(embeddings):
    from langchain_chroma import Chroma
    from langchain_text_splitters import RecursiveCharacterTextSplitter

    docs = _load_documents()

    if not docs:
        raise RuntimeError(
            f"'{KNOWLEDGE_DIR}/' 에 규정 문서(.txt/.md)가 없습니다. "
            "문서를 넣거나 USE_REAL_AI 를 False 로 두세요."
        )

    print(f"📚 [RAG] 문서 {len(docs)}개로 벡터DB를 만듭니다...")

    splitter = RecursiveCharacterTextSplitter(chunk_size=500, chunk_overlap=100)
    chunks = splitter.split_documents(docs)

    return Chroma.from_documents(
        documents=chunks,
        embedding=embeddings,
        collection_name="road_regulations",
        persist_directory=PERSIST_DIR,
    )

def _get_vectorstore():
    global _vectorstore
    if _vectorstore is not None:
        return _vectorstore

    from langchain_chroma import Chroma
    from langchain_openai import OpenAIEmbeddings

    embeddings = OpenAIEmbeddings(model="text-embedding-3-small")

    if os.path.exists(PERSIST_DIR):
        _vectorstore = Chroma(
            collection_name="road_regulations",
            embedding_function=embeddings,
            persist_directory=PERSIST_DIR,
        )
    else:
        _vectorstore = _build_vectorstore(embeddings)
    return _vectorstore

def _real_search(detections: list, analysis: dict):
    vectorstore = _get_vectorstore()

    types = " ".join(str(d.get("type", "")) for d in detections or [])
    desc = (analysis or {}).get("description", "")
    query = f"{types} 도로 위험 대처법 규정 신고 {desc}"

    results = vectorstore.similarity_search(query, k=3)

    regulations = []
    for doc in results:
        content = doc.page_content
        regulations.append({
            "title": doc.metadata.get("title", doc.metadata.get("source", "관련 규정")),
            "source": doc.metadata.get("source", "지식베이스"),
            "content": content[:150] + ("..." if len(content) > 150 else ""),
        })
    return regulations

def _mock_search_by_text(query: str, k: int = 3):
    text = (query or "").lower().replace(" ", "")

    all_docs = []
    for docs in _MOCK_KNOWLEDGE.values():
        all_docs.extend(docs)
    all_docs.append(_MOCK_COMMON)

    scored = []
    for doc in all_docs:
        haystack = (doc["title"] + doc["content"]).lower().replace(" ", "")
        score = 0
        for token in set(t for t in _tokenize(text) if len(t) >= 2):
            if token in haystack:
                score += 1
        if score > 0:
            scored.append((score, doc))

    scored.sort(key=lambda x: x[0], reverse=True)
    return [doc for _, doc in scored[:k]]

def _tokenize(text: str):
    out = []
    for size in (4, 3, 2):
        for i in range(len(text) - size + 1):
            out.append(text[i:i + size])
    return out

def _real_search_by_text(query: str, k: int = 3):
    vectorstore = _get_vectorstore()
    results = vectorstore.similarity_search(query, k=k)

    regulations = []
    for doc in results:
        content = doc.page_content
        regulations.append({
            "title": doc.metadata.get("title", doc.metadata.get("source", "관련 규정")),
            "source": doc.metadata.get("source", "지식베이스"),
            "content": content[:150] + ("..." if len(content) > 150 else ""),
        })
    return regulations

def search_by_text(query: str, k: int = 3):
    if not USE_REAL_AI:
        return _normalize(_mock_search_by_text(query, k))

    try:
        return _normalize(_real_search_by_text(query, k))
    except Exception as e:
        print(f"❌ [RAG] 문장 검색 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [RAG] 가짜 검색으로 대체합니다")
        return _normalize(_mock_search_by_text(query, k))

def search_regulations(detections: list, analysis: dict):
    if not USE_REAL_AI:
        return _normalize(_mock_search(detections, analysis))

    try:
        return _normalize(_real_search(detections, analysis))
    except Exception as e:
        print(f"❌ [RAG] 검색 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [RAG] 가짜 규정으로 대체합니다 (FALLBACK_ON_ERROR=True)")
        return _normalize(_mock_search(detections, analysis))
