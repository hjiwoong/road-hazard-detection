# ORM 모델 정의 (데이터를 데이터베이스: 테이블과 연결할 수 있는 형태)
# ORM 모델 = 파이썬 클래스로 DB 테이블을 표현
# 이 파일의 클래스 1개 = MySQL 테이블 1개
# 클래스 속성 1개 = 테이블 컬럼 1개
from datetime import datetime

from sqlalchemy import (
    Integer, String, Boolean,
    ForeignKey, DateTime, Numeric, func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
# Mapped    : 이 속성이 ORM에 의해 관리되는 컬럼임을 나타내는 타임 힌트
# mapped_column: 파이썬 클래스의 속성을 데이터베이스 칼럼으로 연결하는 함수
from database.orm import Base # ORM 부모 클래스

class Hazard(Base): #SQLAlchemy가 테이블로 인식
    __tablename__ = "hazards"

    id: Mapped[int] = mapped_column(
        Integer,
        primary_key=True,   # 기본키: 각 행을 고유하게 식별
        autoincrement=True, # INSERT 시 자동으로 1씩 증가
    )
    type: Mapped[str] = mapped_column( # 포트홀, 균열, 맨홀, 낙하물, 결빙
        String(50), # VARCHAR(50): 최대 50자 문자열
        nullable=False, # NOT NULL: 반드시 값이 있어야 함
    )
    severity: Mapped[int] = mapped_column( # 심각도 1~5
        Integer,
        nullable=False,
    )
    confidence: Mapped[float] = mapped_column( #AI 신뢰도 0.00~1.00
        Numeric(4, 2), # DECIMAL(4,2): 소수점 2자리
        nullable=False,
        default=0.0, # 직접 신고는 1.0 (사랑이 직접 봄), AI 감지는 0.92 등
    )
    latitude: Mapped[float | None] = mapped_column( # 위도
        Numeric(10, 7), # DECIMAL(10,7): 소수점 7자리 - 위도
        nullable=True, # 위치 없이도 신고 가능
    )
    longitude: Mapped[float | None] = mapped_column( # 경도
        Numeric(10, 7), # 예) 127.0688000
        nullable=True,
    )
    memo: Mapped[str | None] = mapped_column( # 사용자 메모 또는 AI 분석 요약
        String(255),
        nullable=True,
    )
    status: Mapped[str] = mapped_column( # 접수, 처리중, 완료
        String(20),
        nullable=False,
        default="접수",
        index=True, # INDEX 생성: 상태별 통계 조회 속도 향상
    )
    reported: Mapped[bool] = mapped_column( # 직접 신고는 처음부터 True, AI 감지는 False로 저장
        Boolean,
        nullable=False,
        default=False,
    )
    user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id"), # 외래키: users 테이블의 id 참조
        nullable=True, # 비로그인 신고 허용
        index=True, # '내 신고 내역' 조회 속도 향상
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime,
        server_default=func.now(), # INSERT 시 MySQL 서버의 NOW() 자동 실행
        nullable=False,
        index=True, # '오늘 신고 수' 집계 속도 향상
    )

    # ORM 관계 설정 (Relationship)
    # SQL JOIN 없이 관련 객체에 파이썬 속성으로 접근할 수 있게 해준다
    #   hazard.user - 신고한 회원 객체 (비로그인 신고면 None)
    #   hazard.user.email - 신고자 이메일
    user: Mapped["User | None"] = relationship(
        back_populates="hazards", # User.hazards와 양방향 연결, Hazard 모델에서 hazard.user로 신고자를 조회
        # 반대로 User 모델에서도 user.hazards 형태로 해당 사용자가 신고한 모든 위험 요소 목록(List)를 조회
    )

class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)

    email: Mapped[str] = mapped_column(
        String(255),
        unique=True, # UNIQUE: 같은 이메일로 중복 가입 불가
        index=True, # INDEX 생성: 이메일로 조회할 때 속도 향상
        nullable=False,
    )
    hashed_password: Mapped[str | None] = mapped_column( # 구글 로그인 사용자는 비밀번호가 없기 때문 None
        String(255),
        nullable=True,
    )
    name: Mapped[str] = mapped_column(
        String(50),
        nullable=False,
    )
    role: Mapped[str] = mapped_column(
        String(10),
        nullable=False,
        default="user", # user: 일반 사용자 / admin: 관리자
    )
    provider: Mapped[str] = mapped_column( # 가입 방식 - email 또는 google
        String(20),
        nullable=False,
        default="email",
    )
    firebase_uid: Mapped[str | None] = mapped_column( # Firebase가 매긴 고유 식별자 (구글 로그인 전용)
        String(128),
        nullable=True,
        unique=True,
    )
    photo_url: Mapped[str | None] = mapped_column( # 프로필 사진 파일명 (uploads/profiles/ 안의 파일)
        String(255), # 전체 URL이 아닌 파일명만 저장 → 서버 주소가 바뀌어도 유효
        nullable=True,
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime,
        server_default=func.now(),
        nullable=False,
    )

    # ORM 관계: user.hazards → 이 회원이 신고한 위험 목록
    hazards: Mapped[list["Hazard"]] = relationship(
        back_populates="user", # Hazard.user와 양방향 연결
    )
