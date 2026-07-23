# ============================================================
# 外卖订单管理系统 - Flask Web 应用 (模块化版本)
# 角色: 顾客(user) / 商家(merchant) / 骑手(rider) / 管理员(admin)
# 核心链路: 用户下单 → 商家接单 → 骑手配送 → 用户确认收货
# ============================================================

from flask import Flask
from config import SECRET_KEY, DEBUG, DB_CONFIG

app = Flask(__name__)
app.secret_key = SECRET_KEY
app.config['DB_CONFIG'] = DB_CONFIG


# ---------- 模板过滤器 ----------
@app.template_filter('format_number')
def format_number(value):
    if value is None:
        return '0'
    return f'{int(value):,}'


# ---------- 注册路由（按角色分模块）----------
from backend.routes.auth_routes import register as register_auth
from backend.routes.user_routes import register as register_user
from backend.routes.merchant_routes import register as register_merchant
from backend.routes.rider_routes import register as register_rider
from backend.routes.admin_routes import register as register_admin
register_auth(app)
register_user(app)
register_merchant(app)
register_rider(app)
register_admin(app)


# ---------- 启动 ----------
if __name__ == '__main__':
    print("=" * 50)
    print("  外卖订单管理系统 — 多角色管理平台 (模块化)")
    print("  启动地址: http://127.0.0.1:5000")
    print("=" * 50)

    from backend.db import get_db
    try:
        conn = get_db()
        conn.ping()
        conn.close()
        print("[OK] 数据库连接成功!")
    except Exception as e:
        print(f"[FAIL] 数据库连接失败: {e}")

    print("=" * 50)
    app.run(debug=DEBUG, host='127.0.0.1', port=5000)
