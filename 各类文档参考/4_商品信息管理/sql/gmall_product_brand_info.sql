-- ---------------------------------------------------
-- 品牌基本信息表
-- 用于存储品牌基本信息，品牌Logo由ruoyi-file上传至MinIO
-- ---------------------------------------------------
CREATE TABLE `gmall_product_brand_info` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '品牌ID',
  `brand_name` varchar(100) NOT NULL COMMENT '品牌名称，全局唯一',
  `logo_file_url` varchar(500) DEFAULT NULL COMMENT '品牌Logo文件URL',
  `remark` varchar(500) DEFAULT NULL COMMENT '品牌备注信息',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '更新人用户ID',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='品牌基本信息表';
