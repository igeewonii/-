# 商家路由: 仪表盘 / 订单管理 / 商品管理
from flask import render_template, request, jsonify, redirect, url_for, flash, session
from backend.db import query, query_one, execute, update_monthly_sales
from backend.auth import login_required, role_required


def register(app):
    @app.route('/merchant')
    @login_required
    # 页面路由 - 商家仪表盘
    def merchant_dashboard():
        # 从session获取商家ID（用户登录时设置）
        mid = session.get('merchant_id')
        if not mid:
            # 用户未注册为商家，提示并跳转到普通用户仪表盘
            flash('请先注册为商家', 'warning')
            return redirect(url_for('dashboard'))
# ----- 今日订单统计 -----
        # 查询今日订单总数和总金额（排除已取消的订单）
        today = query_one("""
            SELECT COUNT(*) as orders,
                   COALESCE(SUM(CASE WHEN status NOT IN ('cancelled') THEN total_amount END), 0) as amount
            FROM order_info
            WHERE merchant_id = %s AND DATE(created_at) = CURDATE()
        """, (mid,))
# ----- 待处理订单数量 -----
        # 状态为 'pending'（待接单）的订单数
        pending_count = query_one("SELECT COUNT(*) as cnt FROM order_info WHERE merchant_id = %s AND status = 'pending'", (mid,))
         # ----- 配送中订单数量 -----
        # 状态为 'delivering'（配送中）的订单数
        delivering_count = query_one("SELECT COUNT(*) as cnt FROM order_info WHERE merchant_id = %s AND status = 'delivering'", (mid,))
        # ----- 在售商品数量 -----
        # status = 1 表示商品上架在售
        product_count = query_one("SELECT COUNT(*) as cnt FROM product WHERE merchant_id = %s AND status = 1", (mid,))
 # ----- 最近10条订单 -----
        # 联查用户表获取下单用户昵称，按创建时间降序排列
        recent_orders = query("""
            SELECT o.*, u.nickname
            FROM order_info o JOIN user u ON o.user_id = u.user_id
            WHERE o.merchant_id = %s
            ORDER BY o.created_at DESC LIMIT 10
        """, (mid,))
# 渲染模板并传递所有统计数据
        return render_template('merchant_dashboard.html',
                               today=today, pending_count=pending_count,
                               delivering_count=delivering_count, product_count=product_count,
                               recent_orders=recent_orders)
# 页面路由 - 商家订单列表
    @app.route('/merchant/orders')
    @login_required# 要求用户已登录
    def merchant_orders():
        mid = session.get('merchant_id')
        # 获取URL参数中的状态过滤器（如：?status=pending）
        status_filter = request.args.get('status', '')
        # ----- 构建查询SQL -----
        # 基础SQL：查询订单、用户昵称、骑手姓名
        sql = """SELECT o.*, u.nickname, COALESCE(r.real_name, '未分配') as rider_name
                 FROM order_info o
                 JOIN user u ON o.user_id = u.user_id
                 LEFT JOIN rider r ON o.rider_id = r.rider_id
                 WHERE o.merchant_id = %s"""
        params = [mid]
        if status_filter:
            sql += " AND o.status = %s"
            params.append(status_filter)
        # 按创建时间降序排列，限制100条（防止数据量过大）
        sql += " ORDER BY o.created_at DESC LIMIT 100"
        orders = query(sql, tuple(params))# 执行查询
        # 渲染订单管理页面
        return render_template('merchant_orders.html', orders=orders, status_filter=status_filter)
 # 页面路由 - 商家商品管理
    @app.route('/merchant/products')
    @login_required
    def merchant_products():
        mid = session.get('merchant_id')
         # ----- 查询商家的所有商品 -----
        # 按商品ID排序
        products = query("SELECT * FROM product WHERE merchant_id = %s ORDER BY product_id", (mid,))
         # ----- 查询所有分类 -----
        # 用于在商品编辑时选择分类，按排序字段排列
        categories = query("SELECT * FROM category ORDER BY sort_order")
        # 渲染商品管理页面
        return render_template('merchant_products.html', products=products, categories=categories)

    # ---- API ----
 # API接口 - 商家接单
    @app.route('/api/merchant/accept', methods=['POST'])
    @login_required
    @role_required('merchant')# 要求角色为商家
    def api_merchant_accept():
        data = request.get_json() # 获取请求体中的JSON数据
        order_id = data.get('order_id')
        # ----- 验证订单合法性 -----
        # 检查订单是否存在且属于当前商家
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND merchant_id = %s",
                          (order_id, session['merchant_id']))
         # 订单不存在或状态不是待接单，拒绝操作
        if not order or order['status'] != 'pending':
            return jsonify({'success': False, 'msg': '订单状态不正确'})
 # ----- 更新订单状态 -----
        # 将订单状态改为 'accepted'（已接单）
        execute("UPDATE order_info SET status = 'accepted' WHERE order_id = %s", (order_id,))
        # ----- 记录状态变更日志 -----
        # 记录是谁在什么时间将订单从什么状态改为什么状态
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'pending', 'accepted', %s, 'merchant', '商家已接单')""",
                (order_id, session['user_id']))
        # 返回成功响应
        return jsonify({'success': True, 'msg': '已接单'})
 # API接口 - 商家取消订单
    @app.route('/api/merchant/cancel', methods=['POST'])
    @login_required
    @role_required('merchant')
    def api_merchant_cancel():
        data = request.get_json()
        order_id = data.get('order_id')# 订单ID
        reason = data.get('reason', '商家取消订单')# 取消原因，默认值
 # ----- 验证订单合法性 -----
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND merchant_id = %s",
                          (order_id, session['merchant_id']))
        if not order:
            return jsonify({'success': False, 'msg': '订单不存在'})
        if order['status'] not in ('pending', 'accepted'):
            # 只有待接单和已接单状态可以取消
            return jsonify({'success': False, 'msg': '当前状态无法取消'})
# ----- 回滚库存和销量 -----
        # 查询订单中的所有商品明细
        items = query("SELECT product_id, quantity FROM order_item WHERE order_id = %s", (order_id,))
        for item in items:
            # 1. 恢复商品库存：库存 = 库存 + 购买数量
            # 2. 减少商品销量：销量 = 销量 - 购买数量
            execute("UPDATE product SET stock = stock + %s, sales_count = sales_count - %s WHERE product_id = %s",
                    (item['quantity'], item['quantity'], item['product_id']))
            # 同步更新月度销量统计表（减去取消的销量）
            update_monthly_sales(item['product_id'], order['merchant_id'], -item['quantity'])
# ----- 更新订单状态 -----
        from_status = order['status']# 记录原状态
        execute("UPDATE order_info SET status = 'cancelled', cancel_reason = %s WHERE order_id = %s",
                (reason, order_id))
        # ----- 记录状态变更日志 -----
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, %s, 'cancelled', %s, 'merchant', %s)""",
                (order_id, from_status, session['user_id'], reason))

        return jsonify({'success': True, 'msg': '订单已取消'})
 # API接口 - 商家备货完成
    @app.route('/api/merchant/deliver', methods=['POST'])
    @login_required
    @role_required('merchant')
    def api_merchant_deliver():
        data = request.get_json()
        order_id = data.get('order_id')
         # ----- 验证订单合法性 -----
        order = query_one("SELECT * FROM order_info WHERE order_id = %s AND merchant_id = %s",
                          (order_id, session['merchant_id']))
         # 只有 'accepted'（已接单）状态才能备货
        if not order or order['status'] != 'accepted':
            return jsonify({'success': False, 'msg': '订单状态不正确'})
 # ----- 记录备货完成日志 -----
        # 【注意】这里状态未改变，to_status仍为'accepted'
        execute("""INSERT INTO order_status_log (order_id, from_status, to_status, operator_id, operator_role, remark)
                   VALUES (%s, 'accepted', 'accepted', %s, 'merchant', '商家备货完成，等待骑手接单')""",
                (order_id, session['user_id']))
        return jsonify({'success': True, 'msg': '备货完成，等待骑手接单'})
   # API接口 - 保存商品（新增/更新）
    @app.route('/api/merchant/product/save', methods=['POST'])
    @login_required
    @role_required('merchant')
    def api_merchant_product_save():
         # ----- 获取请求参数 -----
        data = request.get_json()
        pid = data.get('product_id')
        name = data.get('product_name')
        price = data.get('price')
        stock = data.get('stock', 0)
        category_id = data.get('category_id')
        description = data.get('description', '')
        status = data.get('status', 1)
 # ----- 必填字段验证 ----
        if not name or not price:
            return jsonify({'success': False, 'msg': '商品名称和价格不能为空'})

        try:# ----- 根据是否有product_id决定新增还是更新 -----
            if pid: # 【更新商品】
                # 更新指定商品的信息，必须属于当前商家（防止跨商家操作）
                execute("""UPDATE product SET product_name=%s, price=%s, stock=%s, category_id=%s,
                           description=%s, status=%s WHERE product_id=%s AND merchant_id=%s""",
                        (name, price, stock, category_id, description, status, pid, session['merchant_id']))
                return jsonify({'success': True, 'msg': '商品已更新'})
            else:
                # 【新增商品】
                # 插入新商品记录，关联当前商家
                _, new_id = execute("""INSERT INTO product (merchant_id, category_id, product_name, description, price, stock, status)
                                       VALUES (%s,%s,%s,%s,%s,%s,%s)""",
                                    (session['merchant_id'], category_id, name, description, price, stock, status))
                # 返回新商品的ID，便于前端刷新或跳转
                return jsonify({'success': True, 'msg': '商品已添加', 'product_id': new_id})
        except Exception as e:
            return jsonify({'success': False, 'msg': str(e)})# 捕获所有异常（如数据库错误），返回错误信息
