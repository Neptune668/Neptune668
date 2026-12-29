-- 商品详情图表
-- 用途：保存商品的详情图信息，通过 spu_id 与 SPU 关联
CREATE TABLE `gmall_product_detail_img` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '记录ID',
  `spu_id` bigint NOT NULL COMMENT 'SPU ID',
  `img_url` varchar(500) NOT NULL COMMENT '详情图文件访问URL',
  `img_sort` int NOT NULL DEFAULT 0 COMMENT '排序号，数值越小越靠前',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '更新人用户ID',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='商品详情图表';
