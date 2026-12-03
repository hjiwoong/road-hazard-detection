from enum import Enum

#처리 상태
class HazardStatus(str, Enum):
    RECEIVED = "접수"
    IN_PROGRESS = "처리중"
    DONE = "완료"

#위험 유형
class HazardType(str, Enum):
    POTHOLE = "포트홀"
    CRACK = "균열"
    MANHOLE = "맨홀"
    DEBRIS = "낙하물"
    ICE = "결빙"

class UserRole(str, Enum):
    USER = "user"
    ADMIN = "admin"

class AuthProvider(str, Enum):
    EMAIL = "email"
    GOOGLE = "google"