
from sqlalchemy.orm import DeclarativeBase

# SQLAlchemy ORM 베이스 클래스 정의
class Base(DeclarativeBase): # 이 클래스를 상속받는 모든 클래스는 데이터베이스 테이블로 취급한다
    pass
