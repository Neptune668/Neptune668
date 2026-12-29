-- 商品 SKU 表
-- 用途：保存商品的具体规格组合、库存和销售数据
-- SKU 编码格式为 SPUID + 三位自然排序号（如 SPUID=1000 时，SKU 编码为 1000001、1000002...）
CREATE TABLE `gmall_product_sku` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT 'SKU ID',
  `spu_id` bigint NOT NULL COMMENT 'SPU ID',
  `sku_code` varchar(20) NOT NULL COMMENT 'SKU编码，格式为SPUID+三位排序号，全局唯一',
  `spec_id` bigint NOT NULL COMMENT '规格模板ID',
  `spec_value` text NOT NULL COMMENT '规格值JSON：[{"key":"颜色","value":"黑色"},{"key":"内存","value":"8GB"}]',
  `sku_name` varchar(500) NOT NULL COMMENT 'SKU名称，由商品名称+规格值组合拼接生成',
  `sku_img` varchar(500) DEFAULT NULL COMMENT 'SKU缩略图文件访问URL',
  `price` decimal(10,2) NOT NULL COMMENT '售价，单位：元',
  `stock_total` int NOT NULL COMMENT '总库存数量',
  `stock_locked` int NOT NULL DEFAULT 0 COMMENT '已锁定库存数量',
  `stock_available` int NOT NULL COMMENT '可用库存 = 总库存 - 锁定库存',
  `sold_num` int NOT NULL DEFAULT 0 COMMENT '已销售数量',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '更新人用户ID',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='商品SKU表';
