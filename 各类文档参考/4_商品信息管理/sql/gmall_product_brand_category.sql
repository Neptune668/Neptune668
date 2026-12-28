-- ---------------------------------------------------
-- 品牌分类关系表
-- 用于存储品牌与三级分类的多对多绑定关系
-- ---------------------------------------------------
CREATE TABLE `gmall_product_brand_category` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '关系ID',
  `brand_id` bigint NOT NULL COMMENT '品牌ID',
  `category_id` bigint NOT NULL COMMENT '三级分类ID',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '更新人用户ID',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='品牌分类关系表';
