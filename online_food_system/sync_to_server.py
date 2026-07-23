# ============================================================
# 外卖订单管理系统 - 同步本地代码到阿里云服务器
# 用法: python sync_to_server.py
# 功能: SFTP上传项目文件 → 修正host绑定 → 重启Flask服务
# ============================================================

import paramiko
import os
import sys
from dotenv import load_dotenv
load_dotenv()

# ============================================================
# 服务器配置
# ============================================================
SERVER_CONFIG = {
    'host': '8.134.68.71',
    'port': 22,
    'username': 'root',
    'password': os.environ.get('ALIYUN_SERVER_PASSWORD'),
}

REMOTE_DIR = '/root/online_food_system'

# ============================================================
# 需要同步的目录（保持结构上传）
# ============================================================
SYNC_DIRS = [
    'backend',
    'templates',
    'static',
]

# 需要同步的根目录文件
SYNC_FILES = [
    'app.py',
    'config.py',
    'database.sql',
    'requirements.txt',
]

# 排除模式
EXCLUDE_PATTERNS = ['__pycache__', '.pyc', '.idea', '.venv', '.git', 'node_modules']


def create_ssh_client():
    """创建SSH连接"""
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    try:
        client.connect(
            hostname=SERVER_CONFIG['host'],
            port=SERVER_CONFIG['port'],
            username=SERVER_CONFIG['username'],
            password=SERVER_CONFIG['password'],
            timeout=10,
        )
        print(f"[OK] SSH connected to {SERVER_CONFIG['host']} - sync_to_server.py:56")
        return client
    except Exception as e:
        print(f"[FAIL] SSH connection failed: {e} - sync_to_server.py:59")
        sys.exit(1)


def should_exclude(path):
    """检查路径是否应该排除"""
    for pattern in EXCLUDE_PATTERNS:
        if pattern in path:
            return True
    return False


def ensure_remote_dir(sftp, remote_dir):
    """确保远程目录存在，递归创建"""
    if remote_dir == '/' or remote_dir == '':
        return
    try:
        sftp.stat(remote_dir)
    except FileNotFoundError:
        # 先确保父目录存在
        parent = os.path.dirname(remote_dir)
        if parent and parent != remote_dir:
            ensure_remote_dir(sftp, parent)
        sftp.mkdir(remote_dir)


def upload_file(sftp, local_path, remote_path):
    """上传单个文件（自动创建远程目录）"""
    remote_path = remote_path.replace('\\', '/')
    try:
        ensure_remote_dir(sftp, os.path.dirname(remote_path))
        sftp.put(local_path, remote_path)
        local_stat = os.stat(local_path)
        sftp.chmod(remote_path, local_stat.st_mode & 0o777)
        return True
    except Exception as e:
        print(f"[FAIL] {os.path.basename(local_path)}: {e} - sync_to_server.py:95")
        return False


def sync_directory(sftp, local_base, remote_base, dir_name):
    """递归同步一个目录，保持子目录结构"""
    local_dir = os.path.join(local_base, dir_name)
    if not os.path.isdir(local_dir):
        print(f"[SKIP] {dir_name}/ (not found) - sync_to_server.py:103")
        return 0, 0

    success, fail = 0, 0
    for root, dirs, files in os.walk(local_dir):
        dirs[:] = [d for d in dirs if not should_exclude(d)]

        for file in files:
            if should_exclude(file):
                continue
            local_path = os.path.join(root, file)
            # 计算相对于 local_base 的路径，保持目录结构
            rel_path = os.path.relpath(local_path, local_base).replace('\\', '/')
            remote_path = f"{remote_base}/{rel_path}"

            if upload_file(sftp, local_path, remote_path):
                success += 1
                print(f"[OK] {rel_path} - sync_to_server.py:120")
            else:
                fail += 1
    return success, fail


def run_ssh(ssh, command, description=''):
    """执行远程命令"""
    if description:
        print(f"\n>>> {description} - sync_to_server.py:129")
        print(f"$ {command} - sync_to_server.py:130")
    stdin, stdout, stderr = ssh.exec_command(command)
    out = stdout.read().decode('utf-8').strip()
    err = stderr.read().decode('utf-8').strip()
    if out:
        for line in out.split('\n'):
            print(f"{line} - sync_to_server.py:136")
    if err:
        for line in err.split('\n'):
            if line.strip():
                print(f"[stderr] {line} - sync_to_server.py:140")
    return out, err


def main():
    local_base = os.path.dirname(os.path.abspath(__file__))
    if not local_base:
        local_base = '.'

    print("= - sync_to_server.py:149" * 60)
    print("外卖订单管理系统  同步到阿里云服务器 - sync_to_server.py:150")
    print(f"目标: {SERVER_CONFIG['host']}:{REMOTE_DIR} - sync_to_server.py:151")
    print("= - sync_to_server.py:152" * 60)

    # 1. 连接
    ssh = create_ssh_client()
    sftp = ssh.open_sftp()

    # 2. 确保远程目录存在
    try:
        sftp.stat(REMOTE_DIR)
    except FileNotFoundError:
        run_ssh(ssh, f'mkdir -p {REMOTE_DIR}', '创建远程目录')

    # 3. 清理上次同步遗留的错误文件（根目录下的模板/backend文件）
    print(f"\n>>> 清理服务器上散落的错误文件 - sync_to_server.py:165")
    # 获取服务器根目录下不应该存在的文件
    misplaced = [
        'auth.py', 'db.py', '__init__.py',  # 应该在 backend/ 下
        'style.css',                         # 应该在 static/ 下
    ]
    # 模板文件也不应该在根目录
    template_files = [
        'login.html',
        'merchant_dashboard.html', 'merchant_orders.html', 'merchant_products.html',
        'register.html', 'rider_dashboard.html', 'rider_orders.html',
        'user_addresses.html',
        'user_dashboard.html', 'user_order_detail.html', 'user_orders.html',
        'user_products.html',
    ]
    misplaced.extend(template_files)

    for f in misplaced:
        path = f"{REMOTE_DIR}/{f}"
        try:
            sftp.remove(path)
            print(f"[DEL] {f} - sync_to_server.py:186")
        except Exception:
            pass  # 文件不存在就跳过

    # 清理多余的 routes/ 目录（应该在 backend/routes/ 下）
    try:
        for f in sftp.listdir(f"{REMOTE_DIR}/routes"):
            sftp.remove(f"{REMOTE_DIR}/routes/{f}")
        sftp.rmdir(f"{REMOTE_DIR}/routes")
        print(f"[DEL] routes/ - sync_to_server.py:195")
    except Exception:
        pass

    # 清理已从项目中删除的模板文件（服务器上残留的旧文件）
    deleted_templates = [
        'index.html', 'query.html', 'events_list.html',
        'views_list.html', 'view_detail.html',
        'routines.html', 'routine_detail.html',
        'triggers.html', 'trigger_detail.html',
    ]
    print(f"\n>>> 清理服务器上残留的旧模板 - sync_to_server.py:206")
    for f in deleted_templates:
        path = f"{REMOTE_DIR}/templates/{f}"
        try:
            sftp.remove(path)
            print(f"[DEL] templates/{f} - sync_to_server.py:211")
        except Exception:
            pass  # 文件不存在就跳过

    # 4. 同步目录
    total_success, total_fail = 0, 0
    for dir_name in SYNC_DIRS:
        print(f"\n[ 同步目录: {dir_name}/ ] - sync_to_server.py:218")
        s, f = sync_directory(sftp, local_base, REMOTE_DIR, dir_name)
        total_success += s
        total_fail += f

    # 5. 同步根目录文件
    print(f"\n[ 同步根目录文件 ] - sync_to_server.py:224")
    for file_name in SYNC_FILES:
        local_path = os.path.join(local_base, file_name)
        if not os.path.isfile(local_path):
            print(f"[SKIP] {file_name} (not found) - sync_to_server.py:228")
            continue
        remote_path = f"{REMOTE_DIR}/{file_name}"
        if upload_file(sftp, local_path, remote_path):
            total_success += 1
            print(f"[OK] {file_name} - sync_to_server.py:233")
        else:
            total_fail += 1

    sftp.close()

    # 6. 修正 host 绑定（127.0.0.1 → 0.0.0.0）
    run_ssh(
        ssh,
        f"sed -i \"s/host='127.0.0.1'/host='0.0.0.0'/\" {REMOTE_DIR}/app.py",
        "修正 host 绑定 (127.0.0.1 → 0.0.0.0)"
    )

    # 7. 重启 Flask
    print(f"\n>>> 重启 Flask 服务 - sync_to_server.py:247")
    run_ssh(ssh, 'pkill -f "python3 app.py" || true', '停止旧进程')
    import time
    time.sleep(1)
    run_ssh(
        ssh,
        f'cd {REMOTE_DIR} && nohup python3 app.py > /root/flask.log 2>&1 &',
        '启动新进程'
    )
    time.sleep(2)

    # 8. 验证
    print(f"\n>>> 验证部署 - sync_to_server.py:259")
    out, _ = run_ssh(ssh, 'ps aux | grep "python3 app.py" | grep -v grep', '进程状态')
    if 'python3 app.py' in out:
        print("[OK] Flask 进程运行中 - sync_to_server.py:262")
    else:
        print("[WARN] Flask 进程未检测到，查看日志: - sync_to_server.py:264")
        run_ssh(ssh, 'tail -20 /root/flask.log')

    # 验证目录结构
    print(f"\n>>> 服务器文件结构验证 - sync_to_server.py:268")
    run_ssh(ssh, f'find {REMOTE_DIR} -type f -not -path "*__pycache__*" | sort')

    ssh.close()

    # 9. 汇总
    print("\n - sync_to_server.py:274" + "=" * 60)
    print(f"同步完成!  成功: {total_success}  失败: {total_fail} - sync_to_server.py:275")
    print(f"访问地址: http://{SERVER_CONFIG['host']}:5000 - sync_to_server.py:276")
    print("= - sync_to_server.py:277" * 60)


if __name__ == '__main__':
    main()
