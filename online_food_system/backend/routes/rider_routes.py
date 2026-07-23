# 骑手路由: 仪表盘 / 订单记录 / 接单配送
from flask import render_template, request, jsonify, session
from backend.db import query, query_one, execute, update_monthly_sales
from backend.auth import login_required, role_required


def register(app):
     # 页面路由 - 骑手仪表盘
    @app.route('/rider')
    @login_required# 要求用户已登录
    @role_required('rider')# 要求角色为骑手
    def rider_dashboard():
          # 从session获取骑手ID（用户登录时设置
        rid = session.get('rider_id')
# ----- 今日已完成订单数 -----
        # 统计骑手今天已完成配送的订单数量
        today_done = query_one("""
            SELECT COUNT(*) as cnt
            FROM order_info
            WHERE rider_id = %s AND status = 'completed' AND DATE(completed_at) = CURDATE()
        """, (rid,))
# ----- 当前配送中的订单 -----
        # 查询骑手正在配送的订单，包含商家名、用户昵称、用户电话
        pending = query("""
            SELECT o.*, m.merchant_name, u.nickname, u.phone as user_phone
            FROM order_info o
            JOIN merchant m ON o.merchant_id = m.merchant_id
            JOIN user u ON o.user_id = u.user_id
            WHERE o.rider_id = %s AND o.status = 'delivering'
            ORDER BY o.created_at
        """, (rid,))
 # ----- 可接订单列表 -----
        # 查询所有已接单但未分配骑手的订单（商家已备好货）
        available = query("""
            SELECT o.*, m.merchant_name, m.address as merchant_address
            FROM order_info o
            JOIN merchant m ON o.merchant_id = m.merchant_id
            WHERE o.status = 'accepted' AND o.rider_id IS NULL
            ORDER BY o.created_at LIMIT 20
        """)
# ----- 骑手个人信息 -----
        rider_info = query_one("SELECT * FROM rider WHERE rider_id = %s", (rid,))
# 渲染骑手仪表盘模板
        return render_template('rider_dashboard.html',
                               today_done=today_done, pending=pending,
                               available=available, rider=rider_info)
# 页面路由 - 骑手订单记录
    @app.route('/rider/orders')
    @login_required
    @role_required('rider')
    def rider_orders():
        rid = session.get('rider_id')
        # 获取URL参数中的状态过滤器（如：?status=completed）
        status_filter = request.args.get('status', '')
# ----- 构建查询SQL -----
        # 查询骑手的所有订单，包含商家名、用户昵称和电话
        sql = """SELECT o.*, m.merchant_name, u.nickname, u.phone as user_phone
                 FROM order_info o
                 JOIN merchant m ON o.merchant_id = m.merchant_id
                 JOIN user u ON o.user_id = u.user_id
                 WHERE o.rider_id = %s"""
        params = [rid]
# 如果指定了状态过滤，添加WHERE条件
        if status_filter:
            sql += " AND o.status = %s"
            params.append(status_filter)
# 按创建时间降序排列，限制100条（显示最新订单）
        sql += " ORDER BY o.created_at DESC LIMIT 100"
        orders = query(sql, tuple(params))
 # 渲染骑手订单页面
        return render_template('rider_orders.html', orders=orders, status_filter=status_filter)

    # ---- API ----
# API接口 - 骑手接单
    @app.route('/api/rider/accept', methods=['POST'])
    @login_required
    @role_required('rider')
    def api_rider_accept():
        data = request.get_json()
        order_id = data.get('order_id')
         # 查询订单状态为 'accepted' 且未分配骑手的订单
        # 如果查询不到，说明订单已被其他骑手接走
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND status = 'accepted' AND rider_id IS NULL",
                          (order_id,))
        if not order:
            return jsonify({'success': False, 'msg': '该订单已被其他骑手接走'})
 # ----- 更新订单信息 -----
        # 1. 分配骑手ID，更新状态为 'delivering'（配送中）
        execute("UPDATE order_info SET rider_id = %s, status = 'delivering' WHERE order_id = %s",
                (session['rider_id'], order_id))
        # 2. 更新骑手状态为忙碌（不能再接其他单）
        execute("UPDATE rider SET status = 'busy' WHERE rider_id = %s", (session['rider_id'],))
         # 3. 记录状态变更日志
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'accepted', 'delivering', %s, 'rider', '骑手已接单，正在配送')""",
                (order_id, session['user_id']))
        return jsonify({'success': True, 'msg': '已接单，请尽快送达'})
  # API接口 - 骑手取消配送
    @app.route('/api/rider/cancel', methods=['POST'])
    @login_required
    @role_required('rider')
    def api_rider_cancel():
        data = request.get_json()
        order_id = data.get('order_id')
        reason = data.get('reason', '骑手取消配送')
# ----- 验证订单合法性 -----
        # 必须属于当前骑手且状态为 'delivering'（配送中）
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND rider_id = %s AND status = 'delivering'",
                          (order_id, session['rider_id']))
        if not order:
            return jsonify({'success': False, 'msg': '订单不存在或状态不正确'})
 # ----- 回滚库存和销量 -----
        # 查询订单中的所有商品明细
        items = query("SELECT product_id, quantity FROM order_item WHERE order_id = %s", (order_id,))
        for item in items:
            # 恢复库存：库存 + 购买数量
            # 减少销量：销量 - 购买数量
            execute("UPDATE product SET stock = stock + %s, sales_count = sales_count - %s WHERE product_id = %s",
                    (item['quantity'], item['quantity'], item['product_id']))
            # 更新月度销量统计（减少）
            update_monthly_sales(item['product_id'], order['merchant_id'], -item['quantity'])
 # ----- 更新订单状态 -----
        execute("UPDATE order_info SET status = 'cancelled', cancel_reason = %s WHERE order_id = %s",
                (reason, order_id))
        # ----- 记录状态变更日志 -----
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'delivering', 'cancelled', %s, 'rider', %s)""",
                (order_id, session['user_id'], reason))
# ----- 释放骑手状态 -----
        # 如果骑手当前状态是 'busy'，改为 'online'（可接单）
        execute("UPDATE rider SET status = 'online' WHERE rider_id = %s AND status = 'busy'",
                (session['rider_id'],))

        return jsonify({'success': True, 'msg': '订单已取消'})
  # API接口 - 骑手确认送达
    @app.route('/api/rider/delivered', methods=['POST'])
    @login_required
    @role_required('rider')
    def api_rider_delivered():
        data = request.get_json()
        order_id = data.get('order_id')
        # ----- 验证订单合法性 -----
        # 必须属于当前骑手且状态为 'delivering'（配送中）
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND rider_id = %s AND status = 'delivering'",
                          (order_id, session['rider_id']))
        if not order:
            return jsonify({'success': False, 'msg': '订单状态不正确'})
# ----- 更新订单状态为已完成 -----
        # 同时更新 delivered_at（送达时间）和 completed_at（完成时间）
        execute("UPDATE order_info SET status = 'completed', delivered_at = NOW(), completed_at = NOW() WHERE order_id = %s",
                (order_id,))
         # ----- 记录状态变更日志 -----
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'delivering', 'completed', %s, 'rider', '骑手已送达')""",
                (order_id, session['user_id']))
# ----- 更新骑手统计数据 -----
        # 1. 累计配送单数 +1
        # 2. 状态改为 'online'（可接新单）
        execute("UPDATE rider SET total_orders = total_orders + 1, status = 'online' WHERE rider_id = %s",
                (session['rider_id'],))

        return jsonify({'success': True, 'msg': '已送达'})
