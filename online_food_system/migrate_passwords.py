# ============================================================
# 密码迁移脚本: 将 user 表中明文密码替换为 werkzeug scrypt 哈希
# 安全设计: 自动跳过已哈希的密码，可重复执行不会损坏数据
# 用法: python migrate_passwords.py
# ============================================================
import sys
import os
from dotenv import load_dotenv
load_dotenv()

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from backend.db import query, execute
from backend.password import hash_password

# werkzeug 哈希格式: scrypt:32768:8:1$salt$hash 或 pbkdf2:sha256:600000$salt$hash
HASH_METHODS = ('scrypt:', 'pbkdf2:', 'bcrypt:', 'sha256:', 'sha512:')


def is_already_hashed(pwd: str) -> bool:
    """判断密码是否已经被哈希过"""
    if not pwd:
        return False
    return pwd.startswith(HASH_METHODS)


def main():
    users = query("SELECT user_id, username, password_hash FROM user")
    total = len(users)
    to_migrate = [u for u in users if not is_already_hashed(u['password_hash'])]
    already = total - len(to_migrate)

    print("=" * 60)
    print(f"  密码迁移 — 明文 → scrypt 哈希")
    print(f"  总计: {total} 用户 | 需迁移: {len(to_migrate)} | 已哈希: {already}")
    print("=" * 60)

    if not to_migrate:
        print("\n所有密码已为哈希格式，无需迁移。")
        return

    print(f"\n以下 {len(to_migrate)} 个用户将被迁移:\n")
    for u in to_migrate:
        print(f"  ID:{u['user_id']:<5} {u['username']:<25} 明文: {u['password_hash'][:20]}...")

    # 安全确认
    print("\n" + "!" * 60)
    print("  即将把以上用户的明文密码替换为 scrypt 哈希值")
    print("  输入 yes 确认执行，其他任何输入将取消操作")
    print("!" * 60)

    confirm = input("> ").strip()
    if confirm != 'yes':
        print("已取消。")
        return

    print("\n开始迁移...")
    success, fail = 0, 0
    for u in to_migrate:
        try:
            hashed = hash_password(u['password_hash'])
            execute("UPDATE user SET password_hash = %s WHERE user_id = %s",
                    (hashed, u['user_id']))
            print(f"  [OK] ID:{u['user_id']} {u['username']}")
            success += 1
        except Exception as e:
            print(f"  [FAIL] ID:{u['user_id']} {u['username']}: {e}")
            fail += 1

    print(f"\n迁移完成: 成功 {success} / 失败 {fail}")

    # 验证
    remaining = query("SELECT COUNT(*) as cnt FROM user WHERE "
                      "password_hash NOT LIKE 'scrypt:%' AND "
                      "password_hash NOT LIKE 'pbkdf2:%' AND "
                      "password_hash NOT LIKE 'bcrypt:%'")
    cnt = remaining[0]['cnt'] if remaining else 0
    if cnt == 0:
        print("✓ 验证通过: 所有密码均已哈希化")
    else:
        print(f"⚠ 仍有 {cnt} 个未哈希的密码，请检查")


if __name__ == '__main__':
    main()
