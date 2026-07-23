-- ============================================================
-- 外卖订单管理系统 - 数据库精简脚本 v3
-- 目标: 删除所有未被 app.py 使用的存储过程/函数/视图/触发器/事件
-- 影响: 无 — app.py 全部使用原始 SQL, 不依赖这些对象
-- 保留: 9 张核心数据表 (user, merchant, rider, category, product, order_info, order_item, order_status_log, user_address)
-- ============================================================
USE online_food_order;

-- 第一步: 删除存储过程
DROP PROCEDURE IF EXISTS sp_place_order;
DROP PROCEDURE IF EXISTS sp_cancel_order;
DROP PROCEDURE IF EXISTS sp_confirm_delivery;
DROP PROCEDURE IF EXISTS sp_merchant_accept_order;
DROP PROCEDURE IF EXISTS sp_merchant_deliver_order;
DROP PROCEDURE IF EXISTS sp_search_products;

-- 第二步: 删除函数
DROP FUNCTION IF EXISTS fn_get_merchant_rating;

-- 第三步: 删除视图
DROP VIEW IF EXISTS v_order_detail;
DROP VIEW IF EXISTS v_merchant_dashboard;
DROP VIEW IF EXISTS v_daily_sales_report;
DROP VIEW IF EXISTS v_hot_products;

-- 第四步: 删除触发器

-- 第五步: 删除事件
DROP EVENT IF EXISTS evt_reset_monthly_sales;

-- ============================================================
-- 验证: 列出剩余对象
-- ============================================================
SELECT '=== 剩余表 ===' AS info;
SELECT TABLE_NAME, TABLE_COMMENT FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'online_food_order' AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;

SELECT '=== 清理完成 ===' AS result;
