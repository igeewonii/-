----------------------------------------------------------------------
--  外卖订单管理系统 - 10张数据表建表语句
--  数据库: online_food_order
--  导出时间: 2026-07-11
----------------------------------------------------------------------

CREATE DATABASE IF NOT EXISTS `online_food_order`
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;

USE `online_food_order`;


-- ############################################################
-- 第一部分: 用户与角色体系 (3张表)
-- ############################################################

----------------------------------------------------------------------
--  表1: `user` - 用户基础表
--  用途: 系统的认证入口，所有角色(顾客/商家/骑手/管理员)共享此表
----------------------------------------------------------------------
DROP TABLE IF EXISTS `user`;
CREATE TABLE `user` (
  `user_id` int NOT NULL AUTO_INCREMENT COMMENT '用户ID，主键，自增',
  `username` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '用户名，登录凭证，全局唯一',
  `password_hash` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '密码哈希值，bcrypt加密，不可逆',
  `nickname` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '昵称/显示名称，可重复',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '手机号，全局唯一',
  `email` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '邮箱，全局唯一',
  `role` enum('user','merchant','rider','admin') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'user' COMMENT '角色: user=顾客, merchant=商家, rider=骑手, admin=管理员',
  `status` tinyint(1) NOT NULL DEFAULT '1' COMMENT '账户状态: 0=禁用/锁定, 1=正常',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '注册时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '信息更新时间',
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `uk_username` (`username`),
  UNIQUE KEY `uk_phone` (`phone`),
  UNIQUE KEY `uk_email` (`email`),
  KEY `idx_role` (`role`),
  KEY `idx_status` (`status`),
  KEY `idx_role_status` (`role`,`status`)
) ENGINE=InnoDB AUTO_INCREMENT=52 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户表(统一管理普通用户/商家/管理员)';


----------------------------------------------------------------------
--  表2: `merchant` - 商家扩展表
--  用途: 存储商家专属信息，与 user 表 1:1 关联
----------------------------------------------------------------------
DROP TABLE IF EXISTS `merchant`;
CREATE TABLE `merchant` (
  `merchant_id` int NOT NULL AUTO_INCREMENT COMMENT '商家ID，主键',
  `user_id` int NOT NULL COMMENT '关联用户表ID，一对一关系',
  `merchant_name` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '店铺名称，显示给用户',
  `logo` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '店铺Logo图片URL',
  `description` text COLLATE utf8mb4_unicode_ci COMMENT '店铺简介/公告',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商家联系电话(可为座机)',
  `address` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商家实体地址',
  `business_hours` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT '09:00-22:00' COMMENT '营业时间(文本描述)',
  `min_order_amount` decimal(10,2) NOT NULL DEFAULT '15.00' COMMENT '最低起送金额，0表示无限制',
  `delivery_fee` decimal(10,2) NOT NULL DEFAULT '2.00' COMMENT '配送费',
  `rating` decimal(3,2) NOT NULL DEFAULT '5.00' COMMENT '综合评分(1.00~5.00)，触发器自动计算',
  `monthly_sales` int NOT NULL DEFAULT '0' COMMENT '本月销量，用于排行榜',
  `status` tinyint(1) NOT NULL DEFAULT '1' COMMENT '营业状态: 0=休息中, 1=营业中, 2=已关闭/注销',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '入驻时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '信息更新时间',
  `sales_month` varchar(7) COLLATE utf8mb4_unicode_ci DEFAULT '' COMMENT '销量月份 YYYY-MM',
  PRIMARY KEY (`merchant_id`),
  UNIQUE KEY `uk_user_id` (`user_id`),
  KEY `idx_merchant_name` (`merchant_name`),
  KEY `idx_rating` (`rating`),
  KEY `idx_status` (`status`),
  KEY `idx_monthly_sales` (`monthly_sales`),
  CONSTRAINT `fk_merchant_user` FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='商家信息表';


----------------------------------------------------------------------
--  表3: `rider` - 骑手扩展表
--  用途: 存储骑手专属信息，与 user 表 1:1 关联
----------------------------------------------------------------------
DROP TABLE IF EXISTS `rider`;
CREATE TABLE `rider` (
  `rider_id` int NOT NULL AUTO_INCREMENT COMMENT '骑手ID',
  `user_id` int NOT NULL COMMENT '关联用户ID',
  `real_name` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '骑手真实姓名',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '联系电话',
  `vehicle_type` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT '电动车' COMMENT '车辆类型: 电动车/摩托车/汽车',
  `status` enum('offline','online','busy') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'offline' COMMENT '状态: offline=离线, online=在线待接单, busy=配送中',
  `rating` decimal(3,2) NOT NULL DEFAULT '5.00' COMMENT '骑手评分',
  `total_orders` int NOT NULL DEFAULT '0' COMMENT '累计完成订单数',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '注册时间',
  PRIMARY KEY (`rider_id`),
  UNIQUE KEY `uk_rider_user` (`user_id`),
  CONSTRAINT `fk_rider_user` FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='骑手信息表';


-- ############################################################
-- 第二部分: 商品分类体系 (2张表)
-- ############################################################

----------------------------------------------------------------------
--  表4: `category` - 商品分类表(自引用)
--  用途: 通过 parent_id 自引用实现无限级分类
----------------------------------------------------------------------
DROP TABLE IF EXISTS `category`;
CREATE TABLE `category` (
  `category_id` int NOT NULL AUTO_INCREMENT COMMENT '分类ID，主键',
  `category_name` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '分类名称',
  `parent_id` int DEFAULT NULL COMMENT '父分类ID，NULL表示一级分类',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '同级排序序号，数值越小越靠前',
  `icon` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '分类图标URL',
  `status` tinyint(1) NOT NULL DEFAULT '1' COMMENT '状态: 0=禁用(隐藏), 1=正常',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`category_id`),
  UNIQUE KEY `uk_category_name_parent` (`category_name`,`parent_id`),
  KEY `idx_parent_id` (`parent_id`),
  KEY `idx_sort_order` (`sort_order`),
  KEY `idx_status` (`status`),
  CONSTRAINT `fk_category_parent` FOREIGN KEY (`parent_id`) REFERENCES `category` (`category_id`) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=16 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='商品分类表(无限级联)';


----------------------------------------------------------------------
--  表5: `product` - 商品表
--  用途: 存储所有商家的商品信息，支持上下架管理
----------------------------------------------------------------------
DROP TABLE IF EXISTS `product`;
CREATE TABLE `product` (
  `product_id` int NOT NULL AUTO_INCREMENT COMMENT '商品ID，主键',
  `merchant_id` int NOT NULL COMMENT '所属商家ID',
  `category_id` int DEFAULT NULL COMMENT '所属分类ID',
  `product_name` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '商品/菜品名称',
  `description` text COLLATE utf8mb4_unicode_ci COMMENT '商品描述/详情',
  `image` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商品主图URL',
  `price` decimal(10,2) NOT NULL COMMENT '当前售价(元)',
  `original_price` decimal(10,2) DEFAULT NULL COMMENT '原价/划线价(NULL表示无折扣)',
  `stock` int NOT NULL DEFAULT '0' COMMENT '当前库存数量(>=0)',
  `sales_count` int NOT NULL DEFAULT '0' COMMENT '累计销量(用于热销排行)',
  `specification` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '规格描述(如: 大份/小份, 中辣/微辣)',
  `status` tinyint(1) NOT NULL DEFAULT '1' COMMENT '状态: 0=下架, 1=上架, 2=售罄(自动)',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  `monthly_sales` int DEFAULT '0' COMMENT '本月销量',
  `sales_month` varchar(7) COLLATE utf8mb4_unicode_ci DEFAULT '' COMMENT '销量月份 YYYY-MM',
  PRIMARY KEY (`product_id`),
  KEY `idx_merchant_id` (`merchant_id`),
  KEY `idx_category_id` (`category_id`),
  KEY `idx_product_name` (`product_name`),
  KEY `idx_price` (`price`),
  KEY `idx_status` (`status`),
  KEY `idx_sales_count` (`sales_count`),
  KEY `idx_merchant_status` (`merchant_id`,`status`),
  KEY `idx_category_status` (`category_id`,`status`),
  FULLTEXT KEY `ft_product_name` (`product_name`),
  CONSTRAINT `fk_product_category` FOREIGN KEY (`category_id`) REFERENCES `category` (`category_id`) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT `fk_product_merchant` FOREIGN KEY (`merchant_id`) REFERENCES `merchant` (`merchant_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=55 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='商品/菜品表';


-- ############################################################
-- 第三部分: 订单核心体系 (3张表)
-- ############################################################

----------------------------------------------------------------------
--  表6: `order_info` - 订单主表
--  用途: 系统的核心表，承载完整订单生命周期，地址采用JSON快照
----------------------------------------------------------------------
DROP TABLE IF EXISTS `order_info`;
CREATE TABLE `order_info` (
  `order_id` int NOT NULL AUTO_INCREMENT COMMENT '订单ID(内部主键)',
  `order_no` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '订单编号(对外展示): 如 20260707143025XXXXXX',
  `user_id` int NOT NULL COMMENT '下单用户ID',
  `merchant_id` int NOT NULL COMMENT '商家ID',
  `rider_id` int DEFAULT NULL COMMENT '配送骑手ID',
  `address_snapshot` json NOT NULL COMMENT '收货地址JSON快照: {receiver_name,phone,province,city,district,detail}',
  `total_amount` decimal(10,2) NOT NULL COMMENT '订单商品总金额(sum of order_item.subtotal)',
  `actual_amount` decimal(10,2) NOT NULL COMMENT '实付金额 = total_amount - discount_amount',
  `delivery_fee` decimal(10,2) NOT NULL DEFAULT '0.00' COMMENT '配送费',
  `status` enum('pending','accepted','delivering','completed','cancelled') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'pending' COMMENT '订单状态: pending=待接单, accepted=已接单, delivering=配送中, completed=已完成, cancelled=已取消',
  `remark` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '用户备注(如: 不要辣, 多放葱)',
  `cancel_reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '取消原因',
  `delivered_at` datetime DEFAULT NULL COMMENT '送达/收货时间',
  `completed_at` datetime DEFAULT NULL COMMENT '订单完成时间(确认收货)',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '下单时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '状态更新时间',
  PRIMARY KEY (`order_id`),
  UNIQUE KEY `uk_order_no` (`order_no`),
  KEY `idx_user_id` (`user_id`),
  KEY `idx_merchant_id` (`merchant_id`),
  KEY `idx_status` (`status`),
  KEY `idx_user_status` (`user_id`,`status`),
  KEY `idx_merchant_status` (`merchant_id`,`status`),
  KEY `idx_created_at` (`created_at`),
  KEY `idx_rider_id` (`rider_id`),
  CONSTRAINT `fk_order_merchant` FOREIGN KEY (`merchant_id`) REFERENCES `merchant` (`merchant_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_order_user` FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=25 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='订单主表';


----------------------------------------------------------------------
--  表7: `order_item` - 订单明细表
--  用途: 存储每笔订单中的商品项，采用价格快照策略
----------------------------------------------------------------------
DROP TABLE IF EXISTS `order_item`;
CREATE TABLE `order_item` (
  `item_id` int NOT NULL AUTO_INCREMENT COMMENT '订单项ID，主键',
  `order_id` int NOT NULL COMMENT '所属订单ID',
  `product_id` int NOT NULL COMMENT '商品ID(用于关联统计，但商品可能已被删除)',
  `product_name` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '商品名称快照(下单时的名称)',
  `product_image` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商品图片快照',
  `price` decimal(10,2) NOT NULL COMMENT '下单时实际单价',
  `quantity` int NOT NULL DEFAULT '1' COMMENT '购买数量',
  `subtotal` decimal(10,2) NOT NULL COMMENT '小计 = price * quantity',
  PRIMARY KEY (`item_id`),
  KEY `idx_order_id` (`order_id`),
  KEY `idx_product_id` (`product_id`),
  CONSTRAINT `fk_item_order` FOREIGN KEY (`order_id`) REFERENCES `order_info` (`order_id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_item_product` FOREIGN KEY (`product_id`) REFERENCES `product` (`product_id`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=32 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='订单明细表';


----------------------------------------------------------------------
--  表8: `order_status_log` - 订单状态变更日志表(审计表)
--  用途: 只能追加不能修改，实现全链路追溯
----------------------------------------------------------------------
DROP TABLE IF EXISTS `order_status_log`;
CREATE TABLE `order_status_log` (
  `log_id` bigint NOT NULL AUTO_INCREMENT COMMENT '日志ID，主键',
  `order_id` int NOT NULL COMMENT '订单ID',
  `from_status` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '变更前状态(NULL表示新建)',
  `to_status` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '变更后状态',
  `operator_id` int DEFAULT NULL COMMENT '操作人用户ID(系统操作则为NULL)',
  `operator_role` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '操作人角色: user/merchant/admin/system',
  `remark` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '备注',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '变更时间',
  PRIMARY KEY (`log_id`),
  KEY `idx_order_id` (`order_id`),
  KEY `idx_created_at` (`created_at`),
  CONSTRAINT `fk_status_log_order` FOREIGN KEY (`order_id`) REFERENCES `order_info` (`order_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=106 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='订单状态变更日志表';


-- ############################################################
-- 第四部分: 收货地址体系 (1张表)
-- ############################################################

----------------------------------------------------------------------
--  表9: `user_address` - 收货地址表
--  用途: 支持多地址管理，下单时地址被JSON快照存入order_info
----------------------------------------------------------------------
DROP TABLE IF EXISTS `user_address`;
CREATE TABLE `user_address` (
  `address_id` int NOT NULL AUTO_INCREMENT COMMENT '地址ID，主键',
  `user_id` int NOT NULL COMMENT '所属用户ID',
  `receiver_name` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '收货人姓名',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '收货人联系电话',
  `province` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '省份/直辖市',
  `city` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '城市',
  `district` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '区/县',
  `detail_address` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '详细地址(街道/小区/门牌号)',
  `label` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '地址标签: 家/公司/学校/其他',
  `is_default` tinyint(1) NOT NULL DEFAULT '0' COMMENT '是否默认地址: 0=否, 1=是(每个用户最多一个默认)',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`address_id`),
  KEY `idx_user_id` (`user_id`),
  KEY `idx_user_default` (`user_id`,`is_default`),
  CONSTRAINT `fk_address_user` FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=20 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户收货地址表';


-- ############################################################
-- 第五部分: 订单评价体系 (1张表)
-- ############################################################

----------------------------------------------------------------------
--  表10: `order_rating` - 订单评价表
--  用途: 订单完成后可评价商家和骑手，双向评分，一单一评
----------------------------------------------------------------------
DROP TABLE IF EXISTS `order_rating`;
CREATE TABLE `order_rating` (
  `rating_id` int NOT NULL AUTO_INCREMENT COMMENT '评价ID，主键',
  `order_id` int NOT NULL COMMENT '关联订单ID',
  `user_id` int NOT NULL COMMENT '评价用户ID',
  `merchant_id` int NOT NULL COMMENT '被评商家ID',
  `rider_id` int DEFAULT NULL COMMENT '被评骑手ID，可为NULL',
  `merchant_rating` tinyint NOT NULL COMMENT '商家评分(1~5星)',
  `rider_rating` tinyint NOT NULL COMMENT '骑手评分(1~5星)',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '评价时间',
  PRIMARY KEY (`rating_id`),
  UNIQUE KEY `order_id` (`order_id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='订单评价表';
