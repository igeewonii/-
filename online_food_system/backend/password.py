# 密码哈希工具 — 基于 werkzeug.security (scrypt)
from werkzeug.security import generate_password_hash, check_password_hash


def hash_password(password: str) -> str:
    """将明文密码转为 scrypt 哈希值（werkzeug 默认）"""
    return generate_password_hash(password)


def verify_password(stored_hash: str, password: str) -> bool:
    """验证明文密码是否与存储的哈希值匹配"""
    return check_password_hash(stored_hash, password)
