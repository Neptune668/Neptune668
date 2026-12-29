-- 商品 SPU 表
-- 用途：保存商品公共信息，id 从 1000 开始自增
CREATE TABLE `gmall_product_spu` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT 'SPU ID，从1000开始自增',
  `spu_name` varchar(200) NOT NULL COMMENT '商品名称',
  `publish_status` int NOT NULL DEFAULT 0 COMMENT '上下架状态：0-初始/下架，1-上架',
  `brand_id` bigint NOT NULL COMMENT '品牌ID',
  `category_id` bigint NOT NULL COMMENT '三级分类ID',
  `unit` varchar(50) NOT NULL COMMENT '计量单位',
  `spec_id` bigint NOT NULL COMMENT '规格模板ID',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '更新人用户ID',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=1000 DEFAULT CHARSET=utf8mb4 COMMENT='商品SPU表';
