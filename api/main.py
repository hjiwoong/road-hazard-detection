# 도로 위험 감지 웹앱
import os
from contextlib import asynccontextmanager # 파이썬 비동기 컨텍스트 매니저
                                            # 애플리케이션 시작과 종료 시점에 실행할 코드를 정의
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles
from starlette.middleware.sessions import SessionMiddleware

# DB 엔진과 ORM Base 클래스
from database.db_connection import engine
from database.orm import Base

from models.models import Hazard, User

# 라우터 임포트
from routers.user   import router as user_router
from routers.hazard import router as hazard_router
from routers.detect import router as detect_router
from routers.admin  import router as admin_router
from routers.chat   import router as chat_router

@asynccontextmanager
async def lifespan(app: FastAPI):   # ← app: FastAPI 매개변수 필수!
    try:
        Base.metadata.create_all(bind=engine) #Base.metadata:Base를 상속받은 클래스들을 찾아서 DB테이블을 만드는
        print("✅ DB 테이블 자동 생성 완료") #create.all:기존에 없는 테이블만 만든다
    except Exception as e:
        print(f"⚠️ DB 초기화 실패(앱은 계속 실행): {e}")

    print("ℹ️  AI 모델은 딥러닝 수업 완료 후 여기서 로드")

    yield # yield를 기준으로 서버 시작/ 서버 종료 코드를 나눈다

    print("서버 종료")

# FastAPI 앱 생성
app = FastAPI(
    title      = "도로 위험 감지 API",
    description= "FastAPI + SQLAlchemy ORM + 딥러닝(YOLO/LLM/RAG/Agent)",
    version    = "1.0.0",
    lifespan   = lifespan,
)
# 라우터 등록, 관련 API들을 기능별 파일로 분리해서 관리

# 회원가입,로그인,구글 로그인,내정보
app.include_router(user_router)

# 위험 조회,신고,상태 변경
app.include_router(hazard_router)

# AI 감지 파이프라인
app.include_router(detect_router)

# 관리자 API
app.include_router(admin_router)

# AI 고객센터
app.include_router(chat_router)


# 미들웨어: 요청이 처리되기 전과 응답이 반환되기 전에 동작하는 계층, 모든 요청과 응답에 공통으로 적용되는 처리를 담당

# CORS 미들웨어: 브라우저가 다른 출처(포트) 서버에 요청하는 것을 허용
# 외부에서 서빙되는 HTML에서 FastAPI(8000)로 fetch 요청 시 브라우저가 차단 -> 이걸 풀어줌
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # 모든 출처 허용 (개발용, 배포 시 도메인 지정)
    allow_methods=["*"], # HTTP 메서드 (POST, Get, ...)
    allow_headers=["*"], # HTTP 헤더
)

app.add_middleware(
    SessionMiddleware,
    secret_key=os.getenv("SECRET_KEY", "road-hazard-session-secret"),
)

# 정적 파일 서빙, static/ 폴더의 HTML/CSS/JS 파일을 웹에서 접근 가능하게 제공
# static/admin.html -> http://127.0.0.1:8000/static/admin.html
app.mount("/static", StaticFiles(directory="static"), name="static")

# 기본 앤드포인트
@app.get("/", tags=["기본"])
def root():
    return {"message": "도로 위험 감지 API", "docs": "/docs"}

@app.get("/health", tags=["기본"])
def health():
    return {"status": "ok"}

@app.get("/admin", tags=["기본"]) # http://127.0.0.1:8000/admin 만 치면 로그인 화면으로 이동
def admin_page():
    return RedirectResponse(url="/static/admin_login.html")

if __name__ == "__main__": #직접 실행 시 uvicorn 서버 시작, python main.py 로 실행할 때만 동작
    import uvicorn
    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=True)
