# ============================================================
# 顾客（用户）路由模块
# 包含: 首页 / 商品浏览与搜索 / 下单 / 订单管理 / 收货地址管理
# ============================================================
import json       # 用于序列化收货地址快照（保存下单时的地址信息）
import time       # 用于生成订单编号中的时间戳
import random     # 用于生成订单编号中的随机数（避免并发冲突）
from flask import render_template, request, jsonify, session, flash, redirect, url_for
# ── 自定义工具模块 ──
from backend.db import query, query_one, execute, update_monthly_sales
#   query()             → 查询多条记录，返回列表
#   query_one()         → 查询单条记录，返回字典或 None
#   execute()           → 执行增删改 SQL，返回 (影响行数, 最后插入ID)
#   update_monthly_sales() → 更新商品和商家的月销量统计
from backend.auth import login_required  # 登录校验装饰器：未登录用户自动跳转登录页


def register(app):
    # ============================================================
    #  一、页面路由 —— 返回 HTML 页面
    # ============================================================

    # ── 用户首页（仪表盘） ──
    # 展示营业中的商家列表 + 顶级商品分类，按评分降序排列
    @app.route('/user')
    @login_required
    def user_dashboard():
        # 查询所有营业中(status=1)的商家，按评分降序排列
        merchants = query("SELECT * FROM merchant WHERE status = 1 ORDER BY rating DESC")
        # 查询所有启用的顶级分类（parent_id IS NULL 表示没有父分类，即一级分类），按排序字段排列
        categories = query("SELECT * FROM category WHERE parent_id IS NULL AND status = 1 ORDER BY sort_order")
        return render_template('user_dashboard.html', merchants=merchants, categories=categories)

    # ── 商品搜索与浏览页 ──
    # 支持按关键词(keyword)、分类(category_id)、商家(merchant_id)筛选商品
    # 同时加载用户的收货地址列表（用于快捷下单时选择地址）
    @app.route('/user/products')
    @login_required
    def user_products():
        # 从 URL 查询参数中获取筛选条件（GET 请求参数）
        keyword = request.args.get('keyword', '')           # 搜索关键词，默认为空
        category_id = request.args.get('category_id', type=int)  # 分类ID，自动转为整数
        merchant_id = request.args.get('merchant_id', type=int)  # 商家ID，自动转为整数

        # 动态拼接 SQL：基础查询（只查上架商品 + 营业中商家）
        sql = """SELECT p.*, m.merchant_name
                 FROM product p
                 JOIN merchant m ON p.merchant_id = m.merchant_id
                 WHERE p.status = 1 AND m.status = 1"""
        params = []

        # 按关键词模糊搜索商品名
        if keyword:
            sql += " AND p.product_name LIKE %s"
            params.append(f'%{keyword}%')
        # 按分类筛选：同时匹配当前分类及其所有子分类
        if category_id:
            sql += " AND (p.category_id = %s OR p.category_id IN (SELECT category_id FROM category WHERE parent_id = %s))"
            params.extend([category_id, category_id])
        # 按商家筛选
        if merchant_id:
            sql += " AND p.merchant_id = %s"
            params.append(merchant_id)

        sql += " ORDER BY p.sales_count DESC LIMIT 100"  # 按销量降序，限制最多返回 100 条
        # 如果没有筛选参数，直接执行 SQL（避免传递空元组）
        products = query(sql, tuple(params)) if params else query(sql)

        # 加载分类和商家数据（供页面筛选栏使用）
        categories = query("SELECT * FROM category WHERE parent_id IS NULL AND status = 1 ORDER BY sort_order")
        merchants = query("SELECT * FROM merchant WHERE status = 1 ORDER BY rating DESC")
        # 加载当前用户的收货地址列表，默认地址排在最前
        addresses = query("""SELECT address_id, receiver_name, phone,
                             CONCAT(province, city, district, detail_address) as full_address,
                             label, is_default
                             FROM user_address WHERE user_id = %s
                             ORDER BY is_default DESC, created_at DESC""",
                          (session['user_id'],))
        return render_template('user_products.html', products=products,
                               categories=categories, merchants=merchants,
                               addresses=addresses,
                               keyword=keyword, category_id=category_id, merchant_id=merchant_id)

    # ── 我的订单列表页 ──
    # 展示当前用户最近的 50 笔订单，含商家名和骑手名
    # 使用 LEFT JOIN 关联骑手表：未分配骑手时 rider_id 为 NULL，COALESCE 兜底显示"待分配"
    @app.route('/user/orders')
    @login_required
    def user_orders():
        orders = query("""
            SELECT o.*, m.merchant_name,
                   COALESCE(r.real_name, '待分配') as rider_name
            FROM order_info o
            JOIN merchant m ON o.merchant_id = m.merchant_id
            LEFT JOIN rider r ON o.rider_id = r.rider_id
            WHERE o.user_id = %s
            ORDER BY o.created_at DESC LIMIT 50
        """, (session['user_id'],))
        return render_template('user_orders.html', orders=orders)

    # ── 订单详情页 ──
    # 展示单个订单的完整信息（商家、骑手、商品明细、状态流转日志、评分）
    # 同时校验订单归属：只能查看自己的订单
    @app.route('/user/order/<int:order_id>')
    @login_required
    def user_order_detail(order_id):
        # 查询订单主信息，关联商家和骑手（LEFT JOIN：骑手可能未分配）
        order = query_one("""
            SELECT o.*, m.merchant_name, m.phone as merchant_phone,
                   COALESCE(r.real_name, '待分配') as rider_name,
                   COALESCE(r.phone, '') as rider_phone
            FROM order_info o
            JOIN merchant m ON o.merchant_id = m.merchant_id
            LEFT JOIN rider r ON o.rider_id = r.rider_id
            WHERE o.order_id = %s AND o.user_id = %s
        """, (order_id, session['user_id']))

        if not order:
            flash('订单不存在', 'danger')
            return redirect(url_for('user_orders'))

        # 查询订单中的商品明细
        items = query("SELECT * FROM order_item WHERE order_id = %s", (order_id,))
        # 查询订单状态变更日志（按时间顺序）
        status_logs = query("SELECT * FROM order_status_log WHERE order_id = %s ORDER BY created_at", (order_id,))
        # 查询评分记录（order_rating 表可能尚未创建，使用 try/except 容错）
        try:
            rating = query_one("SELECT * FROM order_rating WHERE order_id = %s", (order_id,))
        except Exception:
            rating = None
        return render_template('user_order_detail.html', order=order, items=items,
                               status_logs=status_logs, rating=rating)

    # ============================================================
    #  二、订单 API —— 前端 Ajax 调用，返回 JSON
    # ============================================================

    # ── 提交订单（下单 API） ──
    # 完整下单流程：
    #   1. 校验商品是否存在/上架/库存充足
    #   2. 计算金额（商品总价 + 配送费），校验是否达到起送价
    #   3. 校验收货地址归属
    #   4. 生成订单编号 + 地址快照
    #   5. 事务性写入：创建订单 → 写入商品明细 → 扣减库存 → 更新月售 → 记录状态日志
    @app.route('/api/order/place', methods=['POST'])
    @login_required
    def api_order_place():
        data = request.get_json()                              # 解析前端提交的 JSON 数据
        product_id = data.get('product_id')                    # 商品ID（必填）
        quantity = data.get('quantity', 1)                     # 购买数量，默认1
        address_id = data.get('address_id')                    # 收货地址ID（必填）
        remark = data.get('remark', '')                        # 用户备注（选填）

        # ── 基础参数校验 ──
        if not product_id or not address_id:
            return jsonify({'success': False, 'msg': '请选择商品和收货地址'})

        # ── 商品 & 商家信息校验 ──
        # 连表查询商品信息及其所属商家的配送费、起送价
        p = query_one("SELECT p.*, m.delivery_fee, m.min_order_amount "
                      "FROM product p JOIN merchant m ON p.merchant_id = m.merchant_id "
                      "WHERE p.product_id = %s", (product_id,))
        if not p or p['status'] != 1:
            return jsonify({'success': False, 'msg': '商品已下架'})
        if p['stock'] < quantity:
            return jsonify({'success': False, 'msg': f'库存不足(剩余{p["stock"]})'})

        # ── 金额计算 ──
        total_amount = p['price'] * quantity                   # 商品总价（不含配送费）
        delivery_fee = p['delivery_fee'] if p['delivery_fee'] else 2.00  # 配送费，未设置则默认2元
        actual_amount = total_amount + delivery_fee            # 实付金额 = 商品总价 + 配送费

        # 校验是否达到商家设定的最低起送价
        if total_amount < (p['min_order_amount'] or 0):
            return jsonify({'success': False, 'msg': f'未达到最低起送价¥{p["min_order_amount"]}'})

        # ── 校验收货地址归属 ──
        addr = query_one("SELECT * FROM user_address WHERE address_id = %s AND user_id = %s",
                         (address_id, session['user_id']))
        if not addr:
            return jsonify({'success': False, 'msg': '收货地址无效'})

        # ── 生成订单编号：时间戳(精确到秒) + 6位随机数，避免并发冲突 ──
        order_no = time.strftime('%Y%m%d%H%M%S') + str(random.randint(100000, 999999))
        # 地址快照：将下单时的地址信息序列化为 JSON 保存
        # 目的：后续用户修改地址不影响已生成订单的收货信息
        addr_json = json.dumps({
            'receiver_name': addr['receiver_name'], 'phone': addr['phone'],
            'province': addr['province'], 'city': addr['city'],
            'district': addr['district'], 'detail': addr['detail_address']
        }, ensure_ascii=False)

        try:
            # ① 创建订单主记录（状态为 pending：待付款/待接单）
            _, order_id = execute("""
                INSERT INTO order_info (order_no, user_id, merchant_id, address_snapshot,
                    total_amount, actual_amount, delivery_fee, status)
                VALUES (%s,%s,%s,%s,%s,%s,%s,'pending')
            """, (order_no, session['user_id'], p['merchant_id'], addr_json,
                  total_amount, actual_amount, delivery_fee))

            # ② 写入订单商品明细（记录下单时的商品名和价格，防止后续商品信息变更影响历史订单）
            execute("""INSERT INTO order_item (order_id, product_id, product_name, price, quantity, subtotal)
                       VALUES (%s,%s,%s,%s,%s,%s)""",
                    (order_id, product_id, p['product_name'], p['price'], quantity, total_amount))

            # ③ 扣减商品库存 + 增加销量（防止超卖）
            execute("UPDATE product SET stock = stock - %s, sales_count = sales_count + %s WHERE product_id = %s",
                    (quantity, quantity, product_id))

            # ④ 更新月售统计（商品月度销量 + 商家月度销量）
            update_monthly_sales(product_id, p['merchant_id'], quantity)

            # ⑤ 记录订单状态变更日志（from_status = NULL 表示订单创建）
            execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                       VALUES (%s, NULL, 'pending', %s, 'user', '用户提交订单')""",
                    (order_id, session['user_id']))

            return jsonify({'success': True, 'msg': '下单成功！', 'order_id': order_id, 'order_no': order_no})
        except Exception as e:
            # 任何步骤失败都返回错误（实际生产环境建议使用数据库事务保证原子性）
            return jsonify({'success': False, 'msg': f'下单失败: {str(e)}'})

    # ── 确认收货 API ──
    # 将订单状态从 delivering（配送中）变更为 completed（已完成）
    # 同时更新骑手完成单数统计，若骑手状态为 busy 则恢复为 online（可接新单）
    @app.route('/api/order/confirm', methods=['POST'])
    @login_required
    def api_order_confirm():
        data = request.get_json()
        order_id = data.get('order_id')
        # 校验订单存在且属于当前用户，且状态必须为"配送中"
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND user_id = %s",
                          (order_id, session['user_id']))
        if not order or order['status'] != 'delivering':
            return jsonify({'success': False, 'msg': '订单状态不正确'})

        # 更新订单状态为已完成，同时记录送达时间和完成时间
        execute("UPDATE order_info SET status = 'completed', delivered_at = NOW(), completed_at = NOW() WHERE order_id = %s",
                (order_id,))
        # 记录状态变更日志：delivering → completed
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'delivering', 'completed', %s, 'user', '用户确认收货')""",
                (order_id, session['user_id']))

        # 更新骑手统计：完成单数 +1；若骑手当前状态为 busy（配送中），恢复为 online（可接新单）
        if order['rider_id']:
            execute("UPDATE rider SET total_orders = total_orders + 1 WHERE rider_id = %s", (order['rider_id'],))
            execute("UPDATE rider SET status = 'online' WHERE rider_id = %s AND status = 'busy'", (order['rider_id'],))

        return jsonify({'success': True, 'msg': '已确认收货'})

    # ── 取消订单 API ──
    # 仅允许取消 pending（待接单）和 accepted（商家已接单）状态的订单
    # 取消后恢复商品库存、扣回销量、记录取消原因
    @app.route('/api/order/cancel', methods=['POST'])
    @login_required
    def api_order_cancel():
        data = request.get_json()
        order_id = data.get('order_id')
        reason = data.get('reason', '用户主动取消')             # 取消原因，默认"用户主动取消"

        # 校验订单存在且属于当前用户
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND user_id = %s",
                          (order_id, session['user_id']))
        if not order:
            return jsonify({'success': False, 'msg': '订单不存在'})
        # 只有 pending 和 accepted 状态的订单可以取消（配送中的订单不可取消）
        if order['status'] not in ('pending', 'accepted'):
            return jsonify({'success': False, 'msg': '当前状态无法取消'})

        # ── 恢复库存：遍历订单中的每件商品，将数量加回 product 表 ──
        items = query("SELECT product_id, quantity FROM order_item WHERE order_id = %s", (order_id,))
        for item in items:
            # 库存回增 + 销量回减（与下单时相反）
            execute("UPDATE product SET stock = stock + %s, sales_count = sales_count - %s WHERE product_id = %s",
                    (item['quantity'], item['quantity'], item['product_id']))
            # 同步扣回月售统计（传入负数 = 减少月销量）
            update_monthly_sales(item['product_id'], order['merchant_id'], -item['quantity'])

        # 记录取消前的状态，然后更新订单状态为 cancelled
        from_status = order['status']
        execute("UPDATE order_info SET status = 'cancelled', cancel_reason = %s WHERE order_id = %s",
                (reason, order_id))
        # 记录状态变更日志
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, %s, 'cancelled', %s, 'user', %s)""",
                (order_id, from_status, session['user_id'], reason))

        return jsonify({'success': True, 'msg': '订单已取消'})

    # ── 订单评分 API ──
    # 确认收货后对商家和骑手分别打分（1-5 星）
    # 评分后自动重新计算商家和骑手的平均评分
    @app.route('/api/order/rate', methods=['POST'])
    @login_required
    def api_order_rate():
        data = request.get_json()
        order_id = data.get('order_id')
        merchant_rating = data.get('merchant_rating')    # 商家评分（1-5）
        rider_rating = data.get('rider_rating')          # 骑手评分（1-5）

        # ── 参数校验 ──
        if not order_id or not merchant_rating or not rider_rating:
            return jsonify({'success': False, 'msg': '请选择商家和骑手评分'})
        if not (1 <= merchant_rating <= 5) or not (1 <= rider_rating <= 5):
            return jsonify({'success': False, 'msg': '评分范围为 1-5 星'})

        # ── 订单校验：必须存在、属于当前用户、状态为已完成 ──
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND user_id = %s",
                          (order_id, session['user_id']))
        if not order:
            return jsonify({'success': False, 'msg': '订单不存在'})
        if order['status'] != 'completed':
            return jsonify({'success': False, 'msg': '订单未完成，无法评分'})

        try:
            # ① 自动建表（首次使用时创建，已存在则跳过）
            execute("""
                CREATE TABLE IF NOT EXISTS order_rating (
                    rating_id INT AUTO_INCREMENT PRIMARY KEY,
                    order_id INT NOT NULL UNIQUE,         -- 一个订单只能评一次分
                    user_id INT NOT NULL,
                    merchant_id INT NOT NULL,
                    rider_id INT,
                    merchant_rating TINYINT NOT NULL,     -- 商家评分（1-5）
                    rider_rating TINYINT NOT NULL,        -- 骑手评分（1-5）
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
                )
            """)

            # ② 校验是否已评分（防止重复评分）
            existing = query_one("SELECT * FROM order_rating WHERE order_id = %s", (order_id,))
            if existing:
                return jsonify({'success': False, 'msg': '该订单已评分'})

            # ③ 写入评分记录
            execute("""INSERT INTO order_rating (order_id, user_id, merchant_id, rider_id, merchant_rating, rider_rating)
                       VALUES (%s,%s,%s,%s,%s,%s)""",
                    (order_id, session['user_id'], order['merchant_id'],
                     order['rider_id'], merchant_rating, rider_rating))

            # ④ 重新计算商家平均评分（基于该商家所有已评分订单的算术平均，保留1位小数）
            execute("""
                UPDATE merchant m
                SET m.rating = (
                    SELECT ROUND(AVG(or2.merchant_rating), 1)
                    FROM order_rating or2
                    WHERE or2.merchant_id = m.merchant_id
                )
                WHERE m.merchant_id = %s
            """, (order['merchant_id'],))

            # ⑤ 重新计算骑手平均评分（仅当订单有骑手时）
            if order['rider_id']:
                execute("""
                    UPDATE rider r
                    SET r.rating = (
                        SELECT ROUND(AVG(or2.rider_rating), 1)
                        FROM order_rating or2
                        WHERE or2.rider_id = r.rider_id
                    )
                    WHERE r.rider_id = %s
                """, (order['rider_id'],))

            return jsonify({'success': True, 'msg': '评分提交成功！'})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'评分失败: {str(e)}'})

    # ============================================================
    #  三、收货地址管理 —— 页面 + API
    # ============================================================

    # ── 地址管理页面 ──
    # 展示当前用户的所有收货地址，默认地址排在最前
    @app.route('/user/addresses')
    @login_required
    def user_addresses():
        addresses = query("SELECT * FROM user_address WHERE user_id = %s ORDER BY is_default DESC, created_at DESC",
                          (session['user_id'],))
        return render_template('user_addresses.html', addresses=addresses)

    # ── 新增收货地址 API ──
    # 如勾选"设为默认地址"，先将该用户其他地址的 is_default 清零，确保只有一个默认地址
    @app.route('/api/address/add', methods=['POST'])
    @login_required
    def api_address_add():
        data = request.get_json()
        receiver = data.get('receiver_name', '').strip()   # 收件人姓名（去首尾空格）
        phone = data.get('phone', '').strip()              # 联系电话
        province = data.get('province', 'XX省')             # 省份，默认占位值
        city = data.get('city', 'XX市')                     # 城市
        district = data.get('district', 'XX区')             # 区/县
        detail = data.get('detail_address', '').strip()     # 详细地址（街道/门牌号）
        label = data.get('label', '')                       # 地址标签（如"家"、"公司"）
        is_default = data.get('is_default', 0)              # 是否设为默认地址（0/1）

        # 基础校验：收件人、电话、详细地址为必填项
        if not receiver or not phone or not detail:
            return jsonify({'success': False, 'msg': '请填写必填字段'})

        try:
            # 如果设为默认地址，先取消该用户已有的默认地址
            if is_default:
                execute("UPDATE user_address SET is_default = 0 WHERE user_id = %s", (session['user_id'],))
            # 插入新地址记录
            _, aid = execute("""INSERT INTO user_address (user_id, receiver_name, phone, province, city, district, detail_address, label, is_default)
                                VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
                             (session['user_id'], receiver, phone, province, city, district, detail, label, is_default))
            return jsonify({'success': True, 'msg': '地址已添加', 'address_id': aid})
        except Exception as e:
            return jsonify({'success': False, 'msg': str(e)})

    # ── 设为默认地址 API ──
    # 先清除该用户所有地址的默认标记，再为指定地址设置默认（保证唯一默认地址）
    @app.route('/api/address/set_default', methods=['POST'])
    @login_required
    def api_address_set_default():
        data = request.get_json()
        address_id = data.get('address_id')
        # 两步操作：先全部取消默认，再单独设置
        execute("UPDATE user_address SET is_default = 0 WHERE user_id = %s", (session['user_id'],))
        execute("UPDATE user_address SET is_default = 1 WHERE address_id = %s AND user_id = %s",
                (address_id, session['user_id']))
        return jsonify({'success': True, 'msg': '已设为默认'})

    # ── 删除收货地址 API ──
    # 仅能删除自己的地址（通过 user_id 校验归属）
    @app.route('/api/address/delete', methods=['POST'])
    @login_required
    def api_address_delete():
        data = request.get_json()
        address_id = data.get('address_id')
        execute("DELETE FROM user_address WHERE address_id = %s AND user_id = %s",
                (address_id, session['user_id']))
        return jsonify({'success': True, 'msg': '已删除'})

    # ── 获取地址列表 API（JSON 格式，供前端 Ajax/下拉选择使用） ──
    @app.route('/api/addresses', methods=['GET'])
    @login_required
    def api_addresses():
        # 使用 CONCAT 拼接完整地址字符串，方便前端直接展示
        addresses = query("""SELECT address_id, receiver_name, phone,
                             CONCAT(province, city, district, detail_address) as full_address,
                             label, is_default
                             FROM user_address WHERE user_id = %s
                             ORDER BY is_default DESC, created_at DESC""",
                          (session['user_id'],))
        return jsonify({'success': True, 'addresses': addresses})
