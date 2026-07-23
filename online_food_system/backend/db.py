# 数据库工具函数
import time
import pymysql
import pymysql.cursors
from config import DB_CONFIG


def get_db():
    return pymysql.connect(**DB_CONFIG)


def query(sql, params=None):
    conn = get_db()
    try:
        with conn.cursor(pymysql.cursors.DictCursor) as cur:
            cur.execute(sql, params)
            return cur.fetchall()
    finally:
        conn.close()


def execute(sql, params=None):
    conn = get_db()
    try:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            conn.commit()
            return cur.rowcount, cur.lastrowid
    finally:
        conn.close()


def query_one(sql, params=None):
    rows = query(sql, params)
    return rows[0] if rows else None


def update_monthly_sales(product_id, merchant_id, delta):
    """
    更新商品和商家的月售数量，自动处理跨月重置。
    delta: 正数为增加（下单），负数为减少（取消）
    """
    current_month = time.strftime('%Y-%m')

    # 更新商品月售
    p = query_one("SELECT monthly_sales, sales_month FROM product WHERE product_id = %s", (product_id,))
    if p:
        if p['sales_month'] != current_month:
            execute("UPDATE product SET monthly_sales = %s, sales_month = %s WHERE product_id = %s",
                    (max(0, delta), current_month, product_id))
        else:
            execute("UPDATE product SET monthly_sales = GREATEST(monthly_sales + %s, 0) WHERE product_id = %s",
                    (delta, product_id))

    # 更新商家月售
    m = query_one("SELECT monthly_sales, sales_month FROM merchant WHERE merchant_id = %s", (merchant_id,))
    if m:
        if m['sales_month'] != current_month:
            execute("UPDATE merchant SET monthly_sales = %s, sales_month = %s WHERE merchant_id = %s",
                    (max(0, delta), current_month, merchant_id))
        else:
            execute("UPDATE merchant SET monthly_sales = GREATEST(monthly_sales + %s, 0) WHERE merchant_id = %s",
                    (delta, merchant_id))
