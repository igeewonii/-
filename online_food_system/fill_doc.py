"""
填写数据库课程设计报告 第4.1.2节（登录模块设计）和第4.2节（管理员模块）
"""
from docx import Document
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
from docx.shared import Pt, Emu
import copy


def make_paragraph_element(source_para, text, font_size=Pt(12), bold=False):
    """基于 source_para 的样式 XML 创建一个新段落元素。"""
    # 深拷贝源段落的 XML（保留样式引用）
    new_p = copy.deepcopy(source_para._element)

    # 清空所有已有的 run
    for r in list(new_p.findall(qn('w:r'))):
        new_p.remove(r)

    # 创建 run
    r = OxmlElement('w:r')
    rPr = OxmlElement('w:rPr')

    # 字号
    if font_size:
        sz = OxmlElement('w:sz')
        sz.set(qn('w:val'), str(int(font_size.pt * 2)))  # half-points
        rPr.append(sz)
        szCs = OxmlElement('w:szCs')
        szCs.set(qn('w:val'), str(int(font_size.pt * 2)))
        rPr.append(szCs)

    # 加粗
    if bold:
        b = OxmlElement('w:b')
        rPr.append(b)

    r.append(rPr)

    t = OxmlElement('w:t')
    t.text = text
    t.set(qn('xml:space'), 'preserve')
    r.append(t)
    new_p.append(r)

    # 确保首行缩进 (266700 EMU ≈ 2个中文字符)
    pPr = new_p.find(qn('w:pPr'))
    if pPr is None:
        pPr = OxmlElement('w:pPr')
        new_p.insert(0, pPr)
    ind = pPr.find(qn('w:ind'))
    if ind is None:
        ind = OxmlElement('w:ind')
        pPr.append(ind)
    ind.set(qn('w:firstLine'), '266700')
    ind.set(qn('w:left'), '0')
    ind.set(qn('w:right'), '0')

    return new_p


def insert_content_after(doc, para_idx, texts, font_size=Pt(12)):
    """在 para_idx 之后插入多个段落。返回新插入的段落元素列表。

    texts: list of (text, bold_or_None) tuples, 或纯字符串
    """
    para = doc.paragraphs[para_idx]
    inserted = []
    last_element = para._element

    for item in texts:
        if isinstance(item, str):
            text, bold = item, False
        else:
            text, bold = item

        new_el = make_paragraph_element(para, text, font_size=font_size, bold=bold)
        last_element.addnext(new_el)
        last_element = new_el
        inserted.append(new_el)

    return inserted


def insert_blank_lines(doc, para_idx, count=1):
    """在 para_idx 之后插入空行（用于截图占位）。"""
    para = doc.paragraphs[para_idx]
    last_element = para._element
    for _ in range(count):
        new_el = make_paragraph_element(para, '', font_size=Pt(12))
        last_element.addnext(new_el)
        last_element = new_el


# ============================================================
# 主脚本
# ============================================================
DOC_PATH = r'C:\Users\29415\Downloads\数据库课程设计报告2400330141张恒源.docx'
doc = Document(DOC_PATH)

# ============================================================
# 4.1.2 登录模块 — 在 P109（空段落）处填充设计内容
# ============================================================
# P108 = "4.1.2登录模块的设计与实现" 标题
# P109 = 空段落（我们将修改它 + 在它后面插入更多内容）

# 先把 P109 改为"设计："标题
p109 = doc.paragraphs[109]
# 清空 P109
for r in list(p109._element.findall(qn('w:r'))):
    p109._element.remove(r)
# 添加"设计："文本
r = OxmlElement('w:r')
rPr = OxmlElement('w:rPr')
sz = OxmlElement('w:sz')
sz.set(qn('w:val'), '2400')  # 12pt = 24 half-pts
rPr.append(sz)
b = OxmlElement('w:b')
rPr.append(b)
r.append(rPr)
t = OxmlElement('w:t')
t.text = '设计：'
t.set(qn('xml:space'), 'preserve')
r.append(t)
p109._element.append(r)

# 在 P109 后插入登录模块设计内容
login_design = [
    ('登录模块采用统一的用户名+密码认证方式，四种角色（管理员、顾客、商家、骑手）共用同一个登录入口。系统根据用户身份自动识别角色，并跳转至对应的工作台。', False),
    ('', False),
    ('登录流程如下：', False),
    ('（1）用户在登录页输入用户名和密码，点击登录按钮提交表单。', False),
    ('（2）系统查询数据库 user 表，根据用户名获取用户记录。查询使用参数化 SQL，将用户输入的用户名作为查询条件。', False),
    ('（3）若用户不存在或密码不匹配，返回统一的错误提示"用户名或密码错误"，不区分具体失败原因，防止恶意用户通过错误信息枚举系统中存在的用户名。', False),
    ('（4）验证通过后，检查账户状态（status 字段）。若 status = 0 表示账户已被禁用，拒绝登录并提示"账户已被禁用，请联系管理员"。', False),
    ('（5）认证通过后，将用户身份信息（user_id、username、nickname、role）写入 Flask Session。对于商家和骑手角色，额外查询 merchant_id 或 rider_id 并写入 Session。', False),
    ('（6）根据角色跳转到对应的工作台：admin → 管理后台 /admin，merchant → 商家工作台 /merchant，rider → 骑手工作台 /rider，user → 顾客首页 /user。', False),
    ('', False),
    ('安全设计要点：', True),
    ('密码存储：密码使用 Werkzeug 提供的 scrypt 算法进行哈希存储。scrypt 是一种内存硬性（memory-hard）的密钥派生函数，能有效抵抗 GPU/ASIC 暴力破解。每次哈希自动生成随机 salt，相同密码两次哈希结果不同。', False),
    ('防用户名枚举：用户名不存在和密码错误返回完全相同的错误提示，攻击者无法通过登录接口判断某个用户名是否已注册。', False),
    ('防 SQL 注入：所有 SQL 查询统一使用 %s 参数化占位符，由 PyMySQL 驱动进行转义处理，而非 Python 字符串拼接。', False),
    ('防时序攻击：密码验证使用 hmac.compare_digest 进行恒定时间比较，避免通过响应时间差异推断密码哈希的部分正确性。', False),
    ('Session 安全：Flask Session 使用服务器端密钥签名，存储于客户端 Cookie 中。系统配置的 SECRET_KEY 用于防止 Session 数据被篡改。', False),
    ('', False),
    ('登录流程如下图所示（Mermaid 流程图，可在 mermaid.live 渲染）：', False),
    ('', False),
    ('```mermaid', False),
    ('flowchart TD', False),
    ('    A[用户访问 /login] --> B{请求方法?}', False),
    ('    B -->|GET| C[渲染 login.html 登录页]', False),
    ('    B -->|POST| D[获取表单 username + password]', False),
    ('    D --> E{用户名或密码为空?}', False),
    ('    E -->|是| F[flash 警告提示]', False),
    ('    F --> C', False),
    ('    E -->|否| G[query_one 查询 user 表]', False),
    ('    G --> H{用户是否存在?}', False),
    ('    H -->|否| I[flash 用户名或密码错误]', False),
    ('    I --> C', False),
    ('    H -->|是| J[verify_password 验密]', False),
    ('    J --> K{密码匹配?}', False),
    ('    K -->|否| I', False),
    ('    K -->|是| L{status == 0?}', False),
    ('    L -->|是 禁用| M[flash 账户已被禁用]', False),
    ('    M --> C', False),
    ('    L -->|否 正常| N[写入 Session]', False),
    ('    N --> O{role 角色?}', False),
    ('    O -->|admin| P[/admin 管理后台]', False),
    ('    O -->|merchant| Q[/merchant 商家工作台]', False),
    ('    O -->|rider| R[/rider 骑手工作台]', False),
    ('    O -->|user| S[/user 顾客首页]', False),
    ('```', False),
]
insert_content_after(doc, 109, login_design, font_size=Pt(12))

# 在 Mermaid 代码块后补充实现部分的完善内容
# 当前 P110="实现：", P111="关键代码", P112-P117=查库代码, P118-P121=验密代码, P122=空
# 注意：因为我们在 P109 后插入了很多段落，P110 现在的位置已变
# 需要重新加载文档或跟踪偏移
# 简单做法：先保存，再重新打开处理下一部分

print("4.1.2 登录模块设计内容已插入。")

# 保存中间结果
doc.save(DOC_PATH.replace('.docx', '_temp.docx'))
print(f"已保存到临时文件: {DOC_PATH.replace('.docx', '_temp.docx')}")

# ============================================================
# 重新加载文档，插入 4.1.2 后续的补充内容
# ============================================================
doc2 = Document(DOC_PATH.replace('.docx', '_temp.docx'))

# 查找"实现："段落的新位置
impl_idx = None
code_desc1_idx = None
for i, p in enumerate(doc2.paragraphs):
    if p.text.strip() == '实现：':
        impl_idx = i
    if '查询数据库获取用户' in p.text:
        code_desc1_idx = i
    if '验证密码' in p.text:
        code_desc2_idx = i

print(f"重新加载后: impl_idx={impl_idx}, code_desc1_idx={code_desc1_idx}")

# 在"实现："之后插入实现说明文字
if impl_idx:
    impl_notes = [
        ('登录功能的核心实现分为以下四个步骤，下面结合关键代码逐一说明。', False),
        ('', False),
        ('第一步：查询数据库获取用户。代码调用 query_one() 函数，传入参数化的 SQL 查询语句。query_one 内部使用 PyMySQL 的 DictCursor，返回字典格式的结果行（以列名为 key），便于后续代码通过 user[\'password_hash\'] 等方式读取字段值。若用户名不存在，query_one 返回 None。%s 占位符由 PyMySQL 进行转义，即使输入包含特殊字符也不会导致 SQL 注入。', False),
        ('', False),
        ('第二步：验证密码和检查账户状态。verify_password() 函数内部调用 Werkzeug 的 check_password_hash()，使用 scrypt 算法对用户输入的明文密码进行哈希计算，并与数据库中存储的哈希值进行恒定时间比较。注意代码中的判断条件写为"if not user or not verify_password(...)"——用户名不存在（user 为 None）和密码不匹配（verify_password 返回 False）都会触发同一分支，返回完全相同的错误提示。这种"统一错误提示"是防止用户名枚举攻击的关键设计。', False),
        ('', False),
        ('第三步：写入 Session 并跳转。密码验证通过且账户状态正常后，将 user_id、username、nickname、role 等信息写入 Flask Session。对于 merchant 角色的用户，额外查询 merchant 表获取 merchant_id 并存入 Session；对于 rider 角色同理。Session 是 Flask 基于 Cookie 的会话机制，数据经服务端密钥签名后存储在客户端，后续请求通过 login_required 装饰器读取 Session 验证身份。最后根据 role 字段调用 redirect() 跳转到对应角色的工作台页面。', False),
        ('', False),
        ('第四步：全局登录拦截。login_required 装饰器定义在 backend/auth.py 中，它包装在所有需要登录才能访问的路由函数外层。装饰器检查 Session 中是否存在 user_id 键——若不存在，说明用户未登录，自动重定向到 /login 页面；若存在，则正常执行被装饰的函数。这个装饰器与 route 装饰器叠加使用，形成了统一的登录拦截机制。role_required 装饰器在此基础之上进一步校验角色权限，确保用户只能访问其角色被授权的页面。', False),
    ]
    # 插入在"实现："之后
    insert_content_after(doc2, impl_idx, impl_notes, font_size=Pt(12))

print("4.1.2 实现说明已补充。")

# 在"验证密码"代码块之后补充 Session 写入代码
if code_desc2_idx:
    # Find the last code line (P121 or later)
    session_code = [
        ('', False),
        ('第三步补充代码：写入 Session 并根据角色跳转（auth_routes.py 第33-46行）', True),
        ("session['user_id'] = user['user_id']", False),
        ("session['username'] = user['username']", False),
        ("session['nickname'] = user['nickname'] or user['username']", False),
        ("session['role'] = user['role']", False),
        ('', False),
        ("if user['role'] == 'merchant':", False),
        ("    m = query_one(\"SELECT merchant_id FROM merchant WHERE user_id = %s\", (user['user_id'],))", False),
        ("    session['merchant_id'] = m['merchant_id'] if m else None", False),
        ("elif user['role'] == 'rider':", False),
        ("    r = query_one(\"SELECT rider_id FROM rider WHERE user_id = %s\", (user['user_id'],))", False),
        ("    session['rider_id'] = r['rider_id'] if r else None", False),
        ('', False),
        ("flash(f'欢迎回来，{session[\"nickname\"]}！', 'success')", False),
        ("return redirect(url_for('dashboard'))", False),
    ]
    # Insert after the last code line (P121 in original = code_desc2_idx + 3)
    insert_after_idx = code_desc2_idx + 3  # "return render_template..." line
    insert_content_after(doc2, insert_after_idx, session_code, font_size=Pt(12))

print("Session 写入代码已补充。")

# 在末尾补充 login_required 装饰器代码
# Find the last inserted paragraph
login_req_code = [
    ('', False),
    ('第四步补充代码：login_required 装饰器（auth.py 第6-12行）', True),
    ('def login_required(f):', False),
    ('    @wraps(f)', False),
    ('    def decorated(*args, **kwargs):', False),
    ("        if 'user_id' not in session:", False),
    ("            return redirect(url_for('login'))", False),
    ('        return f(*args, **kwargs)', False),
    ('    return decorated', False),
    ('', False),
    ('该装饰器通过检查 Flask Session 中的 user_id 来判断用户是否已登录。所有需要登录保护的路由函数（如 /user、/merchant、/admin、/rider 等）都使用 @login_required 装饰。未登录用户访问这些页面时会被自动重定向到登录页，实现了统一的登录拦截。', False),
]
# Find the last paragraph we inserted
# Use a safe approach - find the empty paragraph before 4.2
for i, p in enumerate(doc2.paragraphs):
    if '4.2' in p.text and '管理员' in p.text:
        section42_idx = i
        break

# Insert login_required code before the 4.2 heading (at section42_idx - 1)
insert_before_42 = section42_idx - 1
insert_content_after(doc2, insert_before_42, login_req_code, font_size=Pt(12))

print("login_required 装饰器代码已补充。")

# 补充截图占位
# Find the last paragraph before 4.2 section
for i, p in enumerate(doc2.paragraphs):
    if '4.2' in p.text and '管理员' in p.text:
        section42_idx = i
        break

screenshot_placeholders = [
    ('', False),
    ('实现图：', True),
    ('【截图1：登录页面整体界面】展示登录页面的完整外观——渐变紫色背景，居中的白色登录卡片，包含系统图标、"外卖订单管理系统"标题、"请登录您的账户"副标题、用户名输入框、密码输入框、"登 录"按钮，以及底部的"还没有账户？立即注册"链接。', False),
    ('', False),
    ('【截图2：登录失败提示】展示输入错误用户名或密码后，页面顶部显示红色（danger）警告框，内容为"用户名或密码错误"。', False),
    ('', False),
    ('【截图3：登录成功跳转】展示登录成功后页面顶部显示绿色（success）提示"欢迎回来，xxx！"，并自动跳转到对应角色的工作台页面（如顾客首页、商家工作台等）。', False),
    ('', False),
    ('【截图4：账户被禁用提示】展示使用被禁用账户登录时，页面显示红色警告框，内容为"账户已被禁用，请联系管理员"。', False),
]
insert_content_after(doc2, section42_idx - 1, screenshot_placeholders, font_size=Pt(12))

print("4.1.2 截图占位已补充。")

doc2.save(DOC_PATH.replace('.docx', '_temp2.docx'))
print(f"4.1.2 部分完成，保存到: {DOC_PATH.replace('.docx', '_temp2.docx')}")

# ============================================================
# 4.2 管理员模块 — 需要重新加载并插入
# ============================================================
doc3 = Document(DOC_PATH.replace('.docx', '_temp2.docx'))

# 查找 4.2.x 各标题的新索引
indices = {}
for i, p in enumerate(doc3.paragraphs):
    text = p.text.strip()
    if '4.2.1' in text:
        indices['4.2.1'] = i
    elif '4.2.2' in text:
        indices['4.2.2'] = i
    elif '4.2.3' in text:
        indices['4.2.3'] = i
    elif '4.2.4' in text:
        indices['4.2.4'] = i
    elif '4.3' in text and '顾客' in text:
        indices['4.3'] = i

print(f"4.2.x 索引: {indices}")

# ---- 4.2.1 管理员仪表盘模块 ----
content_421 = [
    # 设计
    ('设计：', True),
    ('管理员仪表盘是管理后台的首页，提供系统全局数据的可视化概览。页面采用"统计卡片 + 图表 + 数据表概览 + 最近订单"四层布局结构，让管理员在一屏内快速掌握系统整体运行状况。', False),
    ('', False),
    ('（1）统计卡片区（6张）：分别展示用户总数、商家总数、骑手总数、商品总数、今日订单数、今日营业额。每张卡片使用不同的渐变色背景（蓝、绿、橙、紫、红、青），配合大号数字和图标，关键数据一目了然。数据通过5次 COUNT(*) 查询从各业务表实时获取。', False),
    ('', False),
    ('（2）图表区（3个 Chart.js 图表）：角色分布饼图——按 admin/user/merchant/rider 分组统计用户占比，直观展示平台用户构成；订单状态柱状图——按 pending/accepted/delivering/completed/cancelled 五种状态统计订单数量，掌握订单处理进度；近7天订单趋势折线图——展示最近一周每日订单数量变化趋势，使用零填充技术保证无订单日期的折线连续性。', False),
    ('', False),
    ('（3）数据表概览区：通过查询 MySQL information_schema.TABLES 系统视图，实时读取在线数据库中的所有业务表（BASE TABLE）的元数据——表名、注释、估算行数、存储引擎、数据大小（KB）。每张表以卡片形式展示，行数用进度条可视化（绿色<30%、黄色30-70%、红色>70%），点击可跳转到表详情页。', False),
    ('', False),
    ('（4）最近订单列表：展示最近5条订单的关键信息——订单号、顾客、商家、金额、状态，帮助管理员快速了解最新业务动态。', False),
    ('', False),
    ('（5）权限控制：仪表盘路由使用 @login_required 和 @role_required(\'admin\') 双重装饰器保护，确保只有已登录的管理员角色用户才能访问。', False),
    ('', False),
    ('仪表盘数据加载流程如下图所示（Mermaid 流程图）：', False),
    ('', False),
    ('```mermaid', False),
    ('flowchart TD', False),
    ('    A[管理员访问 /admin] --> B[@login_required 检查登录]', False),
    ('    B --> C[@role_required 检查 admin 角色]', False),
    ('    C --> D[执行7次数据库查询]', False),
    ('    D --> E[5个 COUNT 统计: user/merchant/rider/product/order_info]', False),
    ('    D --> F[GROUP BY role 角色分布]', False),
    ('    D --> G[GROUP BY status 订单状态分布]', False),
    ('    D --> H[今日订单数+营业额: DATE=CURDATE]', False),
    ('    D --> I[information_schema.TABLES 表元数据]', False),
    ('    D --> J[近7天趋势: UNION ALL 日期序列 + LEFT JOIN]', False),
    ('    E --> K[render_template admin_dashboard.html]', False),
    ('    F --> K', False),
    ('    G --> K', False),
    ('    H --> K', False),
    ('    I --> K', False),
    ('    J --> K', False),
    ('    K --> L[前端 Chart.js 渲染3个图表]', False),
    ('```', False),
    ('', False),
    # 实现
    ('实现：', True),
    ('仪表盘的实现依赖于后端7次数据库查询和前端 Chart.js 图表库的配合。后端 admin_dashboard() 函数将查询结果通过模板变量（stats、role_dist、order_status、order_trend、tables、recent_orders）传递给前端模板 admin_dashboard.html，前端 JavaScript 代码使用 Chart.js 4.4.7 将数据渲染为交互式图表。', False),
    ('', False),
    ('近7天趋势图的零填充技术是仪表盘实现中的关键设计。由于不是每天都有订单产生，如果直接按日期 GROUP BY 查询，无订单的日期不会出现在结果中，导致折线图出现断点。解决方案是使用 UNION ALL 手动生成连续7天的日期序列作为主表，再 LEFT JOIN 实际订单数据，对缺失的日期使用 COALESCE 函数填充 0。这样无论每天是否有订单，折线图都能呈现完整的连续趋势。具体 SQL 实现是先构建一个包含7天日期的派生表 d——使用 SELECT CURDATE() AS date UNION ALL SELECT CURDATE() - INTERVAL 1 DAY ... 共7条——然后 LEFT JOIN 按日期聚合的订单统计结果 t，最后 SELECT d.date, COALESCE(t.cnt, 0) AS cnt 输出。', False),
    ('', False),
    ('数据表概览区查询 information_schema.TABLES 系统视图，筛选 TABLE_SCHEMA = \'online_food_order\' 且 TABLE_TYPE = \'BASE TABLE\'，读取 TABLE_NAME、TABLE_COMMENT、TABLE_ROWS、DATA_LENGTH + INDEX_LENGTH（总大小）和 ENGINE 等信息。这些元数据由 MySQL 服务器实时维护，无需在应用层做额外的统计计算。', False),
    ('', False),
    # 关键代码
    ('关键代码：', True),
    ('以下代码展示近7天订单趋势的零填充 SQL 查询（admin_routes.py 第46-68行），该查询使用 UNION ALL 生成连续日期序列，再 LEFT JOIN 实际订单数据，用 COALESCE 对无数据日期填充 0 值：', False),
    ('', False),
    ('-- 生成连续7天日期序列 + 左连接订单数据', False),
    ('SELECT d.date, COALESCE(t.cnt, 0) AS cnt', False),
    ('FROM (', False),
    ('    SELECT CURDATE() AS date UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 1 DAY UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 2 DAY UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 3 DAY UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 4 DAY UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 5 DAY UNION ALL', False),
    ('    SELECT CURDATE() - INTERVAL 6 DAY', False),
    (') d', False),
    ('LEFT JOIN (', False),
    ('    SELECT DATE(created_at) AS date, COUNT(*) AS cnt', False),
    ('    FROM order_info', False),
    ('    WHERE created_at >= CURDATE() - INTERVAL 6 DAY', False),
    ('    GROUP BY DATE(created_at)', False),
    (') t ON d.date = t.date', False),
    ('ORDER BY d.date', False),
    ('', False),
    ('以下代码展示读取数据库表元数据（admin_routes.py 第70-78行），通过查询 information_schema 系统视图获取所有业务表的名称、注释、行数和存储信息：', False),
    ('', False),
    ('SELECT TABLE_NAME, TABLE_COMMENT, TABLE_ROWS,', False),
    ('       DATA_LENGTH + INDEX_LENGTH AS data_size, ENGINE', False),
    ('FROM information_schema.TABLES', False),
    ("WHERE TABLE_SCHEMA = 'online_food_order'", False),
    ("  AND TABLE_TYPE = 'BASE TABLE'", False),
    ('', False),
    # 截图占位
    ('实现图：', True),
    ('【截图1：管理员仪表盘整体页面】展示完整的仪表盘布局——顶部6张渐变色统计卡片（用户数/商家数/骑手数/商品数/今日订单/今日营业额），中部3个 Chart.js 图表（角色分布饼图、订单状态柱状图、近7天趋势折线图），下部数据表概览卡片网格和最近订单列表。', False),
    ('', False),
    ('【截图2：角色分布饼图特写】展示 Chart.js 生成的 Doughnut 图表，四种颜色分别代表 admin / user / merchant / rider 用户角色，悬停时显示具体数量。', False),
    ('', False),
    ('【截图3：近7天订单趋势折线图特写】展示连续7天的订单数量折线图，X 轴为日期（MM-DD 格式），Y 轴为订单数。注意即使某天无订单，折线也不会中断，而是显示为0。', False),
]
insert_content_after(doc3, indices['4.2.1'], content_421, font_size=Pt(12))
print("4.2.1 仪表盘模块内容已插入。")

doc3.save(DOC_PATH.replace('.docx', '_temp3.docx'))
print(f"保存到: {DOC_PATH.replace('.docx', '_temp3.docx')}")

# ---- 4.2.2 管理员订单管理模块 ----
doc4 = Document(DOC_PATH.replace('.docx', '_temp3.docx'))

# 重新找索引
indices4 = {}
for i, p in enumerate(doc4.paragraphs):
    text = p.text.strip()
    if '4.2.2' in text:
        indices4['4.2.2'] = i
    elif '4.2.3' in text:
        indices4['4.2.3'] = i
    elif '4.2.4' in text:
        indices4['4.2.4'] = i
    elif '4.3' in text and '顾客' in text:
        indices4['4.3'] = i

content_422 = [
    ('设计：', True),
    ('订单管理模块为管理员提供全平台订单的统一监管能力，包含订单列表浏览、订单详情查看和强制取消订单三个子功能。', False),
    ('', False),
    ('（1）订单列表页（/admin/orders）：使用 4 表 JOIN 查询（order_info INNER JOIN user INNER JOIN merchant LEFT JOIN rider），一次性获取订单的顾客名称、商家名称和骑手名称，避免 N+1 查询问题。列表支持按订单状态筛选（全部/待接单/已接单/配送中/已完成/已取消），各状态筛选标签上显示该状态的订单数量徽章。同时支持按订单号、顾客昵称、商家名称进行模糊搜索。每个订单以卡片形式呈现，左侧使用颜色条区分状态——蓝色（待接单 pending）、黄色（已接单 accepted）、绿色（配送中 delivering）、灰色（已完成 completed）、红色（已取消 cancelled）。列表上限200条，按创建时间倒序排列。', False),
    ('', False),
    ('（2）订单详情页（/admin/order/<id>）：使用 5 表 JOIN 查询订单主体信息（相比列表增加了骑手电话字段），同时查询 order_item 表获取商品明细列表，查询 order_status_log 表获取状态流转日志。页面展示顾客信息、商家信息、骑手信息（如有）、收货地址快照（JSON 格式）、金额明细（商品总额、配送费、实付金额）、商品明细表格、取消原因（如有），以及 CSS 时间线展示的状态流转历史。对于非完结状态（非 completed/cancelled）的订单，页面提供"强制取消"按钮。', False),
    ('', False),
    ('（3）强制取消（POST /api/admin/order/cancel）：这是管理员独有的高权限操作。执行流程为：验证订单存在且非终态 → 遍历 order_item 逐项恢复库存（stock + quantity）和销量（sales_count - quantity） → 调用 update_monthly_sales 处理月销量统计 → 更新订单状态为 cancelled → 在 order_status_log 表插入审计日志（记录操作人 ID、角色和取消原因）。通过审计日志记录，管理员的所有强制取消操作均可追溯。', False),
    ('', False),
    ('订单管理流程如下图所示（Mermaid 流程图）：', False),
    ('', False),
    ('```mermaid', False),
    ('flowchart TD', False),
    ('    A[/admin/orders 订单列表] --> B[4表 JOIN 查询]', False),
    ('    B --> C[筛选: status + search]', False),
    ('    C --> D[渲染订单卡片列表]', False),
    ('    D --> E[点击某订单]', False),
    ('    E --> F[/admin/order/id 订单详情]', False),
    ('    F --> G[5表 JOIN + order_item + status_log]', False),
    ('    G --> H[渲染: 信息面板 + 商品表 + 时间线]', False),
    ('    H --> I{管理员操作?}', False),
    ('    I -->|强制取消| J[POST /api/admin/order/cancel]', False),
    ('    J --> K{订单状态检查}', False),
    ('    K -->|completed/cancelled| L[拒绝操作]', False),
    ('    K -->|其他状态| M[遍历 order_item 回滚库存]', False),
    ('    M --> N[UPDATE product stock + quantity]', False),
    ('    N --> O[update_monthly_sales 减月销量]', False),
    ('    O --> P[UPDATE order_info status=cancelled]', False),
    ('    P --> Q[INSERT order_status_log 审计记录]', False),
    ('    Q --> R[返回 JSON success]', False),
    ('```', False),
    ('', False),
    # 实现
    ('实现：', True),
    ('订单管理模块的核心实现要点包括多表联查设计、库存回滚机制和操作审计三个层面。', False),
    ('', False),
    ('多表联查设计：订单列表查询使用 INNER JOIN 连接 user 和 merchant 表、LEFT JOIN 连接 rider 表（因为新订单可能尚未分配骑手，riders_id 为 NULL）。一次性获取所有关联表的名称字段，避免在模板渲染的 for 循环中逐条查询。例如，查询结果为每一行订单同时包含 user.nickname 作为顾客名、merchant.merchant_name 作为商家名、rider.real_name 作为骑手名（可为空）。', False),
    ('', False),
    ('库存回滚机制：强制取消订单时，需要将已扣减的库存和销量恢复。具体操作为——先通过 SELECT product_id, quantity FROM order_item WHERE order_id = ? 获取订单中所有商品及其数量，然后对每个商品执行 UPDATE product SET stock = stock + quantity, sales_count = sales_count - quantity（恢复库存、扣减销量），最后调用 update_monthly_sales(product_id, merchant_id, -quantity) 处理月销量统计。update_monthly_sales 函数会自动检测月份变化——若当前月份与记录中的 sales_month 不同，则重置计数器而非简单扣减。', False),
    ('', False),
    ('操作审计：每次取消操作执行 INSERT INTO order_status_log，记录 order_id、from_status（操作前状态）、to_status=\'cancelled\'、operator_id（管理员 user_id）、operator_role=\'admin\' 和 remark（取消原因）。order_status_log 表形成完整的订单状态变更时间线，在订单详情页以 CSS 时间线形式可视化呈现，每个节点包含状态名、操作人、时间和备注。', False),
    ('', False),
    # 关键代码
    ('关键代码：', True),
    ('以下代码展示强制取消订单时恢复库存和销量的核心逻辑（admin_routes.py 第271-275行）。逐条读取订单商品明细，对每个商品执行库存恢复和销量扣减，并更新月销量统计：', False),
    ('', False),
    ('items = query(', False),
    ('    "SELECT product_id, quantity FROM order_item WHERE order_id = %s",', False),
    ('    (order_id,))', False),
    ('for item in items:', False),
    ('    execute(', False),
    ('        "UPDATE product SET stock = stock + %s, sales_count = sales_count - %s"', False),
    ('        " WHERE product_id = %s",', False),
    ("        (item['quantity'], item['quantity'], item['product_id']))", False),
    ("    update_monthly_sales(item['product_id'], order['merchant_id'], -item['quantity'])", False),
    ('', False),
    ('以下代码展示操作审计日志的记录。将取消操作的关键信息写入 order_status_log 表，包括操作前的状态、操作人 ID 和角色以及取消原因，确保操作全程可追溯：', False),
    ('', False),
    ('execute(', False),
    ('    "INSERT INTO order_status_log', False),
    ('     (order_id, from_status, to_status, operator_id, operator_role, remark)"', False),
    ('    "VALUES (%s, %s, \'cancelled\', %s, \'admin\', %s)",', False),
    ("    (order_id, order['status'], session['user_id'], reason))", False),
    ('', False),
    # 截图占位
    ('实现图：', True),
    ('【截图1：管理员订单列表页】展示订单管理页面的完整布局——顶部状态筛选标签栏（全部/待接单/已接单/配送中/已完成/已取消，每个标签带数量徽章），搜索框，下方订单卡片列表（每张卡片左侧有状态颜色条，显示订单号、顾客名、商家名、金额、状态、时间）。', False),
    ('', False),
    ('【截图2：管理员订单详情页】展示订单详情页——上半部分顾客/商家/骑手信息面板，中部商品明细表格和金额明细，下部 CSS 时间线展示的状态流转日志，底部"强制取消"按钮（仅非终态订单显示）。', False),
    ('', False),
    ('【截图3：强制取消操作结果】展示点击强制取消按钮后，页面提示取消成功的消息，订单状态变为"已取消"，时间线新增一条取消记录。', False),
]
insert_content_after(doc4, indices4['4.2.2'], content_422, font_size=Pt(12))
print("4.2.2 订单管理模块内容已插入。")

doc4.save(DOC_PATH.replace('.docx', '_temp4.docx'))
print(f"保存到: {DOC_PATH.replace('.docx', '_temp4.docx')}")

# ---- 4.2.3 管理员用户管理模块 ----
doc5 = Document(DOC_PATH.replace('.docx', '_temp4.docx'))

indices5 = {}
for i, p in enumerate(doc5.paragraphs):
    text = p.text.strip()
    if '4.2.3' in text:
        indices5['4.2.3'] = i
    elif '4.2.4' in text:
        indices5['4.2.4'] = i
    elif '4.3' in text and '顾客' in text:
        indices5['4.3'] = i

content_423 = [
    ('设计：', True),
    ('用户管理模块为管理员提供对系统所有用户的集中管理能力，涵盖用户的增删改查及密码重置操作。系统采用"统一用户表 + 角色扩展表"的架构设计。', False),
    ('', False),
    ('（1）用户列表页（/admin/users）：使用 3 表 LEFT JOIN 查询（user LEFT JOIN merchant LEFT JOIN rider），将用户基本信息与商家扩展信息、骑手扩展信息合并展示。页面顶部展示各角色用户数量统计卡片（管理员数、商家数、骑手数、顾客数、已禁用数）。支持按角色下拉筛选、按状态（启用/禁用）筛选、按用户名/昵称/手机号模糊搜索。每行用户记录提供编辑、重置密码、启用/禁用切换、删除四个操作按钮。列表上限200条，按 user_id 倒序排列。', False),
    ('', False),
    ('（2）新增用户（POST /api/admin/user/add）：管理员可创建任意角色的用户。后端依次验证必填字段非空、角色值合法（admin/user/merchant/rider 之一）、密码长度≥4位、用户名唯一性。通过验证后，使用 hash_password() 对密码进行 scrypt 哈希加密并 INSERT 到 user 表。若角色为 merchant 或 rider，自动在 merchant 或 rider 扩展表中创建对应的初始记录（merchant 记录含默认店铺名"xx的店铺"，rider 记录含真实姓名）。', False),
    ('', False),
    ('（3）编辑用户（POST /api/admin/user/edit）：支持部分字段更新（昵称、手机号、角色、状态），只更新传入的非空字段。内置自保护规则——管理员不能修改自己的角色（防止权限降级），不能将自己的状态设为禁用（防止锁死自己的账户）。若角色发生变更（如 user→merchant），自动检查目标扩展表是否已存在对应记录，若不存在则自动创建。', False),
    ('', False),
    ('（4）删除用户（POST /api/admin/user/delete）：提供软删除和硬删除两种模式。软删除（默认）仅将 user.status 设为 0，用户数据保留但无法登录，可逆；硬删除（hard=true）执行9步级联清除——按外键依赖逆序依次删除 order_status_log → user_address → order_item → order_status_log(关联订单) → order_info → product → merchant → rider → user，彻底清除用户的所有关联数据，不可逆。前端硬删除需经过两次 JavaScript confirm() 确认。管理员不能删除自己。', False),
    ('', False),
    ('（5）重置密码（POST /api/admin/user/reset-password）：管理员可将任意用户的密码重置。前端弹出 window.prompt() 输入新密码（默认值"123456"，最低4位），后端使用 hash_password() 加密后更新 user.password_hash 字段。', False),
    ('', False),
    ('用户管理操作流程如下图所示（Mermaid 流程图）：', False),
    ('', False),
    ('```mermaid', False),
    ('flowchart TD', False),
    ('    A[/admin/users 用户列表] --> B[3表 LEFT JOIN 查询]', False),
    ('    B --> C[筛选: role + status + search]', False),
    ('    C --> D[渲染用户表格 + 统计卡片]', False),
    ('    D --> E{管理员操作}', False),
    ('    E -->|新增| F[POST /api/admin/user/add]', False),
    ('    F --> G[验证: 用户名唯一 + 密码>=4位 + 角色合法]', False),
    ('    G --> H[hash_password 加密密码]', False),
    ('    H --> I[INSERT user 表]', False),
    ('    I --> J{角色=merchant/rider?}', False),
    ('    J -->|是| K[自动 INSERT merchant/rider 扩展表]', False),
    ('    J -->|否| L[返回 success]', False),
    ('    K --> L', False),
    ('    E -->|编辑| M[POST /api/admin/user/edit]', False),
    ('    M --> N{改自己角色/禁自己?}', False),
    ('    N -->|是| O[拒绝操作: 不能修改自己]', False),
    ('    N -->|否| P[UPDATE user 部分字段]', False),
    ('    P --> Q{角色变更?}', False),
    ('    Q -->|是| R[同步创建 merchant/rider 扩展记录]', False),
    ('    Q -->|否| L', False),
    ('    R --> L', False),
    ('    E -->|删除| S[POST /api/admin/user/delete]', False),
    ('    S --> T{删除自己?}', False),
    ('    T -->|是| O', False),
    ('    T -->|否| U{hard=True?}', False),
    ('    U -->|否 软删除| V[UPDATE user SET status=0]', False),
    ('    U -->|是 硬删除| W[9步级联 DELETE 清除全部关联数据]', False),
    ('    W --> L', False),
    ('    V --> L', False),
    ('    E -->|重置密码| X[POST /api/admin/user/reset-password]', False),
    ('    X --> Y[hash_password 加密新密码]', False),
    ('    Y --> Z[UPDATE user.password_hash]', False),
    ('    Z --> L', False),
    ('```', False),
    ('', False),
    # 实现
    ('实现：', True),
    ('用户管理模块的核心设计要点是"统一用户表+角色扩展表"的用户架构和"自保护"安全机制。', False),
    ('', False),
    ('统一用户表设计：系统中四种角色（admin、user、merchant、rider）共用同一张 user 表，通过 role 列区分。这种设计的好处是：(a) 登录认证只需查询一张表，逻辑简单高效；(b) 用户的公共属性（用户名、密码、昵称、手机号、状态）统一管理；(c) 角色特有属性存储在 merchant 和 rider 扩展表中，通过 user_id 建立一对一关联，既保持了角色间数据的独立性，又不影响公共操作。', False),
    ('', False),
    ('自保护安全机制：编辑用户和删除用户的 API 在处理请求前，会将请求中的 user_id 与当前登录管理员的 session[\'user_id\'] 进行比对。若管理员尝试修改自己的角色、将自己的状态设为禁用、或删除自己的账户，操作将被直接拒绝并返回错误提示。这个机制防止管理员因误操作而导致自身权限丢失或账户不可用——这是管理员账户安全的基本保障。', False),
    ('', False),
    ('硬删除的级联顺序设计：硬删除时需要依次删除9张表中与目标用户关联的数据。顺序必须严格按照外键依赖的逆序——先删子表（引用其他表的表），再删主表（被引用的表）。具体顺序为：order_status_log（按操作人）→ user_address → order_item（通过子查询关联订单）→ order_status_log（按订单）→ order_info → product（通过子查询关联商家）→ merchant → rider → user。每一步 DELETE 在执行前，它所依赖的外键记录已经在上一步被清除，因此不会触发外键约束错误。', False),
    ('', False),
    # 关键代码
    ('关键代码：', True),
    ('以下代码展示编辑用户接口中的自保护检查逻辑（admin_routes.py 第393-396行）。在进行任何修改之前，先检查目标用户是否为当前登录的管理员本人：', False),
    ('', False),
    ('# 自保护：管理员不能修改自己的角色', False),
    ('if int(user_id) == session.get(\'user_id\'):', False),
    ("    if role and role != user['role']:", False),
    ("        return jsonify({'success': False, 'msg': '不能修改自己的角色'})", False),
    ('    if status is not None and int(status) == 0:', False),
    ("        return jsonify({'success': False, 'msg': '不能禁用自己'})", False),
    ('', False),
    ('以下代码展示硬删除的级联 DELETE 操作序列（admin_routes.py 第449-459行）。按外键依赖逆序逐级清除，摘录关键步骤：', False),
    ('', False),
    ('# 硬删除：9步级联清除用户的所有关联数据', False),
    ('# 第1步：清除该用户作为操作人的状态日志', False),
    ('execute("DELETE FROM order_status_log WHERE operator_id = %s", (user_id,))', False),
    ('# 第2步：清除该用户的收货地址', False),
    ('execute("DELETE FROM user_address WHERE user_id = %s", (user_id,))', False),
    ('# 第3-5步：清除订单相关的子表数据', False),
    ('# （order_item → order_status_log → order_info）', False),
    ('# 第6步：清除该用户（作为商家时）的商品', False),
    ('execute("DELETE FROM product WHERE merchant_id IN', False),
    ('         (SELECT merchant_id FROM merchant WHERE user_id = %s)", (user_id,))', False),
    ('# 第7-8步：清除扩展表记录', False),
    ('execute("DELETE FROM merchant WHERE user_id = %s", (user_id,))', False),
    ('execute("DELETE FROM rider WHERE user_id = %s", (user_id,))', False),
    ('# 第9步：最后清除用户主表记录', False),
    ('execute("DELETE FROM user WHERE user_id = %s", (user_id,))', False),
    ('', False),
    # 截图占位
    ('实现图：', True),
    ('【截图1：用户管理列表页】展示用户管理页面的完整布局——顶部统计卡片行（管理员数/商家数/骑手数/顾客数/已禁用数），角色和状态下拉筛选器，搜索框，"添加用户"按钮，用户表格（列：ID/用户名/昵称/手机号/角色彩色徽章/状态徽章/注册时间/操作按钮）。', False),
    ('', False),
    ('【截图2：新增用户弹窗】展示点击"添加用户"后弹出的 Bootstrap Modal 表单——用户名、密码、昵称、手机号输入框，角色下拉选择（管理员/顾客/商家/骑手），提交和取消按钮。', False),
    ('', False),
    ('【截图3：编辑用户弹窗】展示点击"编辑"按钮后弹出的 Modal 表单——预填充当前用户信息，可修改昵称、手机号、角色、启用/禁用状态。', False),
    ('', False),
    ('【截图4：硬删除二次确认】展示点击"删除"按钮后先后弹出的两个 confirm() 对话框——第一个提示"确定要删除该用户吗？"，第二个警告"此操作不可恢复！建议先使用禁用功能。确定继续？"。', False),
]
insert_content_after(doc5, indices5['4.2.3'], content_423, font_size=Pt(12))
print("4.2.3 用户管理模块内容已插入。")

doc5.save(DOC_PATH.replace('.docx', '_temp5.docx'))
print(f"保存到: {DOC_PATH.replace('.docx', '_temp5.docx')}")

# ---- 4.2.4 管理员数据表模块 ----
doc6 = Document(DOC_PATH.replace('.docx', '_temp5.docx'))

indices6 = {}
for i, p in enumerate(doc6.paragraphs):
    text = p.text.strip()
    if '4.2.4' in text:
        indices6['4.2.4'] = i
    elif '4.3' in text and '顾客' in text:
        indices6['4.3'] = i

content_424 = [
    ('设计：', True),
    ('数据表模块是一个基于 information_schema 的"零代码"数据库浏览器。管理员无需登录 MySQL 命令行客户端，即可在网页上浏览所有业务表的结构信息和数据内容。', False),
    ('', False),
    ('（1）表列表页（/admin/tables）：通过查询 information_schema.TABLES 获取当前数据库（online_food_order）中所有 BASE TABLE 的元数据——表名（TABLE_NAME）、注释（TABLE_COMMENT）、估算行数（TABLE_ROWS）、存储引擎（ENGINE）、数据大小（DATA_LENGTH + INDEX_LENGTH，以 KB 为单位）。每张表以卡片形式展示，卡片上显示表名、中文注释、行数和大小。点击卡片进入该表的详情页。', False),
    ('', False),
    ('（2）数据表详情页（/admin/table/<table_name>）：每个表的详情页包含5个标签页，各标签页的功能如下：', False),
    ('  - 数据浏览标签页：分页展示表内数据（默认每页20行，可选10/20/50/100）。支持模糊搜索——系统自动通过 information_schema.COLUMNS 识别表中所有文本类型列（CHAR/VARCHAR/TEXT），动态构建 OR 连接的 LIKE 查询条件。数据按主键排序，支持上一页/下一页导航和页码显示。', False),
    ('  - 表结构标签页：读取 information_schema.COLUMNS 展示每列的序号（ORDINAL_POSITION）、列名（COLUMN_NAME）、数据类型（COLUMN_TYPE）、是否可空（IS_NULLABLE）、默认值（COLUMN_DEFAULT）、额外信息（EXTRA，如 auto_increment）、注释（COLUMN_COMMENT）。', False),
    ('  - 索引标签页：读取 information_schema.STATISTICS 展示索引名称（INDEX_NAME）、包含列（GROUP_CONCAT 聚合）、索引类型（INDEX_TYPE，通常为 BTREE）、唯一性（NON_UNIQUE：0=唯一索引，1=普通索引）。', False),
    ('  - 外键标签页：读取 information_schema.KEY_COLUMN_USAGE（筛选 REFERENCED_TABLE_NAME IS NOT NULL）展示外键约束名、本表列名、引用表名（渲染为超链接，可一键跳转查看关联表）、引用列名。', False),
    ('  - DDL 标签页：执行 SHOW CREATE TABLE 获取完整的建表语句，包含所有列定义、索引、外键约束、存储引擎和字符集信息。提供"复制"按钮方便管理员导出表结构。', False),
    ('', False),
    ('数据表浏览流程如下图所示（Mermaid 流程图）：', False),
    ('', False),
    ('```mermaid', False),
    ('flowchart TD', False),
    ('    A[/admin/tables 表列表] --> B[查询 information_schema.TABLES]', False),
    ('    B --> C[渲染表卡片列表]', False),
    ('    C --> D[点击某张表]', False),
    ('    D --> E[/admin/table/表名?page=1]', False),
    ('    E --> F[并行查询5项元数据]', False),
    ('    F --> G[COLUMNS → 表结构标签页]', False),
    ('    F --> H[STATISTICS → 索引标签页]', False),
    ('    F --> I[KEY_COLUMN_USAGE → 外键标签页]', False),
    ('    F --> J[SHOW CREATE TABLE → DDL标签页]', False),
    ('    F --> K[SELECT COUNT → 总行数]', False),
    ('    K --> L{用户搜索?}', False),
    ('    L -->|是| M[自动发现文本列 → 动态构建 LIKE OR 条件]', False),
    ('    M --> N[分页返回搜索结果]', False),
    ('    L -->|否| O[分页返回全部数据]', False),
    ('    N --> P[5标签页渲染完成]', False),
    ('    O --> P', False),
    ('```', False),
    ('', False),
    # 实现
    ('实现：', True),
    ('数据表模块的核心实现技巧在于动态 SQL 构建和对 MySQL information_schema 系统视图的灵活运用。', False),
    ('', False),
    ('动态文本搜索：该功能不依赖任何预配置——在接收到搜索关键词后，先查询 information_schema.COLUMNS 获取该表所有列的类型信息，过滤出类型字符串中包含 "char"、"text" 或 "varchar" 的列（即文本类型列），然后使用 " OR " 将这些列的 LIKE 条件连接起来，形成如 WHERE (col1 LIKE %s OR col2 LIKE %s OR col3 LIKE %s) 的动态 SQL。这种设计使得搜索功能对数据库中任意表都通用，无需为每张表单独编写搜索逻辑。搜索后重新执行 COUNT 查询获取过滤后的总行数以更新分页信息。', False),
    ('', False),
    ('主键自动探测：为了在数据浏览时保持排序一致性，系统查询 information_schema.KEY_COLUMN_USAGE 获取 CONSTRAINT_NAME = \'PRIMARY\' 的列作为 ORDER BY 的排序键。若表没有显式定义主键，则回退使用 information_schema.COLUMNS 中的第一列（ORDINAL_POSITION = 1）作为排序键。', False),
    ('', False),
    ('外键关联跳转：在外键标签页中，引用表名被渲染为 HTML 超链接（href="/admin/table/<引用表名>"），管理员点击即可跳转到关联表的结构详情页。这一功能将数据库的表间关系转换为可点击的导航路径，形成了数据关系的可视化浏览体验。', False),
    ('', False),
    # 关键代码
    ('关键代码：', True),
    ('以下代码展示动态文本搜索的实现（admin_routes.py 第161-174行）。先从列信息中筛选出文本类型的列，再动态拼接 LIKE 查询条件：', False),
    ('', False),
    ('# 自动识别文本列并构建动态搜索SQL', False),
    ("text_columns = [c['COLUMN_NAME'] for c in columns", False),
    ("                if any(t in c['COLUMN_TYPE'].lower()", False),
    ("                       for t in ('char', 'text', 'varchar'))]", False),
    ('if search and text_columns:', False),
    ('    like_clauses = \" OR \".join(', False),
    ('        [f\"`{col}` LIKE %s\" for col in text_columns])', False),
    ('    params = [f\"%{search}%\"] * len(text_columns)', False),
    ('    sql += f\" WHERE ({like_clauses})\"', False),
    ('    # 重新统计过滤后的行数', False),
    ('    # 执行分页查询', False),
    ('    data = query(', False),
    ('        sql + f\" ORDER BY `{pk}` LIMIT %s OFFSET %s\",', False),
    ('        params + [per_page, offset])', False),
    ('', False),
    ('以下代码展示通过 information_schema 读取表列结构（admin_routes.py 第125-130行）：', False),
    ('', False),
    ('query("""', False),
    ('    SELECT COLUMN_NAME, COLUMN_TYPE, IS_NULLABLE,', False),
    ('           COLUMN_DEFAULT, COLUMN_COMMENT, EXTRA,', False),
    ('           ORDINAL_POSITION', False),
    ('    FROM information_schema.COLUMNS', False),
    ('    WHERE TABLE_SCHEMA = %s AND TABLE_NAME = %s', False),
    ('    ORDER BY ORDINAL_POSITION', False),
    ('""", (DB_CONFIG[\'database\'], table_name))', False),
    ('', False),
    # 截图占位
    ('实现图：', True),
    ('【截图1：数据表列表页】展示 /admin/tables 页面——以卡片网格形式展示所有业务表（user、merchant、rider、category、product、order_info、order_item、order_status_log、user_address、order_rating），每张卡片显示表名、中文注释、行数、存储引擎和大小。', False),
    ('', False),
    ('【截图2：数据浏览标签页】展示某张表（如 user 表）的数据浏览标签页——顶部搜索框，中部数据表格（每行一条记录），底部分页控件（页码按钮 + 每页行数下拉选择 10/20/50/100）。', False),
    ('', False),
    ('【截图3：表结构标签页】展示某张表的"表结构"标签页——表格列出所有列的序号、列名、类型、是否可空、默认值、额外信息（如 auto_increment）、注释。', False),
    ('', False),
    ('【截图4：DDL 标签页】展示某张表的"DDL"标签页——以代码块形式展示完整的 CREATE TABLE 语句，包含列定义、主键、索引、外键约束、ENGINE 和 CHARSET 等信息，右上角"复制"按钮。', False),
]
insert_content_after(doc6, indices6['4.2.4'], content_424, font_size=Pt(12))
print("4.2.4 数据表模块内容已插入。")

# ============================================================
# 最终保存
# ============================================================
doc6.save(DOC_PATH)
print(f"\n全部完成！文档已保存到: {DOC_PATH}")
