# 데이터베이스 연결 설정
from sqlalchemy import create_engine # 엔진(engine): 데이터베이스와의 실제 연결을 관리하는 객체
from sqlalchemy.orm import sessionmaker
from dotenv import load_dotenv
import os

load_dotenv() # .env 파일 로드, os.getenv()로 값을 읽을 수 있게 된다

DATABASE_URL = (
    f"mysql+pymysql://"
    f"{os.getenv('DB_USER')}:{os.getenv('DB_PASSWORD')}"
    f"@{os.getenv('DB_HOST')}:{os.getenv('DB_PORT', '3306')}"
    f"/{os.getenv('DB_NAME')}?charset=utf8mb4"
)

engine = create_engine(DATABASE_URL, echo=False, pool_pre_ping=True) # echo=True: 실행되는 SQL 쿼리가 터미널 로그로 출력됨

# 세션을 찍어내는 틀
SessionFactory = sessionmaker(
    autocommit=False, # 개발자가 commit()을 호출해야 DB 변경사항이 확정됨
    autoflush=False, # 개발자가 flush()를 호출해야 쿼리가 실행됨
    bind=engine, # 이 세션이 사용할 데이터베이스 엔진 지정
    # expire_on_commit=True 기본값 : commit() 후 객체를 다시 읽을 때(session.refresh()) DB에서 최신값을 가져온다
    # false는 회원가입 응답에서 created_at이 None으로 나오는 원인
)

# 세션 생성 함수, 요청이 들어올 때마다 새로운 데이터베이스 세션을 생성
def get_session():
    with SessionFactory() as session: # API 처리가 끝나면 자동으로 세션을 정리 (with 문이 처리)
        yield session
