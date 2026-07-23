# ============================================================
# 管理员路由模块 — admin 角色专属
# 四大功能: 仪表盘 | 订单管理 | 用户管理 | 数据库浏览器
# ============================================================
#
# Pylance 说明: 本文件所有函数通过 @app.route() 装饰器注册给 Flask,
# Flask 在收到 HTTP 请求时从内部 url_map 字典取出函数执行。
# Pylance 是静态分析工具, 看不到这种运行时调用方式, 因此报告
# "未存取" 警告。下面这行关闭该误报:
# pyright: reportUnusedFunction=false

from flask import render_template, request, jsonify, flash, session, redirect, url_for
from backend.db import query, query_one, execute, update_monthly_sales
from backend.auth import login_required, role_required
from backend.password import hash_password
from config import DB_CONFIG


def register(app):  # app: Flask应用实例, 用于注册路由

    # ========================================================
    # 一、仪表盘 — 系统全局数据快照
    # ========================================================

    @app.route('/admin')
    @login_required
    @role_required('admin')
    def admin_dashboard() -> str:
        """管理员仪表盘 — 统计卡片(各表行数/DB大小/今日订单) + Chart.js 图表(角色分布/订单状态/7天趋势)"""
        stats = {}  # stats: 统计字典, key为表名/db_size/today_orders/today_amount
        for t in ['user', 'merchant', 'rider', 'product', 'order_info']:  # t: 遍历各表名
            r = query_one(f"SELECT COUNT(*) as cnt FROM {t}")  # r: 单行查询结果 {'cnt': N}
            stats[t] = r['cnt'] if r else 0
        role_dist = query("SELECT role, COUNT(*) as cnt FROM user GROUP BY role ORDER BY cnt DESC")  # role_dist: 角色分布列表 [{role, cnt}]
        order_status = query("SELECT status, COUNT(*) as cnt FROM order_info GROUP BY status")  # order_status: 订单状态分布 [{status, cnt}]

        today_stats = query_one("""
            SELECT COUNT(*) as orders,
                   COALESCE(SUM(total_amount), 0) as total_amount
            FROM order_info
            WHERE DATE(created_at) = CURDATE() AND status NOT IN ('cancelled')
        """)  # today_stats: 今日订单统计 {orders: 订单数, total_amount: 总金额}
        stats['today_orders'] = today_stats['orders'] if today_stats else 0  # today_orders: 今日订单数
        stats['today_amount'] = float(today_stats['total_amount']) if today_stats else 0  # today_amount: 今日交易额

        trend_raw = query("""
            SELECT d.dt as dt, COALESCE(t.cnt, 0) as cnt
            FROM (
                SELECT CURDATE() as dt 
                UNION ALL SELECT DATE_SUB(CURDATE(), INTERVAL 1 DAY) UNION ALL
                SELECT DATE_SUB(CURDATE(), INTERVAL 2 DAY) 
                UNION ALL SELECT DATE_SUB(CURDATE(), INTERVAL 3 DAY) 
                UNION ALL SELECT DATE_SUB(CURDATE(), INTERVAL 4 DAY)
                UNION ALL SELECT DATE_SUB(CURDATE(), INTERVAL 5 DAY)
                UNION ALL SELECT DATE_SUB(CURDATE(), INTERVAL 6 DAY)
            ) d
            LEFT JOIN (
                SELECT DATE(created_at) as od, COUNT(*) as cnt FROM order_info
                WHERE created_at >= DATE_SUB(CURDATE(), INTERVAL 6 DAY) GROUP BY DATE(created_at)
            ) t ON d.dt = t.od
            ORDER BY d.dt
        """)
        order_trend = []  # order_trend: 7天订单趋势 [{dt: 'MM-DD', cnt: 订单数}]
        for row in (trend_raw or []):  # row: 单天数据 {dt, cnt}
            if hasattr(row['dt'], 'strftime'):
                order_trend.append({'dt': row['dt'].strftime('%m-%d'), 'cnt': row['cnt']})
            else:
                order_trend.append({'dt': str(row['dt'])[-5:], 'cnt': row['cnt']})

        tables = query("""
            SELECT TABLE_NAME as name, TABLE_COMMENT as comment, TABLE_ROWS as row_count,
                   ROUND((DATA_LENGTH+INDEX_LENGTH)/1024,2) as size_kb,
                   ENGINE as engine
            FROM information_schema.TABLES
            WHERE TABLE_SCHEMA=%s AND TABLE_TYPE='BASE TABLE'
            ORDER BY TABLE_NAME
        """, (DB_CONFIG['database'],))

        table_count = len(tables)  # table_count: 数据表总数

        recent_orders = query("""
            SELECT o.order_id, o.order_no, o.status, o.total_amount, o.actual_amount,
                   u.nickname, m.merchant_name, o.created_at
            FROM order_info o
            JOIN user u ON o.user_id = u.user_id
            JOIN merchant m ON o.merchant_id = m.merchant_id
            ORDER BY o.created_at DESC LIMIT 5
        """)

        return render_template('admin_dashboard.html', title='仪表盘', active='dashboard',
                               stats=stats, tables=tables, recent_orders=recent_orders,
                               role_dist=role_dist, order_status=order_status, order_trend=order_trend,
                               table_count=table_count)

    # ========================================================
    # 二、数据库浏览器 — 零代码浏览所有表/视图/存储过程/触发器
    # ========================================================

    # --- 2.1 数据表卡片列表 ---
    @app.route('/admin/tables')
    @login_required
    @role_required('admin')
    def admin_tables() -> str:
        """数据库表列表 — 通过 information_schema.TABLES 读取所有基础表(表名/注释/行数/引擎/大小)"""
        tables = query("""
            SELECT TABLE_NAME as name, TABLE_COMMENT as comment, TABLE_ROWS as row_count,
                   TABLE_TYPE as ttype, ENGINE as engine,
                   ROUND((DATA_LENGTH+INDEX_LENGTH)/1024,2) as data_size_kb
            FROM information_schema.TABLES
            WHERE TABLE_SCHEMA=%s AND TABLE_TYPE='BASE TABLE'
            ORDER BY TABLE_NAME
        """, (DB_CONFIG['database'],))
        return render_template('tables.html', title='数据表', active='tables', tables=tables)

    # --- 2.2 单张表详情页 — 结构/索引/外键/DDL/数据分页 ---
    @app.route('/admin/table/<table_name>')
    @login_required
    @role_required('admin')
    def admin_table_detail(table_name: str) -> str:  # table_name: URL路径中的表名, 来自 /admin/table/<table_name>
        """单表详情页 — 读 information_schema 获取列/索引/外键/DDL, 分页浏览表数据, 支持文本搜索"""
        page = request.args.get('page', 1, type=int)  # page: 当前页码, 默认1
        per_page = request.args.get('per_page', 20, type=int)  # per_page: 每页行数, 默认20

        columns = query("""SELECT COLUMN_NAME as name, COLUMN_TYPE as type, IS_NULLABLE as nullable,
                                  COLUMN_DEFAULT as default_value, COLUMN_COMMENT as comment, EXTRA as extra,
                                  ORDINAL_POSITION as position
                           FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s
                           ORDER BY ORDINAL_POSITION""",
                        (DB_CONFIG['database'], table_name))  # columns: 表列信息列表 [{name, type, nullable, default_value, comment, extra, position}]

        indexes = query("""
            SELECT INDEX_NAME as name, GROUP_CONCAT(COLUMN_NAME ORDER BY SEQ_IN_INDEX) as columns,
                   INDEX_TYPE as type, NON_UNIQUE as non_unique
            FROM information_schema.STATISTICS
            WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s
            GROUP BY INDEX_NAME, INDEX_TYPE, NON_UNIQUE
        """, (DB_CONFIG['database'], table_name))  # indexes: 表索引列表 [{name, columns, type, non_unique}]

        fkeys = query("""
            SELECT CONSTRAINT_NAME as name, COLUMN_NAME as column_name,
                   REFERENCED_TABLE_NAME as ref_table, REFERENCED_COLUMN_NAME as ref_column
            FROM information_schema.KEY_COLUMN_USAGE
            WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s AND REFERENCED_TABLE_NAME IS NOT NULL
        """, (DB_CONFIG['database'], table_name))  # fkeys: 外键列表 [{name, column_name, ref_table, ref_column}]

        ddl_rows = query(f"SHOW CREATE TABLE `{table_name}`")  # ddl_rows: DDL建表语句查询结果
        create_sql = ddl_rows[0]['Create Table'] if ddl_rows else ''  # create_sql: 完整的CREATE TABLE SQL

        cnt = query_one(f"SELECT COUNT(*) as cnt FROM `{table_name}`")  # cnt: 表总行数查询结果
        total_rows = cnt['cnt'] if cnt else 0  # total_rows: 表总行数

        pk_info = query("""
            SELECT COLUMN_NAME as name FROM information_schema.KEY_COLUMN_USAGE
            WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s AND CONSTRAINT_NAME='PRIMARY'
            ORDER BY ORDINAL_POSITION LIMIT 1
        """, (DB_CONFIG['database'], table_name))  # pk_info: 主键列信息
        pk_col = pk_info[0]['name'] if pk_info else (columns[0]['name'] if columns else '1')  # pk_col: 主键列名, 用于排序

        offset = (page - 1) * per_page  # offset: SQL查询偏移量
        order_clause = f"ORDER BY `{pk_col}`"  # order_clause: 按主键排序的SQL子句
        rows = query(f"SELECT * FROM `{table_name}` {order_clause} LIMIT %s OFFSET %s", (per_page, offset))

        total_pages = max(1, (total_rows + per_page - 1) // per_page)  # total_pages: 总页数, 至少1页

        return render_template('table_detail.html', title=f'表: {table_name}', active='tables',
                               table_name=table_name, columns=columns, rows=rows or [],
                               page=page, per_page=per_page, total_rows=total_rows,
                               total_pages=total_pages,
                               indexes=indexes, fkeys=fkeys, create_sql=create_sql)

    # ========================================================
    # 三、订单管理 — 全局视角查看/干预所有订单
    # ========================================================

    # --- 3.1 订单列表 — 全表查询 + 状态筛选 + 模糊搜索 ---
    @app.route('/admin/orders')
    @login_required
    @role_required('admin')
    def admin_orders() -> str:
        """订单列表 — 4表JOIN全量查询, 支持 status 筛选 + 订单号/用户名/商家名模糊搜索, 上限200条"""
        status_filter = request.args.get('status', '')  # status_filter: 订单状态筛选条件(空=全部)
        search = request.args.get('search', '')  # search: 模糊搜索关键词(订单号/用户名/商家名)

        sql = """SELECT o.*, u.nickname, m.merchant_name,
                   COALESCE(r.real_name, '待分配') as rider_name
                 FROM order_info o
                 JOIN user u ON o.user_id = u.user_id
                 JOIN merchant m ON o.merchant_id = m.merchant_id
                 LEFT JOIN rider r ON o.rider_id = r.rider_id
                 WHERE 1=1"""  # sql: 动态构建的基础查询SQL
        params = []  # params: SQL参数列表, 用于参数化查询防止注入

        if status_filter:
            sql += " AND o.status = %s"
            params.append(status_filter)

        if search:
            sql += " AND (o.order_no LIKE %s OR u.nickname LIKE %s OR m.merchant_name LIKE %s)"
            like = f'%{search}%'  # like: 模糊搜索匹配模式
            params.extend([like, like, like])

        sql += " ORDER BY o.created_at DESC LIMIT 200"
        orders = query(sql, tuple(params))  # orders: 订单列表(最多200条)

        status_counts = query("""
            SELECT status, COUNT(*) as cnt FROM order_info GROUP BY status
        """)  # status_counts: 各状态订单数量统计 [{status, cnt}]

        return render_template('admin_orders.html', title='订单管理', active='orders',
                               orders=orders, status_filter=status_filter,
                               search=search, status_counts=status_counts)

    # --- 3.2 订单详情 — 完整信息 + 商品明细 + 状态流转时间线 ---
    @app.route('/admin/order/<int:order_id>')
    @login_required
    @role_required('admin')
    def admin_order_detail(order_id: int) -> str:  # order_id: URL路径中的订单ID, 来自 /admin/order/<int:order_id>
        """订单详情 — 5表JOIN获取完整信息 + order_item 商品明细 + order_status_log 状态流转时间线"""
        order = query_one("""
            SELECT o.*, u.nickname, u.phone as user_phone,
                   m.merchant_name, m.phone as merchant_phone,
                   COALESCE(r.real_name, '待分配') as rider_name,
                   COALESCE(r.phone, '') as rider_phone
            FROM order_info o
            JOIN user u ON o.user_id = u.user_id
            JOIN merchant m ON o.merchant_id = m.merchant_id
            LEFT JOIN rider r ON o.rider_id = r.rider_id
            WHERE o.order_id = %s
        """, (order_id,))

        if not order:  # order: 订单完整信息(5表JOIN)
            flash('订单不存在', 'danger')
            return redirect(url_for('admin_orders'))

        items = query("SELECT * FROM order_item WHERE order_id = %s", (order_id,))  # items: 订单商品明细列表
        status_logs = query("SELECT * FROM order_status_log WHERE order_id = %s ORDER BY created_at", (order_id,))  # status_logs: 订单状态流转时间线
        return render_template('admin_order_detail.html', title='订单详情',
                               active='orders', order=order, items=items,
                               status_logs=status_logs)

    # --- 3.3 强制取消订单 API — 校验状态 → 回滚库存 → 写审计日志 ---
    @app.route('/api/admin/order/cancel', methods=['POST'])
    @login_required
    @role_required('admin')
    def api_admin_order_cancel() -> tuple:
        """强制取消任意订单 —
        校验状态(非completed/cancelled) → 遍历order_item回滚stock/sales_count/monthly_sales → 更新订单status → 写审计日志"""
        data = request.get_json()  # data: 前端POST的JSON请求体
        order_id = data.get('order_id')  # order_id: 要取消的订单ID
        reason = data.get('reason', '管理员取消')  # reason: 取消原因, 默认"管理员取消"

        order = query_one("SELECT * FROM order_info WHERE order_id = %s", (order_id,))  # order: 订单当前信息
        if not order:
            return jsonify({'success': False, 'msg': '订单不存在'})
        if order['status'] in ('completed', 'cancelled'):
            return jsonify({'success': False, 'msg': '订单已完成或已取消'})

        items = query("SELECT product_id, quantity FROM order_item WHERE order_id = %s", (order_id,))  # items: 订单商品明细 [{product_id, quantity}]
        for item in items:  # item: 单个商品 {product_id: 商品ID, quantity: 数量}
            execute("UPDATE product SET stock = stock + %s, sales_count = sales_count - %s WHERE product_id = %s",
                    (item['quantity'], item['quantity'], item['product_id']))
            update_monthly_sales(item['product_id'], order['merchant_id'], -item['quantity'])

        from_status = order['status']  # from_status: 取消前的订单状态, 用于写状态日志
        execute("UPDATE order_info SET status = 'cancelled', cancel_reason = %s WHERE order_id = %s",
                (reason, order_id))
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, %s, 'cancelled', %s, 'admin', %s)""",
                (order_id, from_status, session['user_id'], reason))

        return jsonify({'success': True, 'msg': '订单已取消'})

    # ========================================================
    # 四、用户管理 — 管理员视角的用户 CRUD（增删改查重置密码）
    # ========================================================

    # ── 4.1 用户列表页 ──
    @app.route('/admin/users')
    @login_required
    @role_required('admin')
    def admin_users() -> str:
        """用户列表 — user + merchant + rider 三表 LEFT JOIN, 支持 role/status 筛选 + 模糊搜索, 含各角色/状态人数统计"""
        role_filter = request.args.get('role', '')  # role_filter: 角色筛选条件(空=全部角色)
        status_filter = request.args.get('status', '')  # status_filter: 状态筛选条件(空=全部, 1=启用, 0=禁用)
        search = request.args.get('search', '')  # search: 模糊搜索关键词(用户名/昵称/手机号)

        sql = """SELECT u.user_id, u.username, u.nickname, u.phone, u.role, u.status, u.created_at,
                        m.merchant_id, r.rider_id
                 FROM user u
                 LEFT JOIN merchant m ON u.user_id = m.user_id
                 LEFT JOIN rider r ON u.user_id = r.user_id
                 WHERE 1=1"""  # sql: 动态构建的用户查询SQL(3表LEFT JOIN)
        params = []  # params: SQL参数列表, 用于参数化查询防止注入

        if role_filter:
            sql += " AND u.role = %s"
            params.append(role_filter)
        if status_filter:
            sql += " AND u.status = %s"
            params.append(int(status_filter))
        if search:
            sql += " AND (u.username LIKE %s OR u.nickname LIKE %s OR u.phone LIKE %s)"
            like = f'%{search}%'  # like: 模糊搜索匹配模式
            params.extend([like, like, like])

        sql += " ORDER BY u.user_id DESC LIMIT 200"
        users = query(sql, tuple(params) if params else None)  # users: 用户列表(最多200条)

        # 各角色人数统计
        role_counts = query("SELECT role, COUNT(*) as cnt FROM user GROUP BY role")  # role_counts: 各角色人数 [{role, cnt}]
        status_counts = query("SELECT status, COUNT(*) as cnt FROM user GROUP BY status")  # status_counts: 各状态人数 [{status, cnt}]

        return render_template('admin_users.html', title='用户管理', active='users',
                               users=users, role_filter=role_filter,
                               status_filter=status_filter, search=search,
                               role_counts=role_counts, status_counts=status_counts)

    # ── 4.2 新增用户 API — 校验 → INSERT user → 同步创建 merchant/rider 关联记录 ──
    @app.route('/api/admin/user/add', methods=['POST'])
    @login_required
    @role_required('admin')
    def api_admin_user_add() -> tuple:
        """新增用户 — 校验(非空/角色合法/密码长度/用户名唯一) → INSERT user(密码hash) → role=merchant/rider时自动创建关联记录"""
        data = request.get_json()  # data: 前端POST的JSON请求体
        username = data.get('username', '').strip()  # username: 用户名(必填, 唯一)
        password = data.get('password', '').strip()  # password: 密码(必填, 至少4位)
        nickname = data.get('nickname', '').strip()  # nickname: 昵称(必填)
        phone = data.get('phone', '').strip()  # phone: 手机号(可选)
        role = data.get('role', 'user')  # role: 角色类型, 默认user; 可选: admin/user/merchant/rider
        status = data.get('status', 1)  # status: 账户状态, 默认1启用; 0=禁用

        if not username or not password or not nickname:
            return jsonify({'success': False, 'msg': '用户名、密码和昵称不能为空'})
        if role not in ('admin', 'user', 'merchant', 'rider'):
            return jsonify({'success': False, 'msg': '无效的角色类型'})
        if len(password) < 4:
            return jsonify({'success': False, 'msg': '密码长度至少4位'})

        existing = query_one("SELECT 1 FROM user WHERE username = %s", (username,))  # existing: 检查用户名是否已存在
        if existing:
            return jsonify({'success': False, 'msg': '用户名已存在'})

        try:
            _, uid = execute(  # uid: INSERT返回的自增主键user_id
                "INSERT INTO user (username, password_hash, nickname, phone, role, status) VALUES (%s,%s,%s,%s,%s,%s)",
                (username, hash_password(password), nickname, phone, role, status)
            )
            if role == 'merchant':
                execute("INSERT INTO merchant (user_id, merchant_name, phone) VALUES (%s,%s,%s)",
                        (uid, nickname + '的店铺', phone))
            elif role == 'rider':
                execute("INSERT INTO rider (user_id, real_name, phone) VALUES (%s,%s,%s)",
                        (uid, nickname, phone))

            return jsonify({'success': True, 'msg': f'用户 {username} 已创建'})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'创建失败: {str(e)}'})

    # ── 4.3 编辑用户 API — 部分字段更新 + 角色变更时自动同步关联表 ──
    @app.route('/api/admin/user/edit', methods=['POST'])
    @login_required
    @role_required('admin')
    def api_admin_user_edit() -> tuple:
        """编辑用户 — 部分字段更新(nickname/phone/role/status), 角色变更时自动同步 merchant/rider 关联表, 禁止修改自己的角色/禁用自己"""
        data = request.get_json()  # data: 前端POST的JSON请求体
        user_id = data.get('user_id')  # user_id: 要编辑的用户ID(必填)
        nickname = data.get('nickname', '').strip()  # nickname: 新昵称(可选)
        phone = data.get('phone')  # phone: 新手机号(可选, None表示不修改)
        role = data.get('role')  # role: 新角色(可选, None表示不修改)
        status = data.get('status')  # status: 新状态(可选, None表示不修改, 0=禁用, 1=启用)

        if not user_id:
            return jsonify({'success': False, 'msg': '缺少用户ID'})

        user = query_one("SELECT * FROM user WHERE user_id = %s", (user_id,))  # user: 用户当前完整信息
        if not user:
            return jsonify({'success': False, 'msg': '用户不存在'})

        # 防止修改自己的角色/状态导致权限异常
        if int(user_id) == session.get('user_id') and role and role != user['role']:
            return jsonify({'success': False, 'msg': '不能修改自己的角色'})
        if int(user_id) == session.get('user_id') and status is not None and int(status) == 0:
            return jsonify({'success': False, 'msg': '不能禁用自己的账户'})

        try:
            if nickname:
                execute("UPDATE user SET nickname = %s WHERE user_id = %s", (nickname, user_id))
            if phone is not None:
                # 允许清空手机号，也允许更新手机号
                execute("UPDATE user SET phone = %s WHERE user_id = %s", (phone.strip() if phone else '', user_id))
            if role and role in ('admin', 'user', 'merchant', 'rider'):
                # 角色变更同步处理关联表
                old_role = user['role']  # old_role: 用户当前角色
                if role != old_role:
                    execute("UPDATE user SET role = %s WHERE user_id = %s", (role, user_id))
                    # 如果从非商家变为商家，创建 merchant 记录
                    if role == 'merchant':
                        m = query_one("SELECT merchant_id FROM merchant WHERE user_id = %s", (user_id,))  # m: 检查是否已有merchant记录
                        if not m:
                            execute("INSERT INTO merchant (user_id, merchant_name, phone) VALUES (%s,%s,%s)",
                                    (user_id, nickname or user['nickname'], (phone or user['phone'] or '').strip()))
                    # 如果从非骑手变为骑手，创建 rider 记录
                    if role == 'rider':
                        r = query_one("SELECT rider_id FROM rider WHERE user_id = %s", (user_id,))  # r: 检查是否已有rider记录
                        if not r:
                            execute("INSERT INTO rider (user_id, real_name, phone) VALUES (%s,%s,%s)",
                                    (user_id, nickname or user['nickname'], (phone or user['phone'] or '').strip()))
            if status is not None:
                execute("UPDATE user SET status = %s WHERE user_id = %s", (int(status), user_id))

            return jsonify({'success': True, 'msg': '用户信息已更新'})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'更新失败: {str(e)}'})

    # ── 4.4 删除用户 API — 软删除(status=0) 或 硬删除(级联DELETE全部关联数据) ──
    @app.route('/api/admin/user/delete', methods=['POST'])
    @login_required
    @role_required('admin')
    def api_admin_user_delete() -> tuple:
        """删除用户 — 软删除(status=0禁用) / 硬删除(9表级联DELETE), 禁止删除自己"""
        data = request.get_json()  # data: 前端POST的JSON请求体
        user_id = data.get('user_id')  # user_id: 要删除的用户ID(必填)
        hard = data.get('hard', False)  # hard: 是否硬删除(True=物理删除所有关联数据, False=软禁用)

        if not user_id:
            return jsonify({'success': False, 'msg': '缺少用户ID'})

        if int(user_id) == session.get('user_id'):
            return jsonify({'success': False, 'msg': '不能删除自己的账户'})

        user = query_one("SELECT * FROM user WHERE user_id = %s", (user_id,))  # user: 待删除用户的完整信息
        if not user:
            return jsonify({'success': False, 'msg': '用户不存在'})

        try:
            if hard:
                # 硬删除：级联删除关联数据
                execute("DELETE FROM order_status_log WHERE operator_id = %s", (user_id,))
                execute("DELETE FROM user_address WHERE user_id = %s", (user_id,))
                execute("DELETE FROM order_item WHERE order_id IN (SELECT order_id FROM order_info WHERE user_id = %s)", (user_id,))
                execute("DELETE FROM order_status_log WHERE order_id IN (SELECT order_id FROM order_info WHERE user_id = %s)", (user_id,))
                execute("DELETE FROM order_info WHERE user_id = %s", (user_id,))
                execute("DELETE FROM product WHERE merchant_id IN (SELECT merchant_id FROM merchant WHERE user_id = %s)", (user_id,))
                execute("DELETE FROM merchant WHERE user_id = %s", (user_id,))
                execute("DELETE FROM rider WHERE user_id = %s", (user_id,))
                execute("DELETE FROM user WHERE user_id = %s", (user_id,))
                return jsonify({'success': True, 'msg': f'用户 {user["username"]} 已永久删除'})
            else:
                # 软删除：禁用账户
                execute("UPDATE user SET status = 0 WHERE user_id = %s", (user_id,))
                return jsonify({'success': True, 'msg': f'用户 {user["username"]} 已被禁用'})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'操作失败: {str(e)}'})

    # ── 4.5 重置密码 API — 调用 hash_password() 加密后覆盖旧密码 ──
    @app.route('/api/admin/user/reset-password', methods=['POST'])
    @login_required
    @role_required('admin')
    def api_admin_user_reset_password() -> tuple:
        """重置密码 — hash_password() 加密新密码后 UPDATE user.password_hash"""
        data = request.get_json()  # data: 前端POST的JSON请求体
        user_id = data.get('user_id')  # user_id: 要重置密码的用户ID(必填)
        new_password = data.get('password', '123456')  # new_password: 新密码, 默认123456

        if not user_id:
            return jsonify({'success': False, 'msg': '缺少用户ID'})

        try:
            execute("UPDATE user SET password_hash = %s WHERE user_id = %s",
                    (hash_password(new_password), user_id))
            return jsonify({'success': True, 'msg': '密码已重置'})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'重置失败: {str(e)}'})
