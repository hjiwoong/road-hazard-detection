# 비밀번호 해싱 & 검증 모듈

# 해싱(Hashing) vs 암호화(Encryption) 차이:
#   암호화: 키로 암호화 → 키로 복호화(양방향)
#   해싱 : 입력 → 해시값 (단방향, 복호화 불가)


from pwdlib import PasswordHash # FastAPI 최신 공식 문서도 pwdlib + argon2 알고리즘 권장

password_hasher = PasswordHash.recommended() # 해셔 인스턴스 생성, 라이브러리가 업데이트되면 더 안전한 알고리즘으로 자동 전환

# 평문 비밀번호를 argon2 해시값으로 변환
def hash_password(plain_password: str) -> str:
    return password_hasher.hash(plain_password) # 해시값만 DB에 저장

# 입력한 비밀번호가 DB에 저장된 해시값과 일치하는지 검증, 로그인 시 사용
def verify_password(plain_password: str, hashed_password: str) -> bool:
    return password_hasher.verify(plain_password, hashed_password) # True : 비밀번호 일치
