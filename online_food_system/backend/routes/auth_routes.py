# 认证路由: 登录 / 注册 / 登出 / 主面板分发
# 本模块注册了与用户身份认证相关的所有路由，包括：
#   - 登录页面及登录逻辑
#   - 注册页面及注册逻辑
#   - 登出
#   - 账户注销 API
#   - 登录后的主面板（根据角色分发到不同面板）
from flask import render_template, request, redirect, url_for, flash, session, jsonify
from backend.db import query_one, execute          # query_one: 查询单条记录; execute: 执行写操作(INSERT/UPDATE/DELETE)
from backend.auth import login_required            # 登录验证装饰器，用于保护需要登录的接口
from backend.password import hash_password, verify_password  # 密码哈希与验证


def register(app):
    """将认证相关的所有路由注册到 Flask app 上"""

    # ============================================================
    # 登录路由：GET 渲染登录页面 / POST 处理登录表单
    # ============================================================
    @app.route('/login', methods=['GET', 'POST'])
    def login():
        if request.method == 'POST':
            # 1. 获取并清理表单数据
            username = request.form.get('username', '').strip()
            password = request.form.get('password', '').strip()

            # 2. 校验必填字段
            if not username or not password:
                flash('请输入用户名和密码', 'warning')
                return render_template('login.html')

            # 3. 从数据库查询用户信息（含密码哈希）
            user = query_one(
                "SELECT user_id, username, nickname, role, status, password_hash "
                "FROM user WHERE username = %s",
                (username,)
            )

            # 4. 验证用户是否存在、密码是否匹配
            if not user or not verify_password(user['password_hash'], password):
                flash('用户名或密码错误', 'danger')
                return render_template('login.html')

            # 5. 检查账户状态（0 表示禁用）
            if user['status'] == 0:
                flash('账户已被禁用，请联系管理员', 'danger')
                return render_template('login.html')

            # 6. 登录成功 → 将用户信息写入 session（服务端会话）
            session['user_id'] = user['user_id']
            session['username'] = user['username']
            session['nickname'] = user['nickname'] or user['username']
            session['role'] = user['role']

            # 7. 根据角色补充关联的业务实体 ID
            if user['role'] == 'merchant':
                m = query_one("SELECT merchant_id FROM merchant WHERE user_id = %s", (user['user_id'],))
                session['merchant_id'] = m['merchant_id'] if m else None
            elif user['role'] == 'rider':
                r = query_one("SELECT rider_id FROM rider WHERE user_id = %s", (user['user_id'],))
                session['rider_id'] = r['rider_id'] if r else None

            # 8. 欢迎提示并跳转到主面板
            flash(f'欢迎回来，{session["nickname"]}！', 'success')
            return redirect(url_for('dashboard'))

        # GET 请求 → 渲染登录页面
        return render_template('login.html')

    # ============================================================
    # 注册路由：GET 渲染注册页面 / POST 处理注册表单
    # ============================================================
    @app.route('/register', methods=['GET', 'POST'])
    def register():
        if request.method == 'POST':
            # 1. 获取并清理表单数据
            username = request.form.get('username', '').strip()
            password = request.form.get('password', '').strip()
            nickname = request.form.get('nickname', '').strip()
            phone = request.form.get('phone', '').strip()
            role = request.form.get('role', 'user')        # 默认角色为普通用户 'user'

            # 2. 校验必填字段（用户名、密码、昵称）
            if not username or not password or not nickname:
                flash('请填写必填字段', 'warning')
                return render_template('register.html')

            # 3. 角色合法性校验
            if role == 'admin':
                flash('管理员账号不开放注册，请联系系统管理员', 'danger')
                return render_template('register.html')
            if role not in ('user', 'merchant', 'rider', 'admin'):
                role = 'user'                               # 非法角色统一降级为普通用户

            # 4. 检查用户名是否已存在（唯一性约束）
            if query_one("SELECT 1 FROM user WHERE username = %s", (username,)):
                flash('用户名已存在', 'danger')
                return render_template('register.html')

            try:
                # 5. 向 user 表插入新用户（密码先哈希再存储，不保存明文）
                _, uid = execute(
                    "INSERT INTO user (username, password_hash, nickname, phone, role) VALUES (%s,%s,%s,%s,%s)",
                    (username, hash_password(password), nickname, phone, role)
                )
                # 6. 根据角色在对应的业务表中创建初始记录
                if role == 'merchant':
                    execute("INSERT INTO merchant (user_id, merchant_name, phone) VALUES (%s,%s,%s)",
                            (uid, nickname + '的店铺', phone))
                elif role == 'rider':
                    execute("INSERT INTO rider (user_id, real_name, phone) VALUES (%s,%s,%s)",
                            (uid, nickname, phone))

                # 7. 注册成功 → 提示并跳转到登录页
                flash('注册成功！请登录', 'success')
                return redirect(url_for('login'))
            except Exception as e:
                flash(f'注册失败: {str(e)}', 'danger')

        # GET 请求 → 渲染注册页面
        return render_template('register.html')

    # ============================================================
    # 登出路由：清除 session 并返回登录页
    # ============================================================
    @app.route('/logout')
    def logout():
        session.clear()              # 清空所有会话数据
        flash('已退出登录', 'info')
        return redirect(url_for('login'))

    # ============================================================
    # 账户注销 API（前端通过 AJAX/Fetch 调用）
    # 软删除：将 user 表的 status 字段设为 0，保留历史数据
    # 支持角色：user（顾客）、merchant（商家）、rider（骑手）
    # 管理员不可通过此接口注销
    # ============================================================
    @app.route('/api/account/deactivate', methods=['POST'])
    @login_required                # 需要登录后才能调用
    def api_account_deactivate():
        """用户自助注销账户（软删除：设置 status=0）
        支持角色：user（顾客）、merchant（商家）、rider（骑手）
        管理员不可通过此接口注销"""
        role = session.get('role')
        # 管理员受保护，不允许自行注销
        if role == 'admin':
            return jsonify({'success': False, 'msg': '管理员账户不能通过此方式注销'})

        user_id = session.get('user_id')

        try:
            # 将用户状态标记为 0（禁用/注销），而非物理删除
            execute("UPDATE user SET status = 0 WHERE user_id = %s", (user_id,))
            session.clear()         # 注销后立即清除会话
            return jsonify({'success': True, 'msg': '账户已注销', 'redirect': url_for('login')})
        except Exception as e:
            return jsonify({'success': False, 'msg': f'注销失败: {str(e)}'})

    # ============================================================
    # 主面板/首页路由：根据用户角色分发到不同的功能面板
    #   管理员   → admin_dashboard    管理后台
    #   商家     → merchant_dashboard  商家后台
    #   骑手     → rider_dashboard     骑手面板
    #   普通用户 → user_dashboard      用户首页（点餐页面）
    # ============================================================
    @app.route('/')
    @login_required                # 需要登录后才能访问
    def dashboard():
        role = session.get('role')
        if role == 'admin':
            return redirect(url_for('admin_dashboard'))
        elif role == 'merchant':
            return redirect(url_for('merchant_dashboard'))
        elif role == 'rider':
            return redirect(url_for('rider_dashboard'))
        else:
            return redirect(url_for('user_dashboard'))
