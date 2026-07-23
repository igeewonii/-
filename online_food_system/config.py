import os
from dotenv import load_dotenv

load_dotenv()  # 自动加载项目根目录的 .env 文件

# ============================================================
# 数据库配置
# ============================================================
DB_CONFIG = {
    'host': '8.134.68.71',
    'port': 3306,
    'user': 'asd',
    'password': os.environ.get('MYSQL_PASSWORD'),       
    'database': 'online_food_order',
    'charset': 'utf8mb4'
}

# Flask 配置
SECRET_KEY = os.environ.get('FLASK_SECRET_KEY')
DEBUG = True
