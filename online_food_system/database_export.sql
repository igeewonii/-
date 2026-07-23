----------------------------------------------------------------------
--  外卖订单管理系统 - 完整数据库导出
--  数据库: online_food_order
--  服务器: 8.134.68.71:3306 (阿里云 MySQL 8.0)
--  用户: asd
--  导出时间: 2026-07-11
--
--  本文件包含:
--    1. 完整的建库语句
--    2. 10张表的建表语句(含字段注释、索引注释)
--    3. 全部数据的 INSERT 语句
--    4. 每张表的设计说明和业务注释
----------------------------------------------------------------------

-- ############################################################
-- 第零部分: 创建数据库
-- ############################################################
--
-- 字符集 utf8mb4: 支持 emoji + 全部 Unicode 字符(4字节)
-- 排序规则 utf8mb4_unicode_ci: 不区分大小写的 Unicode 排序
-- 存储引擎 InnoDB: 支持事务(ACID)、外键约束、行级锁

CREATE DATABASE IF NOT EXISTS `online_food_order`
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;

USE `online_food_order`;


-- ############################################################
-- 第一部分: 用户与角色体系
-- ############################################################
-- 包含表: user, merchant, rider
-- 设计理念: "一张用户表 + 角色专属扩展表"
--   - user 表: 统一认证入口，所有角色共享(用role字段区分)
--   - merchant 表: 商家专属信息(店铺名/评分/配送费等)
--   - rider 表:   骑手专属信息(真实姓名/交通工具/配送状态等)
--   - 关系: user 1:1 merchant, user 1:1 rider
--   - admin 和 customer(顾客)不需要扩展表，直接使用user表即可
-- ############################################################

----------------------------------------------------------------------
--  表名: `user`
--  用途: 用户基础表 —— 系统的认证入口，所有角色(顾客/商家/骑手/管理员)共享此表。通过 role 字段区分角色，merchant/rider 表通过 user_id 关联扩展信息。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
DROP TABLE IF EXISTS `user`;
CREATE TABLE `user` (
  `user_id` int NOT NULL AUTO_INCREMENT COMMENT '用户ID，主键，自增',
  `username` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '用户名，登录凭证，全局唯一',
  `password_hash` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '密码哈希值，bcrypt($2b$12$...) 加密，不可逆',
  `nickname` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '昵称/显示名称，可重复',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '手机号，全局唯一，可用于登录和找回密码',
  `email` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '邮箱，全局唯一，可用于通知',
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

-- ========== 字段详细说明 ==========
--   user_id                   -- 用户唯一ID，主键，自增
--   username                  -- 登录用户名，唯一，用于登录认证
--   password_hash             -- 密码哈希值(bcrypt加密)
--   nickname                  -- 显示昵称，用于页面展示
--   phone                     -- 手机号，唯一，可用于登录和找回密码
--   email                     -- 邮箱，唯一，可用于登录和找回密码
--   role                      -- 角色: admin=管理员, user=顾客, merchant=商家, rider=骑手
--   status                    -- 账户状态: 0=禁用(无法登录), 1=正常
--   created_at                -- 注册时间
--   updated_at                -- 最后更新时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引，聚簇索引，按 user_id 排序存储
--   uk_username               -- 唯一索引，加速登录时的用户名精确查找
--   uk_phone                  -- 唯一索引，防止手机号重复注册
--   uk_email                  -- 唯一索引，防止邮箱重复注册
--   idx_role                  -- 普通索引，加速按角色筛选(如管理员查所有商家)
--   idx_status                -- 普通索引，加速按状态筛选(如查所有禁用用户)
--   idx_role_status           -- 复合索引(role, status)，加速"查所有正常商家"这类组合查询

-- ========== 数据 (47 行) ==========
--   共47个用户: 3管理员 + 22顾客 + 16商家 + 6骑手

INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (1, 'admin', 'scrypt:32768:8:1$AtG3uBIBvOgtFPc5$c58da80a9ab58b5c85b918353078712cbc84ee80218e7de3c55fff7b3b0dd717ef8ca572482bf1f1c58b1f2cc13306aeb38afbd395b015a852247902055f373e', '系统管理员', '13800000001', 'admin@food.com', 'admin', 1, '2026-07-07 11:30:25', '2026-07-11 13:18:59');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (2, 'zhangsan', 'scrypt:32768:8:1$WvycgzTJ5T8CsNCc$58b5024f670c40420cac1a30adfbe08b5c6c9dd9f1fdd84d21c719de165cbbe87f2fd350168d7d347bb612f437eed74ade11b38c648783751af8956bfdb86bc9', '张三', '13800000002', 'zhangsan@qq.com', 'user', 1, '2026-07-07 11:30:25', '2026-07-11 13:18:59');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (3, 'lisi', 'scrypt:32768:8:1$jICv3gkQEQW5bGOH$a5b0df729ee621f60520ffa3c7e375bff1828ae74389c2740e5002306a8e36e4c4c04e5e806c818e3baf4fe2c500379d3922f3615a111fc2249c5dac9d008860', '李四', '13800000003', 'lisi@qq.com', 'user', 1, '2026-07-07 11:30:25', '2026-07-11 13:19:00');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (4, 'wangwu', 'scrypt:32768:8:1$YAIfRrSbC8QS4Xoq$77fd38131ea9ff454f8ce6625ba09dfb72370d721824a83a9992de78c2516dec270b0435a7a890bf6effb76d6559bc6c5ba91507cb34b5efb64492a28c74f4c1', '王五', '13800000004', 'wangwu@qq.com', 'user', 1, '2026-07-07 11:30:25', '2026-07-11 13:19:00');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (5, 'merchant_wang', 'scrypt:32768:8:1$qFjxIv0Sz8PQvbgw$e9b82a2327b6f1730237707b513666e7d5007528408fca44f5dd112a5d8021f6a6aac3e9774cb8a5dfef15072679372ddfeb78289d3919373ddaadb3d3389be0', '老王餐饮', '13800000010', 'wang@food.com', 'merchant', 1, '2026-07-07 11:30:25', '2026-07-11 13:19:01');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (6, 'merchant_li', 'scrypt:32768:8:1$n4nJ5EgGGWE4B6nm$1ecd4479935492e2978bdf08e91e2c96508d6730769962aaea4ca5822a7d7398500a943d4f3a765ffbdedcb220cdc933347ebfb2ed370051349025af2f4cb17a', '小李快餐', '13800000011', 'li@food.com', 'merchant', 1, '2026-07-07 11:30:25', '2026-07-11 13:19:02');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (7, 'merchant_zhao', 'scrypt:32768:8:1$63sTQS9fdpHwusUd$b727443958616ed2d69cf7c92b76c126414d9318aed871960f3385f1d8552895464fc1da7c40a50458b13aabc9d0416d27148e42ba0447e98e785ece3cd51e30', '赵姐甜品', '13800000012', 'zhao@food.com', 'merchant', 1, '2026-07-07 11:30:25', '2026-07-11 13:19:02');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (8, 'zhaoliu', 'scrypt:32768:8:1$QJmbbC199dcBUD4U$cf4188d0fb50b3c8e49c82b7e158fd4149e5f95ec39837c16f1a53fa473b7835569d4d7efc66d22e384d0838842dd957781fc2364410c24e69322c38003e88a0', '赵六', '13800000005', 'zhaoliu@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:03');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (9, 'sunqi', 'scrypt:32768:8:1$sQ0agHHWZ2M5FoPG$b28dfe765d630b2c34a15155a589d3873aae7052638b7871a5b44213410275e29f62ffc2726db86a64bd232cbbef0f943217cdd53039670ea66fd9017a0484ac', '孙七', '13800000006', 'sunqi@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:03');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (10, 'zhouba', 'scrypt:32768:8:1$JDKqpwroH05IpvR7$3b676513d90980e626bc69eceb4f3c30b15689a1d57674011d2ee5d8a091538ca2e09b7bca5f73b75923e25d4f21406d6595d00df2588a5c6e5e5f7e3c323d1a', '周八', '13800000007', 'zhouba@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:03');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (11, 'wujiu', 'scrypt:32768:8:1$qrwqnICr9BKZvLNa$b9d10ed6eb28cfee1102405e86566590ce950b70ea9c276818b971fce52154c037b882a067d334914eff05323bc031f030a52b17295312e54bd143deb480bc00', '吴九', '13800000008', 'wujiu@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:04');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (12, 'zhengshi', 'scrypt:32768:8:1$5LJlpMP8GUnyfJst$bbf0d2c377f495d5db78d4ea000b9b794bd58dea632d82ae6b3b9508dff35cb14b4f12aec1d7bfadb05d2d0dbe8b2400486556428f762d7a728e47a7ba1d025e', '郑十', '13800000009', 'zhengshi@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:04');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (13, 'xiaoming', 'scrypt:32768:8:1$20XnugN5Xu6R50uB$dc8aeb35f786c8502b076a2bf44801f7132cab940ecf8a482b28da0149c450eaaf71f489ffa2654cddce232b381521bdec36acf198c6245b3ce69a47766b06d4', '小明', '13800000013', 'xiaoming@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:05');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (14, 'xiaohong', 'scrypt:32768:8:1$ol34OaCDdkGbDxhg$82a77654e88a663dbe56ba884caf588a20e81c37e3f7abef9dbb35d0c7aa74c21876e910bbbae772794b0aee500e126f0e07029926ce7bf70740aa8829dcef39', '小红', '13800000014', 'xiaohong@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:05');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (15, 'dapeng', 'scrypt:32768:8:1$4z2XIKGdColhhbqE$7e46da73d9fbafe0b884296f3bfc34fa2792501f1ac28f5e15b994f020d576a1fdfbec86db539fcc6220b8e3b2b5392dae0de932b9d0d94dc95b4d0341b277ee', '大鹏', '13800000015', 'dapeng@qq.com', 'user', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:05');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (16, 'merchant_chen', 'scrypt:32768:8:1$VEi53thUfj8pkhr1$4330cf2b30ee0eef4a5027354056142c47b3d49660730318333d1a39e22863e37ff81ca1855ceaa0f36f5db98af4166d7434d4f0f3237a39f41ad1b52c677f8f', '陈记烧烤', '13800000020', 'chen@food.com', 'merchant', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:06');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (17, 'merchant_yang', 'scrypt:32768:8:1$HkiMKAbWcAUbE2wH$3f1785a47ec28eaad01dc43c6063f1735f7fe1475f2f265a025e58c9729a6b7569931f8b3068d73305b53176e180e1920781d186017c730bb5957dd7e146835a', '杨姐面馆', '13800000021', 'yang@food.com', 'merchant', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:06');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (18, 'merchant_huang', 'scrypt:32768:8:1$AkNf7uAkv3dpjPuv$70a0d71ae9be94b8de25687f4c8c6ee790ea31e91b34ba84bc300f5499947079d262f34c461e93598e3a6d1156ead9a0e273bd0d88e1d758b64a30f3a208d8d6', '黄氏卤味', '13800000022', 'huang@food.com', 'merchant', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:07');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (19, 'merchant_zhou', 'scrypt:32768:8:1$y3ro0Vclrg0jt9sX$ecccf371433cb39dfe25a8aa4042c3c9093cf6b96336883a4066333a3475842c52b46ba348348e695b9d23f2221dcef95290c73abeba13183a2505fa2c599085', '周记炒饭', '13800000023', 'zhou2@food.com', 'merchant', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:07');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (20, 'merchant_ma', 'scrypt:32768:8:1$alVA2xV1V26Cb7dD$4bb8e1b4fc304dac8fa8f20d606ac06e24d9f1b6cb5d6e159f0265a40600d1fe773a72208cd61d046ae58bba3eb4b71c45ee2ccfe0ef1dd72689563bac4d57b3', '马师傅牛肉面', '13800000024', 'ma@food.com', 'merchant', 1, '2026-07-07 11:47:54', '2026-07-11 13:19:07');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (21, 'rider_liu', 'scrypt:32768:8:1$3ZZOi1b66dfuIED9$294319c1eda65b09b9dc10a24afeb34f8ea7f8ec0b036a6d2ef3ae0619983426696c273ea7e73445ad11a6314955c4b63d547edd2bc7d97195491761342a5d4d', '刘骑手', '13800000030', 'rider_liu@food.com', 'rider', 1, '2026-07-07 11:55:05', '2026-07-11 13:19:08');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (22, 'rider_zhang', 'scrypt:32768:8:1$GVWSfCDEBv3IHZl3$1e1038b3252fe0e18fb172ba371bc8aab09e59144605e2b05464f4e78be03371c5511e0257beabe836a87aca5ecaecafb54328fead2815aca828e358bac1191d', '张骑手', '13800000031', 'rider_zhang@food.com', 'rider', 1, '2026-07-07 11:55:05', '2026-07-11 13:19:08');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (23, 'rider_wang', 'scrypt:32768:8:1$YrJnFZwsyiYjI4Bs$073e3e0934ed066521f024571d7e399d8ec4756d99d3ba72f30365e3be7d98994004762dba7e76f31b5a6654c1ac77288fa31a2d329f9ed679edda58055fab27', '王骑手', '13800000032', 'rider_wang@food.com', 'rider', 1, '2026-07-07 11:55:05', '2026-07-11 13:19:08');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (24, '159753', 'scrypt:32768:8:1$KcBCnBXxSI3gvH4x$d4f247bd5e7595905776bdefbba9b7fd6e3b81106c656a0e6d8be0b22f25de98742412e2fa8b764f418a4c5041e9d4915b51c57f9fe23c0717a3a91ed4c2b399', '123456', '', NULL, 'user', 1, '2026-07-07 12:01:24', '2026-07-11 13:19:09');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (26, '753951', 'scrypt:32768:8:1$lRVQHWqw1R5SBzFN$a5330731ececf468c9ecee0a5e7570b4822b7a8129d1e924a1f55163ee6478d85795e475cc4fc859dcb5ff44df36359cd6c9c198f01a1d6c08b54c48e8aacabe', '陈氏烧鸭', '16144566654', NULL, 'user', 1, '2026-07-07 12:03:27', '2026-07-11 13:19:09');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (28, '999', 'scrypt:32768:8:1$yHBgX17lufOPyGva$fc27152fdd1a4fb918f457d3fe93d7dfd5a6921a77b21b6ff846500546c3414685b6331fd2024e014e8b5071fd92b3c501ba6856f476deaf0bcbebe303a9bd15', '999', '999999999', NULL, 'user', 0, '2026-07-07 12:05:33', '2026-07-11 13:19:09');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (29, '666', 'scrypt:32768:8:1$bTfTrH1YkjELXSg7$3f127b66251a5acdf6b026d9f7d30d782928b4eb72aae05d4f472150204dbc1828d1867c47c9d6d234fcd74628f6a943ded0cb0212961d6e851b8e708a8c6d69', '666', '666666', NULL, 'merchant', 1, '2026-07-07 12:06:45', '2026-07-11 13:19:10');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (30, '888', 'scrypt:32768:8:1$wjbdjuLorFvCgZcr$45220179acba947ad0b28bc5a8a1e98c99f3fa31e15b2834de570f2ab6d96b2020ce1bc4526ef82c0d038bf6808e1220268ac1c75139689326d7cf0f1a1def42', '888', '888888', NULL, 'rider', 1, '2026-07-07 12:08:41', '2026-07-11 13:19:10');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (31, '777', 'scrypt:32768:8:1$tLB1IzTNmOcoc1W9$57dfd6a314a34dc26d9731c1224284d1aab8e01613fb7158783dce296fe688c69931f0e061594549b06a1f05bc764318075a370201aabeb12a39bc2778680618', 'c罗', '7777777', NULL, 'merchant', 1, '2026-07-07 13:17:51', '2026-07-11 13:19:10');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (32, 'test_addr_user', 'scrypt:32768:8:1$Qf3U2TpzzYEKRqGe$6190e64692e6b767b28f300374ed18303ff85d71ab9f2b09e63c9a292b18777e07c762646c2665ef21094c5da42b6c910de7adece2aa91de66fc7af52a356601', '测试地址', '13900000001', NULL, 'user', 1, '2026-07-07 13:22:47', '2026-07-11 13:19:11');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (33, 'newadmin', 'scrypt:32768:8:1$cx2INX1dHscYCgyP$c6bcab5e293bccaff3fdb9e5eff20113349b1acd0e7add63480e6aec805cf4273dc054986b094c6e44982789d282fcf96ff2293bf0002b1098744c1c7375f15e', '新管理员', '13800009999', NULL, 'admin', 1, '2026-07-07 13:47:39', '2026-07-11 13:19:11');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (34, '111', 'scrypt:32768:8:1$jXi8aTTucoadZ0mG$6f4331dbbe2e06a2df889f8089fb994ceb020f042dbe175d6feab0184486996584100e0d80d80fec18664b829a400910bd0b76a17e0e2979b58f8f48d9ce5e7c', '111', '1111111111', NULL, 'admin', 1, '2026-07-07 13:48:14', '2026-07-11 13:19:11');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (35, '554', 'scrypt:32768:8:1$3oMyfO0x9NRlnBQw$fc933a695faec04d8bcc70caa514b8649500d08a5fa5ae97d59e86be0072b7074f69b776d1a81b3acaf95b6cb2a16eaf500eeff100dc2078256854faea7d95b2', '2112', '23232341', NULL, 'merchant', 1, '2026-07-07 21:37:25', '2026-07-11 13:19:12');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (36, '123', 'scrypt:32768:8:1$ASZxO5JlPfoFZckl$21a416605097f08ca9dfb09bab35f5994e1393ed0767b9191317046fbf562ff26f76ee765d8fafd0066c4de5ca6dcfd3847f0185e2a5bc978e782d87cbe1a4a1', '147', '123', NULL, 'user', 1, '2026-07-08 10:39:07', '2026-07-11 13:19:12');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (37, '西红柿好热', 'scrypt:32768:8:1$zP8bBK2M5dFFqoNO$6b9b2eca8c8913298da15a78d7cce0f941bf18a7a5f2a15e78f76e7897b85edf88fc78d8f4f0aeb0014eeecd6ae6670c5c1bc69b32d1c33c192f8a85e5510d08', '西红柿好热', '13990544361', NULL, 'user', 0, '2026-07-08 11:21:03', '2026-07-11 13:19:12');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (38, '333', 'scrypt:32768:8:1$TfDHP2TTsA2GKbEr$df56b55ed6948cbb6b9b8a3af4f86c178ea34aa4ff69335432f4b1f108f91ace4cc01c88204b5776a87ef80143f9d400b13c46b27ed86afbcffaf9c17401f11f', '333', '33333333', NULL, 'user', 1, '2026-07-08 11:24:56', '2026-07-11 13:19:13');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (39, '555', 'scrypt:32768:8:1$lXa3JbQO4tqKZVgY$0c0412f758c3805f94add5615bd474515467c03e02c8c9f2e5f6dd1eee8bef4bd61873ab6e53f3c8c8e99a5fbb04b4ebcde156def48fda8b0702708b4a9428c0', '55244', '5555555555', NULL, 'user', 0, '2026-07-08 14:50:22', '2026-07-11 13:19:13');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (41, 'wsz', 'scrypt:32768:8:1$SgayWPDzMBVE0qYO$74fcd72f51f9e183204e346c24bc0ba0ed4d21de57c7852340335e35601b0b9d6bbe0fa665ef173a1aa08c320c29582ab4886780f87af50954b4d5ee6dc11271', 'wsz', '123456', NULL, 'merchant', 1, '2026-07-09 10:58:48', '2026-07-11 13:19:13');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (42, 'qwe', 'scrypt:32768:8:1$5BCc6AWCl5Lkro6w$727210917a5378f1ae6ffdbec12de4189f91f7f7dfa7fe5d24bd74f677492ff4b317b73dfaa1216c94fe92a2b067c1b642cdafb3487505577597c28ea624a1b8', 'qwe', '1245467632', NULL, 'user', 1, '2026-07-09 11:26:50', '2026-07-11 13:19:14');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (44, '159', 'scrypt:32768:8:1$H7ZCqpcx76SI4Bs1$6d9790fb7e880be4542bb017f85cf1c9200a15e840efcb67f959d24c782f8489cba391c661931375bebaf10097bef73283501cbb99c0ade5a5b41b0d0a29fec1', '159', '159195811654', NULL, 'user', 1, '2026-07-09 11:29:23', '2026-07-11 13:19:14');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (45, '1', 'scrypt:32768:8:1$8sriFXr0Qz08drKT$b535fba231e31be6e6eee89678bbec3834106401ed0d25caebea08b85196e2505f3e5ef1e4ea23c0a6b687932bc99173e2e19445cc758b49ef093da6b5ea9023', 'w', '1', NULL, 'merchant', 1, '2026-07-09 11:29:26', '2026-07-11 13:19:15');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (46, '951', 'scrypt:32768:8:1$0du7l3Eg4rYXNbBo$a6078e68f894a9964c64bba4168814972da7ea8e0345d8ada48183409df47158d0ee95f2cb9a269a4f96b2fbcf34bd0f3ede8b611b90b20a84c75c85390f6e6e', '951', '1594984', NULL, 'user', 1, '2026-07-09 11:29:49', '2026-07-11 13:19:15');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (47, '125', 'scrypt:32768:8:1$xGAKbnTJgOa8mCAb$f932a3cbb6613580b90badd9abe7ec85230bc004bc1e87728197f9a748956d556d8b8654e12cf54875f5fa67e4d98391b1fd89fb9e68a6653e0729eaf88c1822', '125', '1231665446854', NULL, 'merchant', 1, '2026-07-09 11:30:14', '2026-07-11 13:19:15');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (48, '12', 'scrypt:32768:8:1$wljuTsJ3wn7HAccu$e04af7ee603e50adc05c2fa015e26634ed59707ec70fbed6f89480e0cf0a52b525968d31c52e2c54fb980b8985eac5e38fa221f1b313f1912c55bb08e4204dd7', '12', '12', NULL, 'merchant', 1, '2026-07-09 11:30:52', '2026-07-11 13:19:16');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (49, 'asd', 'scrypt:32768:8:1$XcSrafgd3KhBi7ii$425f5bb25f35d0b6c97ab518f1e52d4b765440ce6e1ede48ea351ed1ccb6f45c2b044a2ad43fcbe8c11fb5e2715bf4804a53e723701957a50bb08c6cb9acdc7f', 'asd', '134522', NULL, 'merchant', 0, '2026-07-09 11:32:01', '2026-07-11 13:19:16');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (50, '1234', 'scrypt:32768:8:1$0UylKsMBP9BgbNU7$398314c5c484745eced44c2dacfeba3905a6ad0abe0c6fcea40502d1966ee8b3add7db4dd930c7994e12c586fc741b8be5411287dc209941486cd705c3141905', '1234', '1235', NULL, 'rider', 1, '2026-07-09 11:43:52', '2026-07-11 13:19:16');
INSERT INTO `user` (`user_id`, `username`, `password_hash`, `nickname`, `phone`, `email`, `role`, `status`, `created_at`, `updated_at`) VALUES (51, 'zxc', 'scrypt:32768:8:1$ehwB5gQwtcCEsUyC$8ec42c1605708f544dd91d64d856c6ca4a5372be63fc712d9012a3c91a5e60ce869ca480e75cbaf468362f129f8ce8e7ee098611099633c98a5c1f6b7ad8aeec', 'zxc', '12143435', NULL, 'rider', 1, '2026-07-09 13:00:45', '2026-07-11 13:19:17');


----------------------------------------------------------------------
--  表名: `merchant`
--  用途: 商家扩展表 —— 存储商家专属信息。与 user 表 1:1 关联(user_id)，用户注册时选择"商家"角色自动创建此记录。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
DROP TABLE IF EXISTS `merchant`;
CREATE TABLE `merchant` (
  `merchant_id` int NOT NULL AUTO_INCREMENT COMMENT '商家ID，主键',
  `user_id` int NOT NULL COMMENT '关联用户表ID，一对一关系',
  `merchant_name` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL COMMENT '店铺名称，显示给用户',
  `logo` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '店铺Logo图片URL',
  `description` text COLLATE utf8mb4_unicode_ci COMMENT '店铺简介/公告',
  `phone` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商家联系电话(可为座机)',
  `address` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL COMMENT '商家实体地址',
  `business_hours` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT '09:00-22:00' COMMENT '营业时间(文本描述，如"09:00-21:00")',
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

-- ========== 字段详细说明 ==========
--   merchant_id               -- 商家ID，主键，自增
--   user_id                   -- 关联 user 表，1:1 关系，UNIQUE 保证一个用户只能开一家店
--   merchant_name             -- 店铺名称，显示给顾客
--   logo                      -- 店铺Logo图片URL
--   description               -- 店铺简介，展示在商家详情页
--   phone                     -- 店铺联系电话
--   address                   -- 店铺实体地址
--   business_hours            -- 营业时间，如 09:00-22:00
--   min_order_amount          -- 最低起送价(元)，订单商品总价低于此金额不可下单
--   delivery_fee              -- 配送费(元)，下单时计入实付金额
--   rating                    -- 综合评分(1.00~5.00)，来自订单评价
--   monthly_sales             -- 月售单数，每月自动重置
--   status                    -- 营业状态: 0=休息, 1=营业中, 2=关闭
--   created_at                -- 入驻时间
--   updated_at                -- 最后更新时间
--   sales_month               -- 月售统计月份(YYYY-MM)，用于判断是否跨月重置

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   uk_user_id                -- 唯一索引，保证 merchant 与 user 严格 1:1
--   idx_status                -- 普通索引，加速按营业状态筛选
--   idx_rating                -- 普通索引，加速按评分排序(如首页推荐高分商家)
--   idx_monthly_sales         -- 普通索引，加速按销量排序(如热销榜)

-- ========== 数据 (16 行) ==========
--   共16个商家，其中8个有真实商品数据，8个为测试商家

INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (1, 5, '老王餐饮', NULL, '十年老店，主打家常菜，食材新鲜，干净卫生，味道正宗', '13800000010', 'XX大学美食街A区101号', '09:00-21:00', '15.00', '2.00', '4.67', 5, 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (2, 6, '小李快餐', NULL, '快餐简餐，出餐迅速，价格实惠，适合学生党和上班族', '13800000011', 'XX大学美食街B区205号', '10:00-22:00', '10.00', '2.00', '4.50', 2, 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (3, 7, '赵姐甜品', NULL, '手工甜品饮品，主打珍珠奶茶、双皮奶、杨枝甘露，每日新鲜制作', '13800000012', 'XX大学美食街C区308号', '11:00-22:00', '8.00', '2.00', '5.00', 6, 1, '2026-07-07 11:30:25', '2026-07-09 21:24:41', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (4, 16, '陈记烧烤', NULL, '炭火烧烤，秘制酱料，夜宵首选！羊肉串、鸡翅、烤鱼应有尽有', '13800000020', 'XX大学美食街D区101号', '16:00-02:00', '15.00', '2.00', '4.80', 0, 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (5, 17, '杨姐面馆', NULL, '手工拉面、刀削面、重庆小面，汤鲜面筋道，吃了一次想第二次', '13800000021', 'XX大学美食街D区202号', '07:00-21:00', '15.00', '2.00', '4.80', 0, 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (6, 18, '黄氏卤味', NULL, '正宗潮汕卤水，卤鹅、卤鸭、卤猪蹄，每日新鲜现卤，干净卫生', '13800000022', 'XX大学美食街E区103号', '10:00-22:00', '15.00', '2.00', '4.80', 0, 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (7, 19, '周记炒饭', NULL, '猛火快炒，粒粒分明，蛋炒饭、扬州炒饭、牛肉炒饭，简单却不平凡', '13800000023', 'XX大学美食街E区205号', '10:00-22:00', '15.00', '2.00', '4.80', 0, 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (8, 20, '马师傅牛肉面', NULL, '二十年拉面老师傅，汤底熬制8小时，面条筋道爽滑，正宗兰州风味', '13800000024', 'XX大学美食街F区108号', '06:00-21:00', '15.00', '2.00', '4.80', 0, 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (9, 29, '666的店铺', NULL, NULL, '666666', NULL, '09:00-22:00', '0.00', '2.00', '4.00', 48, 1, '2026-07-07 12:06:45', '2026-07-09 13:04:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (10, 31, 'c罗的店铺', NULL, NULL, '7777777', NULL, '09:00-22:00', '0.00', '2.00', '5.00', 0, 1, '2026-07-07 13:17:51', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (11, 35, '2112的店铺', NULL, NULL, '23232341', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-07 21:37:25', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (12, 41, 'wsz的店铺', NULL, NULL, '123456', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-09 10:58:48', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (13, 45, 'w的店铺', NULL, NULL, '1', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-09 11:29:26', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (14, 47, '125的店铺', NULL, NULL, '1231665446854', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-09 11:30:14', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (15, 48, '12的店铺', NULL, NULL, '12', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-09 11:30:53', '2026-07-09 12:35:29', '2026-07');
INSERT INTO `merchant` (`merchant_id`, `user_id`, `merchant_name`, `logo`, `description`, `phone`, `address`, `business_hours`, `min_order_amount`, `delivery_fee`, `rating`, `monthly_sales`, `status`, `created_at`, `updated_at`, `sales_month`) VALUES (16, 49, 'asd的店铺', NULL, NULL, '134522', NULL, '09:00-22:00', '15.00', '2.00', '5.00', 0, 1, '2026-07-09 11:32:02', '2026-07-09 12:35:29', '2026-07');


----------------------------------------------------------------------
--  表名: `rider`
--  用途: 骑手扩展表 —— 存储骑手专属信息。与 user 表 1:1 关联(user_id)，接单后状态自动切换(online -> busy -> online)。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   rider_id                  -- 骑手ID，主键，自增
--   user_id                   -- 关联 user 表，1:1 关系
--   real_name                 -- 骑手真实姓名(不同于昵称)
--   phone                     -- 联系电话
--   vehicle_type              -- 交通工具: 电动车/摩托车/汽车
--   status                    -- 骑手状态: offline=离线, online=在线(可接单), busy=配送中
--   rating                    -- 骑手评分(1.00~5.00)
--   total_orders              -- 累计完成订单数
--   created_at                -- 注册时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   uk_user_id                -- 唯一索引，保证 rider 与 user 严格 1:1
--   idx_status                -- 普通索引，加速查找所有在线骑手(可接订单池展示)
--   idx_rating                -- 普通索引，加速按评分排序

-- ========== 数据 (6 行) ==========
--   共6个骑手，状态包括 online/busy/offline

INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (1, 21, '刘强', '13800000030', '电动车', 'online', '5.00', 2, '2026-07-07 11:55:05');
INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (2, 22, '张伟', '13800000031', '摩托车', 'online', '5.00', 0, '2026-07-07 11:55:05');
INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (3, 23, '王磊', '13800000032', '电动车', 'online', '5.00', 0, '2026-07-07 11:55:05');
INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (4, 30, '888', '888888', '电动车', 'online', '5.00', 9, '2026-07-07 12:08:42');
INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (5, 50, '1234', '1235', '电动车', 'offline', '5.00', 0, '2026-07-09 11:43:53');
INSERT INTO `rider` (`rider_id`, `user_id`, `real_name`, `phone`, `vehicle_type`, `status`, `rating`, `total_orders`, `created_at`) VALUES (6, 51, 'zxc', '12143435', '电动车', 'online', '3.00', 2, '2026-07-09 13:00:46');


-- ############################################################
-- 第二部分: 商品分类体系
-- ############################################################
-- 包含表: category, product
-- 设计理念: 自引用分类树 + 商品归属
--   - category 表: 通过 parent_id 自引用实现无限级分类
--   - product 表: 每个商品属于一个商家和一个分类
--   - 关系: category 1:N product, merchant 1:N product
-- ############################################################

----------------------------------------------------------------------
--  表名: `category`
--  用途: 商品分类表(自引用) —— 支持无限级分类。parent_id 指向自身实现父子层级，NULL 表示顶级分类。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   category_id               -- 分类ID，主键，自增
--   category_name             -- 分类名称，如"主食""饮品""盖浇饭"
--   parent_id                 -- 父分类ID，自引用外键，NULL=顶级分类(如"主食")，非NULL=子分类(如"盖浇饭"的parent_id指向"主食")
--   sort_order                -- 同级排序序号，数值越小越靠前
--   icon                      -- 分类图标URL
--   status                    -- 状态: 0=禁用(隐藏该分类及子分类), 1=启用
--   created_at                -- 创建时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   uk_category_name_parent   -- 唯一索引(category_name, parent_id)，防止同一父级下出现同名子分类
--   idx_parent_id             -- 普通索引，加速查询某个父分类下的所有子分类
--   idx_sort_order            -- 普通索引，加速按排序序号排序
--   idx_status                -- 普通索引，加速按状态筛选

-- ========== 数据 (15 行) ==========
--   共15个分类: 4个顶级(主食/小吃/饮品/甜品) + 11个子分类

INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (1, '主食', NULL, 1, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (2, '小吃', NULL, 2, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (3, '饮品', NULL, 3, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (4, '甜品', NULL, 4, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (5, '盖浇饭', 1, 1, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (6, '面食', 1, 2, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (7, '炒菜', 1, 3, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (8, '炸鸡', 2, 1, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (9, '烧烤', 2, 2, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (10, '小食', 2, 3, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (11, '奶茶', 3, 1, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (12, '果汁', 3, 2, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (13, '咖啡', 3, 3, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (14, '蛋糕', 4, 1, NULL, 1, '2026-07-07 11:30:25');
INSERT INTO `category` (`category_id`, `category_name`, `parent_id`, `sort_order`, `icon`, `status`, `created_at`) VALUES (15, '冰淇淋', 4, 2, NULL, 1, '2026-07-07 11:30:25');


----------------------------------------------------------------------
--  表名: `product`
--  用途: 商品表 —— 存储所有商家的商品信息。库存与销量联动(下单扣库存+增销量，取消回滚)，支持上下架管理。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   product_id                -- 商品ID，主键，自增
--   merchant_id               -- 所属商家ID，外键关联 merchant
--   category_id               -- 所属分类ID，外键关联 category
--   product_name              -- 商品名称，用于展示和搜索
--   description               -- 商品描述(详细介绍)
--   image                     -- 商品图片URL
--   price                     -- 当前售价(元)，DECIMAL保证金额精度
--   original_price            -- 原价(元)，用于展示划线价/折扣
--   stock                     -- 当前库存，下单扣减，取消回滚，不能小于0
--   sales_count               -- 累计销量(从上线至今)
--   specification             -- 规格说明，如"大份/小份""500g"
--   status                    -- 商品状态: 0=下架(顾客不可见), 1=上架(正常售卖), 2=售罄
--   created_at                -- 创建时间
--   updated_at                -- 最后更新时间
--   monthly_sales             -- 月销量，每月自动重置
--   sales_month               -- 月销统计月份(YYYY-MM)

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   idx_merchant_id           -- 普通索引，加速查某商家的所有商品
--   idx_category_id           -- 普通索引，加速查某分类下的所有商品
--   idx_product_name          -- 普通索引，加速按商品名精确/前缀搜索
--   idx_price                 -- 普通索引，加速按价格排序/筛选
--   idx_status                -- 普通索引，加速按上架/下架状态筛选
--   idx_sales_count           -- 普通索引，加速按销量排序(热销榜)
--   idx_merchant_status       -- 复合索引(merchant_id, status)，加速"查某商家所有上架商品"
--   idx_category_status       -- 复合索引(category_id, status)，加速"查某分类下所有上架商品"
--   ft_product_name           -- 全文索引(FULLTEXT)，支持商品名模糊搜索(如搜"酸菜鱼"匹配"老坛酸菜鱼")

-- ========== 数据 (54 行) ==========
--   共54件商品，分布在16个商家，价格区间约8~88元

INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (1, 1, 5, '红烧肉盖浇饭', '精选五花肉，慢炖两小时，肥而不腻，配香喷喷白米饭', NULL, '18.00', '22.00', 49, 329, '大份/小份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 2, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (2, 1, 5, '宫保鸡丁盖浇饭', '嫩滑鸡丁搭配酥脆花生，微辣鲜香，下饭神器', NULL, '16.00', NULL, 40, 256, '大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (3, 1, 5, '鱼香肉丝盖浇饭', '经典川味鱼香肉丝，酸甜微辣，回味无穷', NULL, '15.00', '17.00', 45, 189, '大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (4, 1, 6, '牛肉拉面', '手工现拉面条，精选牛腱子肉，汤底浓郁鲜香', NULL, '15.00', NULL, 30, 412, '大碗/小碗', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 1, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (5, 1, 6, '炸酱面', '老北京风味炸酱面，酱香浓郁，配黄瓜丝豆芽', NULL, '12.00', '14.00', 35, 167, '大碗', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (6, 1, 7, '番茄炒蛋', '家常番茄炒蛋，酸甜可口，营养均衡', NULL, '10.00', NULL, 60, 520, '小份/大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 1, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (7, 1, 7, '青椒肉丝', '嫩滑肉丝配鲜脆青椒，简单美味', NULL, '14.00', NULL, 45, 201, '小份/大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 1, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (8, 1, 7, '麻婆豆腐', '正宗川味麻婆豆腐，麻辣鲜香，嫩滑入味', NULL, '12.00', NULL, 50, 143, '小份/大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (9, 2, 5, '鸡排饭', '整块大鸡排，外酥里嫩，配米饭和时蔬', NULL, '15.00', '18.00', 40, 389, '大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 1, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (10, 2, 5, '卤肉饭', '台式卤肉饭，卤汁浓郁，搭配卤蛋', NULL, '13.00', NULL, 35, 275, '大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (11, 2, 8, '香辣炸鸡翅', '外焦里嫩，香辣可口，6只装', NULL, '12.00', NULL, 51, 455, '6只/10只', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (12, 2, 8, '鸡米花', '一口一个，酥脆美味，追剧必备', NULL, '10.00', NULL, 55, 534, '小份/大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 1, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (13, 2, 8, '黄金鸡块', '酥脆外皮包裹嫩滑鸡肉，5块装', NULL, '9.00', NULL, 60, 312, '5块/10块', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (14, 2, 10, '薯条', '现炸金黄薯条，外酥里软，配番茄酱', NULL, '8.00', NULL, 71, 288, '中份/大份', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (15, 3, 11, '黑糖珍珠奶茶', '经典台式黑糖珍珠，Q弹有嚼劲，奶茶丝滑', NULL, '10.00', '12.00', 98, 680, '中杯/大杯', 1, '2026-07-07 11:30:25', '2026-07-09 21:24:41', 3, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (16, 3, 11, '抹茶拿铁', '日式抹茶搭配鲜奶，清新淡雅', NULL, '12.00', NULL, 80, 234, '中杯/大杯', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (17, 3, 12, '鲜榨橙汁', '当季新鲜甜橙现榨，纯天然零添加', NULL, '10.00', NULL, 81, 455, '中杯/大杯', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (18, 3, 12, '西瓜汁', '新鲜西瓜鲜榨，夏日消暑必备', NULL, '8.00', '10.00', 60, 389, '中杯/大杯', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (19, 3, 14, '芒果千层蛋糕', '多层薄饼皮夹鲜奶油和芒果，口感丰富', NULL, '22.00', '28.00', 20, 98, '1块/6寸', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (20, 3, 15, '香草冰淇淋', '马达加斯加香草荚制作，口感浓郁丝滑', NULL, '15.00', NULL, 45, 167, '单球/双球', 1, '2026-07-07 11:30:25', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (21, 4, 9, '羊肉串(10串)', '草原羊肉，炭火烤制，肥瘦相间，香而不膻', NULL, '25.00', '30.00', 80, 567, '10串/20串', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (22, 4, 9, '烤鸡翅(5只)', '秘制奥尔良腌料，外焦里嫩，一口爆汁', NULL, '15.00', NULL, 60, 432, '5只/10只', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (23, 4, 9, '烤茄子', '整根茄子炭烤，配蒜蓉小米辣，烧烤店必点', NULL, '8.00', NULL, 45, 345, '一份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (24, 4, 9, '烤生蚝(6只)', '新鲜湛江生蚝，蒜蓉粉丝蒸烤，鲜美多汁', NULL, '22.00', '28.00', 30, 289, '6只/12只', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (25, 4, 9, '烤鱼(草鱼)', '活鱼现杀现烤，配豆芽豆腐金针菇，适合2-3人', NULL, '38.00', NULL, 15, 123, '约500g', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (26, 5, 6, '重庆小面', '正宗重庆风味，麻辣鲜香，红油飘香，巴适得板', NULL, '12.00', '14.00', 80, 623, '二两/三两', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (27, 5, 6, '红烧牛肉面', '大块牛腩慢炖4小时，汤头浓郁，面条筋道', NULL, '18.00', NULL, 50, 478, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (28, 5, 6, '担担面', '四川传统名小吃，芝麻酱配肉末，拌一拌满口香', NULL, '10.00', NULL, 65, 345, '二两/三两', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (29, 5, 6, '刀削面(油泼)', '山西刀削面，面叶宽厚筋道，泼上热油滋啦响', NULL, '13.00', '15.00', 45, 234, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (30, 5, 6, '三鲜面', '虾仁+鱿鱼+瘦肉，清淡鲜美，汤头回甘', NULL, '16.00', NULL, 40, 167, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (31, 6, 10, '卤水拼盘', '卤鹅+卤鸭+卤猪肉三拼，蘸蒜泥醋，潮汕味道', NULL, '28.00', '35.00', 35, 289, '小份/大份', 0, '2026-07-07 11:47:54', '2026-07-11 14:23:40', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (32, 6, 10, '卤猪蹄(整只)', '文火慢卤3小时，胶原蛋白满满，软烂入味，入口即化', NULL, '22.00', NULL, 25, 198, '1只/半只', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (33, 6, 10, '卤鸭脖(5根)', '微辣卤香，追剧唠嗑神器，越啃越香', NULL, '12.00', '15.00', 50, 412, '5根/10根', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (34, 6, 10, '卤蛋(3个)', '卤汁渗透蛋黄，香气浓郁，下饭神仙搭配', NULL, '5.00', NULL, 100, 567, '3个/6个', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (35, 6, 5, '卤肉饭', '卤汁浇饭配卤蛋卤豆腐，潮汕人的碳水快乐', NULL, '15.00', '18.00', 45, 345, '大份/小份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (36, 7, 5, '蛋炒饭', '粒粒分明，蛋香四溢，最简单也最见功力', NULL, '8.00', NULL, 100, 823, '大份/小份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (37, 7, 5, '扬州炒饭', '虾仁+火腿+青豆+鸡蛋，料足味美，炒饭界顶流', NULL, '15.00', '18.00', 70, 678, '大份/小份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (38, 7, 5, '牛肉炒饭', '嫩滑牛肉配蛋炒饭，黑胡椒调味，肉食爱好者福音', NULL, '16.00', NULL, 55, 456, '大份/小份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (39, 7, 5, '腊肠炒饭', '广东皇上皇腊肠，甜咸适中，炒出焦香锅气', NULL, '12.00', '14.00', 60, 234, '大份/小份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (40, 8, 6, '兰州牛肉面', '一清二白三红四绿五黄，汤清面筋，正宗兰州味', NULL, '16.00', '18.00', 60, 756, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (41, 8, 6, '番茄牛肉面', '酸甜番茄汤底配炖牛肉，浓郁鲜香，老少皆宜', NULL, '18.00', NULL, 50, 389, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (42, 8, 6, '酸菜牛肉面', '老坛酸菜配嫩牛肉，酸爽开胃，嗦面停不下来', NULL, '15.00', NULL, 55, 267, '大碗/小碗', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (43, 8, 5, '牛肉泡馍', '西北风味，掰馍泡汤，配大片牛肉，扎实顶饱', NULL, '20.00', '25.00', 30, 145, '1份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (44, 1, 7, '红烧排骨', '精选猪小排，酱汁浓郁，肉质酥烂，下饭绝配', NULL, '22.00', '26.00', 35, 234, '小份/大份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (45, 1, 7, '酸辣土豆丝', '爽脆土豆丝，酸辣开胃，家常菜第一名', NULL, '8.00', NULL, 80, 678, '小份/大份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (46, 1, 7, '糖醋里脊', '外酥里嫩，酸甜可口，色香味俱全', NULL, '20.00', NULL, 40, 312, '小份/大份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (47, 2, 8, '香辣鸡腿堡', '整块鸡腿肉，香辣酥脆，配生菜沙拉酱', NULL, '14.00', '16.00', 45, 456, '1个', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (48, 2, 8, '奥尔良烤鸡腿', '奥尔良风味烤制，皮脆肉嫩，一口下去汁水四溢', NULL, '12.00', NULL, 50, 389, '1只/2只', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (49, 2, 10, '洋葱圈', '金黄酥脆洋葱圈，配甜辣酱，好吃到停不下来', NULL, '8.00', NULL, 60, 234, '小份/大份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (50, 3, 14, '杨枝甘露', '芒果+西柚+西米+椰浆，港式经典甜品，酸甜消暑', NULL, '16.00', '18.00', 37, 348, '中杯/大杯', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 3, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (51, 3, 14, '双皮奶', '顺德传统双皮奶，奶香浓郁，入口顺滑，甜而不腻', NULL, '12.00', NULL, 35, 198, '一份', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (52, 3, 11, '椰椰芒芒', '椰奶+芒果+脆波波，热带风情，夏日必喝', NULL, '15.00', '17.00', 50, 287, '中杯/大杯', 1, '2026-07-07 11:47:54', '2026-07-09 12:35:29', 0, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (53, 9, 1, '陈氏烧鸭', '', NULL, '16.00', NULL, 2, 48, NULL, 1, '2026-07-07 12:07:52', '2026-07-09 12:59:37', 48, '2026-07');
INSERT INTO `product` (`product_id`, `merchant_id`, `category_id`, `product_name`, `description`, `image`, `price`, `original_price`, `stock`, `sales_count`, `specification`, `status`, `created_at`, `updated_at`, `monthly_sales`, `sales_month`) VALUES (54, 10, 8, '中氏烧鸡', '', NULL, '27.00', NULL, 20, 0, NULL, 1, '2026-07-07 13:18:41', '2026-07-09 12:35:29', 0, '2026-07');


-- ############################################################
-- 第三部分: 订单核心体系
-- ############################################################
-- 包含表: order_info, order_item, order_status_log
-- 设计理念: 订单主表 + 明细 + 状态审计
--   - order_info:       订单主表，记录状态/金额/地址快照
--   - order_item:       订单明细，采用价格快照(防商家改价)
--   - order_status_log: 审计日志，每次状态变更不可篡改
--   - 关系: order_info 1:N order_item, order_info 1:N order_status_log
--   - 订单状态机: pending -> accepted -> delivering -> completed
--                   |          |            |
--                   +----------+------------+--> cancelled
-- ############################################################

----------------------------------------------------------------------
--  表名: `order_info`
--  用途: 订单主表 —— 系统的核心表，承载完整订单生命周期。记录订单状态流转、金额、地址快照，通过 order_status_log 表追溯每一次状态变更。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   order_id                  -- 订单内部ID，主键，自增
--   order_no                  -- 订单号(对外展示): 时间戳14位(YYYYMMDDHHmmss) + 随机数6位，如 20260711083045123456
--   user_id                   -- 下单用户ID，外键关联 user
--   merchant_id               -- 接单商家ID，外键关联 merchant
--   rider_id                  -- 配送骑手ID，可为NULL(尚未分配骑手)，无外键约束(骑手被删不影响订单)
--   address_snapshot          -- 收货地址JSON快照，JSON类型存储。结构: {receiver_name, phone, province, city, district, detail}
--   total_amount              -- 商品总金额(商品单价 x 数量之和)
--   actual_amount             -- 实付金额 = total_amount + delivery_fee
--   delivery_fee              -- 配送费(元)，下单时从 merchant.delivery_fee 快照
--   status                    -- 订单状态: pending=待接单, accepted=已接单, delivering=配送中, completed=已完成, cancelled=已取消
--   remark                    -- 用户备注，如"不要辣""请放门口"
--   cancel_reason             -- 取消原因，取消订单时填写
--   delivered_at              -- 送达时间(骑手点送达/用户确认收货)
--   completed_at              -- 完成时间
--   created_at                -- 下单时间
--   updated_at                -- 最后更新时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   uk_order_no               -- 唯一索引，加速按订单号精确查找
--   idx_user_id               -- 普通索引，加速查某用户的所有订单
--   idx_merchant_id           -- 普通索引，加速查某商家的所有订单
--   idx_status                -- 普通索引，加速按状态筛选(如骑手查所有 accepted 订单)
--   idx_user_status           -- 复合索引(user_id, status)，加速"某用户的所有待接单订单"
--   idx_merchant_status       -- 复合索引(merchant_id, status)，加速"某商家的所有pending订单"
--   idx_created_at            -- 普通索引，加速按时间排序(如最近订单)
--   idx_rider_id              -- 普通索引，加速查某骑手的所有配送单

-- ========== 数据 (23 行) ==========
--   共23单: 16已完成 + 5已取消 + 2待接单

INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (1, '20260701001', 2, 1, 1, '{\"city\": \"XX市\", \"phone\": \"13800000002\", \"detail\": \"XX大学学生宿舍1号楼301室\", \"district\": \"XX区\", \"province\": \"XX省\", \"receiver_name\": \"张三\"}', '28.00', '28.00', '0.00', 'completed', NULL, NULL, NULL, '2026-07-01 12:30:00', '2026-07-01 11:58:00', '2026-07-07 18:00:32');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (2, '20260703001', 3, 1, 1, '{\"city\": \"XX市\", \"phone\": \"13800000003\", \"detail\": \"XX大学学生宿舍2号楼501室\", \"district\": \"XX区\", \"province\": \"XX省\", \"receiver_name\": \"李四\"}', '30.00', '30.00', '0.00', 'completed', NULL, NULL, NULL, '2026-07-03 12:50:00', '2026-07-03 12:10:00', '2026-07-07 18:00:32');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (3, '20260705001', 2, 2, 1, '{\"city\": \"XX市\", \"phone\": \"13800000002\", \"detail\": \"XX大学学生宿舍1号楼301室\", \"district\": \"XX区\", \"province\": \"XX省\", \"receiver_name\": \"张三\"}', '22.00', '22.00', '0.00', 'completed', NULL, NULL, NULL, '2026-07-05 19:00:00', '2026-07-05 18:25:00', '2026-07-07 18:00:32');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (4, '20260706001', 4, 2, NULL, '{\"city\": \"XX市\", \"phone\": \"13800000004\", \"detail\": \"XX大学学生宿舍3号楼102室\", \"district\": \"XX区\", \"province\": \"XX省\", \"receiver_name\": \"王五\"}', '20.00', '20.00', '0.00', 'cancelled', NULL, '管理员取消', NULL, NULL, '2026-07-06 11:55:00', '2026-07-08 15:15:03');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (5, '20260707001', 2, 3, 1, '{\"city\": \"XX市\", \"phone\": \"13800000002\", \"detail\": \"XX大学学生宿舍1号楼301室\", \"district\": \"XX区\", \"province\": \"XX省\", \"receiver_name\": \"张三\"}', '20.00', '20.00', '0.00', 'cancelled', NULL, '管理员强制取消', NULL, NULL, '2026-07-07 10:28:00', '2026-07-08 15:15:55');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (6, '20260707133749787861', 24, 9, 1, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '144.00', '144.00', '0.00', 'completed', NULL, NULL, '2026-07-08 08:43:37', '2026-07-08 08:43:37', '2026-07-07 13:38:04', '2026-07-08 08:43:37');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (7, '20260707153854574332', 24, 3, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '26.00', '29.00', '3.00', 'completed', NULL, NULL, '2026-07-07 15:54:52', '2026-07-07 15:54:52', '2026-07-07 15:39:09', '2026-07-07 15:54:52');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (8, '20260707153856999072', 24, 3, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '26.00', '29.00', '3.00', 'completed', NULL, NULL, '2026-07-07 15:54:55', '2026-07-07 15:54:55', '2026-07-07 15:39:11', '2026-07-07 15:54:55');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (9, '20260707153939355280', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '16.00', '0.00', 'completed', NULL, NULL, '2026-07-07 15:46:28', '2026-07-07 15:46:28', '2026-07-07 15:39:54', '2026-07-07 15:46:28');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (10, '20260707154145208290', 2, 1, 4, '{\"city\": \"杭州市\", \"phone\": \"13912345678\", \"detail\": \"文三路138号\", \"district\": \"西湖区\", \"province\": \"浙江省\", \"receiver_name\": \"张三地址测试\"}', '18.00', '20.00', '2.00', 'completed', NULL, NULL, '2026-07-07 15:49:27', '2026-07-07 15:49:27', '2026-07-07 15:42:00', '2026-07-07 15:49:27');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (11, '20260707154359658252', 2, 9, 4, '{\"city\": \"杭州市\", \"phone\": \"13912345678\", \"detail\": \"文三路138号\", \"district\": \"西湖区\", \"province\": \"浙江省\", \"receiver_name\": \"张三地址测试\"}', '32.00', '32.00', '0.00', 'completed', NULL, NULL, '2026-07-07 15:53:08', '2026-07-07 15:53:08', '2026-07-07 15:44:14', '2026-07-07 15:53:08');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (12, '20260707154504824481', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '16.00', '0.00', 'completed', NULL, NULL, '2026-07-07 15:53:12', '2026-07-07 15:53:12', '2026-07-07 15:45:18', '2026-07-07 15:53:12');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (13, '20260707154752157468', 2, 9, 1, '{\"city\": \"杭州市\", \"phone\": \"13912345678\", \"detail\": \"文三路138号\", \"district\": \"西湖区\", \"province\": \"浙江省\", \"receiver_name\": \"张三地址测试\"}', '16.00', '18.00', '2.00', 'completed', NULL, NULL, '2026-07-07 15:48:15', '2026-07-07 15:48:15', '2026-07-07 15:48:07', '2026-07-07 15:48:15');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (14, '20260707175156718534', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '18.00', '2.00', 'completed', NULL, NULL, '2026-07-07 17:53:35', '2026-07-07 17:53:35', '2026-07-07 17:51:56', '2026-07-07 17:53:35');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (15, '20260708084817502144', 24, 9, NULL, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '18.00', '2.00', 'cancelled', NULL, '用户主动取消', NULL, NULL, '2026-07-08 08:48:17', '2026-07-08 08:48:24');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (16, '20260708085113170985', 24, 9, NULL, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '18.00', '2.00', 'cancelled', NULL, '商家取消订单', NULL, NULL, '2026-07-08 08:51:13', '2026-07-08 08:58:15');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (17, '20260708090506999031', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '18.00', '2.00', 'completed', NULL, NULL, '2026-07-08 09:06:05', '2026-07-08 09:06:05', '2026-07-08 09:05:06', '2026-07-08 09:06:05');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (18, '20260708091201563869', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '16.00', '18.00', '2.00', 'cancelled', NULL, '骑手取消配送', NULL, NULL, '2026-07-08 09:12:01', '2026-07-08 09:12:50');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (19, '20260708151126291775', 24, 9, 4, '{\"city\": \"11市\", \"phone\": \"111222333\", \"detail\": \"111号111\", \"district\": \"11区\", \"province\": \"11省\", \"receiver_name\": \"111\"}', '480.00', '482.00', '2.00', 'completed', NULL, NULL, '2026-07-08 15:12:24', '2026-07-08 15:12:24', '2026-07-08 15:11:28', '2026-07-08 15:12:24');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (21, '20260709113039720570', 42, 3, NULL, '{\"city\": \"台北市\", \"phone\": \"213145464\", \"detail\": \"333\", \"district\": \"XX区\", \"province\": \"台湾省\", \"receiver_name\": \"qwe\"}', '16.00', '18.00', '2.00', 'pending', NULL, NULL, NULL, NULL, '2026-07-09 11:30:40', '2026-07-09 11:30:40');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (22, '20260709123652792388', 42, 9, 6, '{\"city\": \"台北市\", \"phone\": \"213145464\", \"detail\": \"333\", \"district\": \"XX区\", \"province\": \"台湾省\", \"receiver_name\": \"qwe\"}', '16.00', '18.00', '2.00', 'completed', NULL, NULL, '2026-07-09 13:01:15', '2026-07-09 13:01:15', '2026-07-09 12:36:52', '2026-07-09 13:01:15');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (23, '20260709125936242246', 42, 9, 6, '{\"city\": \"台北市\", \"phone\": \"213145464\", \"detail\": \"333\", \"district\": \"XX区\", \"province\": \"台湾省\", \"receiver_name\": \"qwe\"}', '16.00', '18.00', '2.00', 'completed', NULL, NULL, '2026-07-09 13:01:19', '2026-07-09 13:01:19', '2026-07-09 12:59:36', '2026-07-09 13:01:19');
INSERT INTO `order_info` (`order_id`, `order_no`, `user_id`, `merchant_id`, `rider_id`, `address_snapshot`, `total_amount`, `actual_amount`, `delivery_fee`, `status`, `remark`, `cancel_reason`, `delivered_at`, `completed_at`, `created_at`, `updated_at`) VALUES (24, '20260709212439354954', 42, 3, NULL, '{\"city\": \"台北市\", \"phone\": \"213145464\", \"detail\": \"333\", \"district\": \"XX区\", \"province\": \"台湾省\", \"receiver_name\": \"qwe\"}', '10.00', '12.00', '2.00', 'pending', NULL, NULL, NULL, NULL, '2026-07-09 21:24:40', '2026-07-09 21:24:40');


----------------------------------------------------------------------
--  表名: `order_item`
--  用途: 订单明细表 —— 存储每笔订单中的商品项。采用价格快照策略: 存储下单时的 product_name 和 price，商家后续改价/删商品不影响历史订单。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   item_id                   -- 明细ID，主键，自增
--   order_id                  -- 所属订单ID，外键关联 order_info
--   product_id                -- 商品ID，外键关联 product，可为NULL(商品被删除后保留快照)
--   product_name              -- 商品名快照 —— 下单时从 product.product_name 复制，永久保留
--   product_image             -- 商品图片快照 —— 下单时从 product.image 复制
--   price                     -- 单价快照 —— 下单时从 product.price 复制，DECIMAL保证精度
--   quantity                  -- 购买数量
--   subtotal                  -- 小计 = price x quantity

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   idx_order_id              -- 普通索引，加速查某订单的所有明细项
--   idx_product_id            -- 普通索引，加速统计某商品的销量(用于热销排行)

-- ========== 数据 (30 行) ==========
--   共30条明细，平均每单约1.3件商品

INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (1, 1, 1, '红烧肉盖浇饭', NULL, '18.00', 1, '18.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (2, 1, 6, '番茄炒蛋', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (3, 2, 4, '牛肉拉面', NULL, '15.00', 1, '15.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (4, 2, 7, '青椒肉丝', NULL, '15.00', 1, '15.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (5, 3, 9, '鸡排饭', NULL, '15.00', 1, '15.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (6, 3, 12, '鸡米花', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (7, 4, 11, '香辣炸鸡翅', NULL, '12.00', 1, '12.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (8, 4, 14, '薯条', NULL, '8.00', 1, '8.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (9, 5, 15, '黑糖珍珠奶茶', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (10, 5, 17, '鲜榨橙汁', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (11, 6, 53, '陈氏烧鸭', NULL, '16.00', 9, '144.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (12, 7, 50, '杨枝甘露', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (13, 7, 15, '黑糖珍珠奶茶', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (14, 8, 50, '杨枝甘露', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (15, 8, 15, '黑糖珍珠奶茶', NULL, '10.00', 1, '10.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (16, 9, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (17, 10, 1, '红烧肉盖浇饭', NULL, '18.00', 1, '18.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (18, 11, 53, '陈氏烧鸭', NULL, '16.00', 2, '32.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (19, 12, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (20, 13, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (21, 14, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (22, 15, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (23, 16, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (24, 17, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (25, 18, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (26, 19, 53, '陈氏烧鸭', NULL, '16.00', 30, '480.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (28, 21, 50, '杨枝甘露', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (29, 22, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (30, 23, 53, '陈氏烧鸭', NULL, '16.00', 1, '16.00');
INSERT INTO `order_item` (`item_id`, `order_id`, `product_id`, `product_name`, `product_image`, `price`, `quantity`, `subtotal`) VALUES (31, 24, 15, '黑糖珍珠奶茶', NULL, '10.00', 1, '10.00');


----------------------------------------------------------------------
--  表名: `order_status_log`
--  用途: 订单状态变更日志(审计表) —— 记录每次状态变更的完整审计信息。只能追加不能修改，是实现全链路追溯的基石。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   log_id                    -- 日志ID，主键，自增(BIGINT防止溢出)
--   order_id                  -- 关联订单ID，外键关联 order_info
--   from_status               -- 变更前状态，NULL 表示新建订单
--   to_status                 -- 变更后状态: pending/accepted/delivering/completed/cancelled
--   operator_id               -- 操作人ID(对应 user 表)
--   operator_role             -- 操作人角色: user/merchant/rider/admin
--   remark                    -- 备注说明，如"商家已接单""用户取消订单"
--   created_at                -- 操作时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   idx_order_id              -- 普通索引，加速查某订单的所有状态变更日志
--   idx_created_at            -- 普通索引，加速按时间范围查询审计日志
--   idx_operator              -- 复合索引(operator_id, operator_role)，加速查某人操作过的所有订单

-- ========== 数据 (103 行) ==========
--   共103条日志，23单平均每单约4.5次状态变更(完整生命周期约4步: 下单->接单->配送->完成)

INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (1, 1, NULL, 'pending_payment', 2, 'user', '用户提交订单', '2026-07-01 11:58:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (2, 1, 'pending_payment', 'pending', 2, 'user', '余额支付成功', '2026-07-01 12:00:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (3, 1, 'pending', 'accepted', 5, 'merchant', '商家已接单', '2026-07-01 12:05:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (4, 1, 'accepted', 'delivering', 5, 'merchant', '商家已发货', '2026-07-01 12:15:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (5, 1, 'delivering', 'completed', 2, 'user', '用户确认收货', '2026-07-01 12:30:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (6, 2, NULL, 'pending_payment', 3, 'user', '用户提交订单', '2026-07-03 12:10:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (7, 2, 'pending_payment', 'pending', 3, 'user', '余额支付成功', '2026-07-03 12:15:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (8, 2, 'pending', 'accepted', 5, 'merchant', '商家已接单', '2026-07-03 12:20:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (9, 2, 'accepted', 'delivering', 5, 'merchant', '商家已发货', '2026-07-03 12:30:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (10, 2, 'delivering', 'completed', 3, 'user', '用户确认收货', '2026-07-03 12:50:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (11, 3, NULL, 'pending_payment', 2, 'user', '用户提交订单', '2026-07-05 18:25:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (12, 3, 'pending_payment', 'pending', 2, 'user', '余额支付成功', '2026-07-05 18:30:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (13, 3, 'pending', 'accepted', 6, 'merchant', '商家已接单', '2026-07-05 18:35:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (14, 3, 'accepted', 'delivering', 6, 'merchant', '商家已发货', '2026-07-05 18:45:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (15, 3, 'delivering', 'completed', 2, 'user', '用户确认收货', '2026-07-05 19:00:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (16, 4, NULL, 'pending_payment', 4, 'user', '用户提交订单', '2026-07-06 11:55:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (17, 4, 'pending_payment', 'pending', 4, 'user', '余额支付成功', '2026-07-06 12:00:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (18, 4, 'pending', 'accepted', 6, 'merchant', '商家已接单', '2026-07-06 12:05:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (19, 4, 'accepted', 'delivering', 6, 'merchant', '商家已发货', '2026-07-06 12:20:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (20, 5, NULL, 'pending_payment', 2, 'user', '用户提交订单', '2026-07-07 10:28:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (21, 5, 'pending_payment', 'pending', 2, 'user', '余额支付成功', '2026-07-07 10:30:00');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (22, 6, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 13:38:06');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (23, 6, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 13:39:27');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (24, 5, 'pending', 'accepted', 7, 'merchant', '商家已接单', '2026-07-07 13:43:08');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (25, 5, 'accepted', 'accepted', 7, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 13:43:09');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (26, 5, 'accepted', 'delivering', 21, 'rider', '骑手已接单，正在配送', '2026-07-07 13:43:11');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (27, 7, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 15:39:11');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (28, 8, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 15:39:13');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (29, 9, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 15:39:55');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (30, 10, NULL, 'pending', 2, 'user', '用户提交订单', '2026-07-07 15:42:02');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (31, 10, 'pending', 'accepted', 5, 'merchant', '商家已接单', '2026-07-07 15:42:04');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (32, 9, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 15:43:17');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (33, 11, NULL, 'pending', 2, 'user', '用户提交订单', '2026-07-07 15:44:16');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (34, 11, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 15:44:18');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (35, 12, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 15:45:20');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (36, 12, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 15:45:53');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (37, 12, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:45:59');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (38, 11, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:46:02');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (39, 9, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:46:04');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (40, 9, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:46:23');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (41, 9, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:46:28');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (42, 13, NULL, 'pending', 2, 'user', '用户提交订单', '2026-07-07 15:48:09');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (43, 13, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 15:48:11');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (44, 13, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:48:12');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (45, 13, 'accepted', 'delivering', 21, 'rider', '骑手已接单，正在配送', '2026-07-07 15:48:14');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (46, 13, 'delivering', 'completed', 21, 'rider', '骑手已送达', '2026-07-07 15:48:15');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (47, 10, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:49:24');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (48, 10, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:49:27');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (49, 12, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:52:30');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (50, 11, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:52:33');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (51, 11, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:52:58');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (52, 12, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:53:06');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (53, 11, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:53:09');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (54, 12, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:53:12');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (55, 8, 'pending', 'accepted', 7, 'merchant', '商家已接单', '2026-07-07 15:54:24');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (56, 7, 'pending', 'accepted', 7, 'merchant', '商家已接单', '2026-07-07 15:54:26');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (57, 8, 'accepted', 'accepted', 7, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:54:28');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (58, 7, 'accepted', 'accepted', 7, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 15:54:31');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (59, 7, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:54:44');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (60, 8, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 15:54:49');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (61, 7, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:54:52');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (62, 8, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 15:54:55');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (63, 14, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-07 17:51:57');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (64, 14, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-07 17:53:18');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (65, 14, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-07 17:53:21');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (66, 14, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-07 17:53:32');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (67, 14, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-07 17:53:36');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (68, 6, 'delivering', 'completed', 24, 'user', '用户确认收货', '2026-07-08 08:43:37');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (69, 15, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-08 08:48:17');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (70, 15, 'pending', 'cancelled', 24, 'user', '用户主动取消', '2026-07-08 08:48:24');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (71, 16, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-08 08:51:13');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (72, 16, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-08 08:53:28');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (73, 16, 'accepted', 'cancelled', 29, 'merchant', '商家取消订单', '2026-07-08 08:58:15');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (74, 17, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-08 09:05:06');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (75, 17, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-08 09:05:21');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (76, 17, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-08 09:05:23');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (77, 17, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-08 09:05:42');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (78, 17, 'delivering', 'completed', 24, 'user', '用户确认收货', '2026-07-08 09:06:05');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (79, 18, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-08 09:12:02');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (80, 18, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-08 09:12:24');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (81, 18, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-08 09:12:26');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (82, 18, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-08 09:12:31');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (83, 18, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-08 09:12:40');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (84, 18, 'delivering', 'cancelled', 30, 'rider', '骑手取消配送', '2026-07-08 09:12:50');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (85, 19, NULL, 'pending', 24, 'user', '用户提交订单', '2026-07-08 15:11:29');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (86, 19, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-08 15:12:04');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (87, 19, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-08 15:12:07');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (88, 19, 'accepted', 'delivering', 30, 'rider', '骑手已接单，正在配送', '2026-07-08 15:12:18');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (89, 19, 'delivering', 'completed', 30, 'rider', '骑手已送达', '2026-07-08 15:12:24');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (90, 4, 'pending', 'cancelled', 34, 'admin', '管理员取消', '2026-07-08 15:15:04');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (91, 5, 'delivering', 'cancelled', 34, 'admin', '管理员强制取消', '2026-07-08 15:15:55');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (94, 21, NULL, 'pending', 42, 'user', '用户提交订单', '2026-07-09 11:30:41');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (95, 22, NULL, 'pending', 42, 'user', '用户提交订单', '2026-07-09 12:36:54');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (96, 23, NULL, 'pending', 42, 'user', '用户提交订单', '2026-07-09 12:59:38');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (97, 23, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-09 13:00:11');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (98, 22, 'pending', 'accepted', 29, 'merchant', '商家已接单', '2026-07-09 13:00:14');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (99, 23, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-09 13:00:16');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (100, 22, 'accepted', 'accepted', 29, 'merchant', '商家备货完成，等待骑手接单', '2026-07-09 13:00:19');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (101, 22, 'accepted', 'delivering', 51, 'rider', '骑手已接单，正在配送', '2026-07-09 13:01:07');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (102, 23, 'accepted', 'delivering', 51, 'rider', '骑手已接单，正在配送', '2026-07-09 13:01:11');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (103, 22, 'delivering', 'completed', 51, 'rider', '骑手已送达', '2026-07-09 13:01:15');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (104, 23, 'delivering', 'completed', 51, 'rider', '骑手已送达', '2026-07-09 13:01:19');
INSERT INTO `order_status_log` (`log_id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_role`, `remark`, `created_at`) VALUES (105, 24, NULL, 'pending', 42, 'user', '用户提交订单', '2026-07-09 21:24:42');


-- ############################################################
-- 第四部分: 收货地址体系
-- ############################################################
-- 包含表: user_address
-- 设计理念: 多地址管理 + 下单时JSON快照
--   - 每个用户可以有多个收货地址(家/公司/学校等)
--   - 最多一个默认地址
--   - 下单时地址序列化为JSON存入 order_info.address_snapshot
--   - 用户后续修改地址不影响历史订单
-- ############################################################

----------------------------------------------------------------------
--  表名: `user_address`
--  用途: 收货地址表 —— 存储用户的配送地址。支持多地址、默认地址，下单时地址被JSON快照存入 order_info.address_snapshot。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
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

-- ========== 字段详细说明 ==========
--   address_id                -- 地址ID，主键，自增
--   user_id                   -- 所属用户ID，外键关联 user
--   receiver_name             -- 收货人姓名
--   phone                     -- 收货人联系电话
--   province                  -- 省
--   city                      -- 市
--   district                  -- 区
--   detail_address            -- 详细地址(街道/门牌号)
--   label                     -- 地址标签: 家/公司/学校 等
--   is_default                -- 是否默认地址: 0=否, 1=是(每个用户最多一个默认地址)
--   created_at                -- 创建时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   idx_user_id               -- 普通索引，加速查某用户的所有地址
--   idx_user_default          -- 复合索引(user_id, is_default)，加速查某用户的默认地址

-- ========== 数据 (17 行) ==========
--   共17条地址，分布在多个用户

INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (1, 2, '张三', '13800000002', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍1号楼301室', '宿舍', 0, '2026-07-07 11:30:25');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (2, 2, '张三', '13800000002', 'XX省', 'XX市', 'XX区', 'XX路XX小区5栋202室', '家', 0, '2026-07-07 11:30:25');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (3, 3, '李四', '13800000003', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍2号楼501室', '宿舍', 1, '2026-07-07 11:30:25');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (4, 4, '王五', '13800000004', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍3号楼102室', '宿舍', 1, '2026-07-07 11:30:25');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (5, 8, '赵六', '13800000005', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍4号楼201室', '宿舍', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (6, 9, '孙七', '13800000006', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍5号楼303室', '宿舍', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (7, 10, '周八', '13800000007', 'XX省', 'XX市', 'XX区', 'XX花园小区3栋1102室', '家', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (8, 11, '吴九', '13800000008', 'XX省', 'XX市', 'XX区', 'XX大学教师公寓7栋501室', '家', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (9, 12, '郑十', '13800000009', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍1号楼602室', '宿舍', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (10, 13, '小明', '13800000013', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍2号楼205室', '宿舍', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (11, 14, '小红', '13800000014', 'XX省', 'XX市', 'XX区', 'XX大学学生宿舍6号楼1201室', '宿舍', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (12, 15, '大鹏', '13800000015', 'XX省', 'XX市', 'XX区', 'XX路翰林苑8栋302', '家', 1, '2026-07-07 11:47:54');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (13, 32, '测试员', '13811112222', '北京市', '北京市', '海淀区', '中关村大街1号', '公司', 1, '2026-07-07 13:22:48');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (14, 2, '张三地址测试', '13912345678', '浙江省', '杭州市', '西湖区', '文三路138号', '宿舍', 1, '2026-07-07 13:26:45');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (16, 39, '233', '13528336746', 'XX省', 'XX市', 'XX区', '55555', '', 1, '2026-07-08 14:51:16');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (18, 24, '111', '11111111', 'XX111省', 'XX111市', 'XX111区', '111111', '', 0, '2026-07-09 11:07:39');
INSERT INTO `user_address` (`address_id`, `user_id`, `receiver_name`, `phone`, `province`, `city`, `district`, `detail_address`, `label`, `is_default`, `created_at`) VALUES (19, 42, 'qwe', '213145464', '台湾省', '台北市', 'XX区', '333', '', 1, '2026-07-09 11:30:14');


-- ############################################################
-- 第五部分: 订单评价体系
-- ############################################################
-- 包含表: order_rating
-- 设计理念: 一单一评 + 双向评分
--   - 与 order_info 1:1 关联(UNIQUE约束保证一单只能评一次)
--   - 同时评价商家和骑手(双向评分)
--   - 评价完成后更新 merchant.rating 和 rider.rating 的平均分
-- ############################################################

----------------------------------------------------------------------
--  表名: `order_rating`
--  用途: 订单评价表 —— 订单完成后用户可评价商家和骑手。与 order_info 1:1 关系(一单一评)，双向评分(商家+骑手)。
----------------------------------------------------------------------

-- ========== 建表语句 ==========
DROP TABLE IF EXISTS `order_rating`;
CREATE TABLE `order_rating` (
  `rating_id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `user_id` int NOT NULL,
  `merchant_id` int NOT NULL,
  `rider_id` int DEFAULT NULL,
  `merchant_rating` tinyint NOT NULL,
  `rider_rating` tinyint NOT NULL,
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`rating_id`),
  UNIQUE KEY `order_id` (`order_id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ========== 字段详细说明 ==========
--   rating_id                 -- 评价ID，主键，自增
--   order_id                  -- 关联订单ID，外键关联 order_info，UNIQUE保证一单一评
--   user_id                   -- 评价用户ID
--   merchant_id               -- 被评商家ID
--   rider_id                  -- 被评骑手ID，可为NULL(部分订单无骑手时)
--   merchant_rating           -- 商家评分(1~5星)
--   rider_rating              -- 骑手评分(1~5星)
--   created_at                -- 评价时间

-- ========== 索引详细说明 ==========
--   PRIMARY                   -- 主键索引
--   uk_order_id               -- 唯一索引，保证一个订单只能评价一次
--   idx_merchant_id           -- 普通索引，加速查某商家的所有评价
--   idx_rider_id              -- 普通索引，加速查某骑手的所有评价

-- ========== 数据 (2 行) ==========
--   共2条评价(评价覆盖率低，23单仅2评)

INSERT INTO `order_rating` (`rating_id`, `order_id`, `user_id`, `merchant_id`, `rider_id`, `merchant_rating`, `rider_rating`, `created_at`) VALUES (1, 23, 42, 9, 6, 5, 3, '2026-07-09 13:04:19');
INSERT INTO `order_rating` (`rating_id`, `order_id`, `user_id`, `merchant_id`, `rider_id`, `merchant_rating`, `rider_rating`, `created_at`) VALUES (2, 22, 42, 9, 6, 3, 3, '2026-07-09 13:04:28');


----------------------------------------------------------------------
--  附录: 整体架构速览
----------------------------------------------------------------------
--
--  ER 关系:
--
--    user ---- user_address        (1:N)
--     |
--     +-- 1:1 -- merchant -- product -- category
--     |            |           |          |(自引用)
--     |            |           |          +-- category
--     |            |           |
--     |            |           +-- order_item
--     +-- 1:1 -- rider         |
--     |            |           |
--     +-- order_info ----------+
--           |   |   |(rider_id 无外键约束)
--           |   |   +-- rider
--           |   |
--           +-- order_item        (1:N)
--           +-- order_status_log  (1:N)
--           +-- order_rating      (1:1)
--
--  表数量: 10 张
--  外键数量: 11 条
--  索引数量: 30+ 个
--
--  导入方式: mysql -u 用户名 -p < database_export.sql
--  注意: 会先 DROP TABLE IF EXISTS 再 CREATE，请确保没有重要数据!
----------------------------------------------------------------------