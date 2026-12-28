# 尚品智选商品信息管理 SPEC

## 1. 文档说明

### 1.1 文档目的

本文档是商品信息管理模块的实现规格说明（SPEC），基于《尚品智选商品信息管理概要设计》编写，明确商品信息管理模块的目录结构、类与方法定义、参数对象、Mapper 操作、前端页面/组件/API 文件、接口契约和实现要点，为编码开发提供直接依据。

### 1.2 适用范围

- 后端：gmall-product 服务中 `com.atguigu.gmall.product.info` 包下的全部代码。
- 前端：管理后台 `project/gmall2026-admin-frontend/src/views/product/info/` 下的页面、`project/gmall2026-admin-frontend/src/api/product/info.ts`、`project/gmall2026-admin-frontend/src/types/api/product/info.ts`。
- 数据库：`gmall_product_spu` 表、`gmall_product_sku` 表、`gmall_product_carousel` 表、`gmall_product_detail_img` 表。

### 1.3 相关文档

| 文档 | 路径 | 说明 |
|---|---|---|
| PRD | `project/doc/1_PRD/尚品智选电商项目PRD.md` | 商品信息管理功能描述见 5.1.6 节，上下架见 5.1.7 节 |
| 概要设计总纲 | `project/doc/3_概要设计/尚品智选电商项目概要设计总纲.md` | 系统级架构、模块划分与统一设计规范 |
| 商品信息管理概要设计 | `project/doc/5_各个模块的文档/4_商品信息管理/概要设计.md` | 商品信息管理模块概要设计 |
| 分类管理 SPEC | `project/doc/5_各个模块的文档/1_分类管理/SPEC.md` | 分类管理接口定义，商品建档时使用分类树和分类详情接口 |
| 品牌管理 SPEC | `project/doc/5_各个模块的文档/2_品牌管理/SPEC.md` | 品牌管理接口定义，商品建档时按分类加载品牌列表 |
| 规格管理 SPEC | `project/doc/5_各个模块的文档/3_规格管理/SPEC.md` | 规格管理接口定义，商品建档时按分类加载规格模板列表 |
| 品牌管理补充概要设计 | `project/doc/5_各个模块的文档/4_商品信息管理/品牌管理补充概要设计.md` | 品牌管理新增按分类查询品牌接口的补充设计 |
| 商品信息列表页原型 | `project/doc/2_原型图/后台管理页面/商品信息列表页.png` | 商品列表页设计草图 |
| 商品信息编辑页原型 | `project/doc/2_原型图/后台管理页面/商品信息编辑页.png` | 商品编辑页设计草图 |

## 2. 模块概览

### 2.1 模块定位

商品信息管理是 gmall-product（商品服务）的核心子模块，为运营人员提供商品 SPU/SKU/轮播图/详情图的查询、新增、编辑、删除和上下架操作能力。运营人员在完成品牌、分类、规格等基础资料维护后，通过该模块新建商品——录入 SPU 基础信息（名称、分类、品牌、计量单位）、上传轮播图和详情图、选择规格模板后自动生成 SKU 组合，并为每个 SKU 配置售价、库存和缩略图。商品上架后用户端可搜可售，下架后不可在用户端继续售卖。

### 2.2 依赖关系

```
ruoyi-system（用户信息）     ruoyi-file（文件上传）     分类管理（同服务内）
       │                          │                        │
       ▼                          ▼                        ▼
┌──────────────────────────────────────────────────────────────────┐
│                      商品信息管理模块                              │
│              com.atguigu.gmall.product.info                       │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │ Controller: ProductInfoController                          │  │
│  │ Service: ProductInfoService / ProductInfoServiceImpl       │  │
│  │ Mapper: ProductSpuMapper / ProductSkuMapper /              │  │
│  │         ProductCarouselMapper / ProductDetailImgMapper     │  │
│  │ Entity: ProductSpu / ProductSku / ProductCarousel /        │  │
│  │         ProductDetailImg / ProductSpuSaveDTO /             │  │
│  │         ProductSpuDetailVO / ProductSpuListVO              │  │
│  └────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
       │                          │
       ▼                          ▼
   品牌管理（同服务内）      规格管理（同服务内）
     按分类查品牌             按分类查规格模板

被以下模块依赖：
  导购模块 / 搜索服务 → 依赖已上架商品数据构建搜索索引
  购物车模块 → 依赖商品 SKU 信息校验可售状态
  订单模块 → 依赖商品 SKU 信息校验价格和库存
```

**依赖说明**：

- **ruoyi-system**：获取当前登录用户 ID，填充 create_user_id / update_user_id。
- **ruoyi-file**：前端直接调用 `/file/upload` 上传轮播图、详情图、SKU 缩略图至 MinIO 对象存储。
- **分类管理（同服务内）**：前端调用分类树接口用于分类级联选择器；后端同服务内直接查询分类表校验分类有效性（category_level = 3）和获取分类路径名称。
- **品牌管理（同服务内）**：前端调用按分类查询品牌接口（`GET /product/brand/byCategory/{categoryId}`）加载分类下绑定的品牌列表；后端同服务内直接查询品牌表校验品牌有效性和获取品牌名称。
- **规格管理（同服务内）**：前端调用按分类查询规格接口（`GET /product/spec/byCategory/{categoryId}`）加载分类下可用的规格模板列表；后端同服务内直接查询规格表校验规格有效性。

## 3. 目录与文件放置

### 3.1 后端目录结构

```
project/gmall2026/gmall-modules/gmall-product/src/main/java/com/atguigu/gmall/product/info/
├── controller/
│   └── ProductInfoController.java           # 商品信息管理接口控制器
├── service/
│   ├── ProductInfoService.java               # 商品信息管理服务接口
│   └── impl/
│       └── ProductInfoServiceImpl.java       # 商品信息管理服务实现
├── mapper/
│   ├── ProductSpuMapper.java                 # 商品 SPU Mapper
│   ├── ProductSkuMapper.java                 # 商品 SKU Mapper
│   ├── ProductCarouselMapper.java            # 商品轮播图 Mapper
│   └── ProductDetailImgMapper.java           # 商品详情图 Mapper
└── entity/
    ├── ProductSpu.java                       # 商品 SPU 实体（对应 gmall_product_spu）
    ├── ProductSku.java                       # 商品 SKU 实体（对应 gmall_product_sku）
    ├── ProductCarousel.java                  # 商品轮播图实体（对应 gmall_product_carousel）
    ├── ProductDetailImg.java                 # 商品详情图实体（对应 gmall_product_detail_img）
    ├── ProductSpuSaveDTO.java                # 商品新增/编辑请求参数对象
    ├── ProductSpuDetailVO.java               # 商品详情返回对象
    ├── ProductSpuListVO.java                 # 商品列表返回对象
    ├── ProductSkuSaveDTO.java                # SKU 保存请求参数
    ├── ProductSkuListVO.java                 # SKU 列表返回对象
    ├── CarouselImgDTO.java                   # 轮播图 DTO（含 imgUrl 和 imgSort）
    ├── CarouselImgVO.java                    # 轮播图返回对象
    ├── DetailImgDTO.java                     # 详情图 DTO（含 imgUrl 和 imgSort）
    └── DetailImgVO.java                      # 详情图返回对象
```

### 3.2 前端目录结构

```
project/gmall2026-admin-frontend/src/
├── views/product/info/
│   ├── index.vue                            # 商品列表页（分页查询、商品列表）
│   └── edit.vue                             # 商品编辑页（新增 / 编辑 / 查看共用）
├── api/product/
│   └── info.ts                              # 商品信息管理接口请求封装
└── types/api/product/
    └── info.ts                              # 商品信息 TypeScript 类型定义
```

## 4. 数据库设计

### 4.1 商品 SPU 表（gmall_product_spu）

| 字段名 | 中文名 | 类型 | 主键 | 非空 | 描述 |
|---|---|---|---|---|---|
| id | SPU ID | bigint | 是 | 是 | 主键，自增，从 1000 开始 |
| spu_name | 商品名称 | varchar(200) | 否 | 是 | 商品名称 |
| publish_status | 上下架状态 | int | 否 | 是 | 0-初始/下架，1-上架 |
| brand_id | 品牌 ID | bigint | 否 | 是 | 关联品牌 ID |
| category_id | 三级分类 ID | bigint | 否 | 是 | 归属三级分类 ID |
| unit | 计量单位 | varchar(20) | 否 | 是 | 计量单位，如件、台、个、箱 |
| spec_id | 规格模板 ID | bigint | 否 | 否 | 关联的规格模板 ID |
| create_user_id | 创建人 ID | bigint | 否 | 是 | 创建人用户 ID |
| create_time | 创建时间 | datetime | 否 | 是 | 创建时间 |
| update_user_id | 更新人 ID | bigint | 否 | 否 | 最后更新人用户 ID |
| update_time | 更新时间 | datetime | 否 | 否 | 最后更新时间 |
| is_deleted | 删除标记 | int | 否 | 是 | 0-未删除，1-已删除 |

```sql
CREATE TABLE `gmall_product_spu` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT 'SPU ID，主键，自增，从 1000 开始',
  `spu_name` varchar(200) NOT NULL COMMENT '商品名称',
  `publish_status` int NOT NULL DEFAULT 0 COMMENT '上下架状态：0-初始/下架，1-上架',
  `brand_id` bigint NOT NULL COMMENT '关联品牌 ID',
  `category_id` bigint NOT NULL COMMENT '归属三级分类 ID',
  `unit` varchar(20) NOT NULL COMMENT '计量单位，如件、台、个、箱',
  `spec_id` bigint DEFAULT NULL COMMENT '关联的规格模板 ID',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户 ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '最后更新人用户 ID',
  `update_time` datetime DEFAULT NULL COMMENT '最后更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=1000 DEFAULT CHARSET=utf8mb4 COMMENT='商品 SPU 表';
```

### 4.2 商品 SKU 表（gmall_product_sku）

| 字段名 | 中文名 | 类型 | 主键 | 非空 | 描述 |
|---|---|---|---|---|---|
| id | SKU ID | bigint | 是 | 是 | 主键，自增 |
| spu_id | SPU ID | bigint | 否 | 是 | 关联的 SPU ID |
| sku_code | SKU 编码 | varchar(20) | 否 | 是 | SKU 业务编码，格式：SPU_ID + 三位序号 |
| spec_id | 规格模板 ID | bigint | 否 | 是 | 关联的规格模板 ID |
| spec_value | 规格值 JSON | varchar(1000) | 否 | 是 | 规格组合 JSON，格式：[{"key":"规格项名","value":"规格值"}] |
| sku_name | SKU 名称 | varchar(500) | 否 | 是 | SKU 名称，由商品名称和规格组合拼接 |
| sku_img | SKU 缩略图 | varchar(500) | 否 | 否 | SKU 缩略图文件访问 URL |
| price | 售价 | decimal(10,2) | 否 | 是 | 售价（元），精度到分 |
| stock_total | 总库存 | int | 否 | 是 | 总库存数量 |
| stock_locked | 锁定库存 | int | 否 | 是 | 已锁定库存数量，默认 0 |
| stock_available | 可用库存 | int | 否 | 是 | 可用库存 = 总库存 - 锁定库存 |
| sold_num | 已售数量 | int | 否 | 是 | 已售数量，默认 0 |
| create_user_id | 创建人 ID | bigint | 否 | 是 | 创建人用户 ID |
| create_time | 创建时间 | datetime | 否 | 是 | 创建时间 |
| update_user_id | 更新人 ID | bigint | 否 | 否 | 最后更新人用户 ID |
| update_time | 更新时间 | datetime | 否 | 否 | 最后更新时间 |
| is_deleted | 删除标记 | int | 否 | 是 | 0-未删除，1-已删除 |

```sql
CREATE TABLE `gmall_product_sku` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT 'SKU ID，主键，自增',
  `spu_id` bigint NOT NULL COMMENT '关联的 SPU ID',
  `sku_code` varchar(20) NOT NULL COMMENT 'SKU 业务编码，格式：SPU_ID + 三位序号',
  `spec_id` bigint NOT NULL COMMENT '关联的规格模板 ID',
  `spec_value` varchar(1000) NOT NULL COMMENT '规格组合 JSON，格式：[{"key":"规格项名","value":"规格值"}]',
  `sku_name` varchar(500) NOT NULL COMMENT 'SKU 名称，由商品名称和规格组合拼接',
  `sku_img` varchar(500) DEFAULT NULL COMMENT 'SKU 缩略图文件访问 URL',
  `price` decimal(10,2) NOT NULL COMMENT '售价（元），精度到分',
  `stock_total` int NOT NULL COMMENT '总库存数量',
  `stock_locked` int NOT NULL DEFAULT 0 COMMENT '已锁定库存数量',
  `stock_available` int NOT NULL COMMENT '可用库存 = 总库存 - 锁定库存',
  `sold_num` int NOT NULL DEFAULT 0 COMMENT '已售数量',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户 ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '最后更新人用户 ID',
  `update_time` datetime DEFAULT NULL COMMENT '最后更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='商品 SKU 表';
```

### 4.3 商品轮播图表（gmall_product_carousel）

| 字段名 | 中文名 | 类型 | 主键 | 非空 | 描述 |
|---|---|---|---|---|---|
| id | 记录 ID | bigint | 是 | 是 | 主键，自增 |
| spu_id | SPU ID | bigint | 否 | 是 | 关联的 SPU ID |
| img_url | 图片 URL | varchar(500) | 否 | 是 | 轮播图文件访问 URL，由 ruoyi-file 上传至 MinIO 后返回 |
| img_sort | 排序号 | int | 否 | 是 | 排序号，数值越小越靠前，默认 0 |
| create_user_id | 创建人 ID | bigint | 否 | 是 | 创建人用户 ID |
| create_time | 创建时间 | datetime | 否 | 是 | 创建时间 |
| update_user_id | 更新人 ID | bigint | 否 | 否 | 最后更新人用户 ID |
| update_time | 更新时间 | datetime | 否 | 否 | 最后更新时间 |
| is_deleted | 删除标记 | int | 否 | 是 | 0-未删除，1-已删除 |

```sql
CREATE TABLE `gmall_product_carousel` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '记录 ID，主键，自增',
  `spu_id` bigint NOT NULL COMMENT '关联的 SPU ID',
  `img_url` varchar(500) NOT NULL COMMENT '轮播图文件访问 URL，由 ruoyi-file 上传至 MinIO 后返回',
  `img_sort` int NOT NULL DEFAULT 0 COMMENT '排序号，数值越小越靠前',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户 ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '最后更新人用户 ID',
  `update_time` datetime DEFAULT NULL COMMENT '最后更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='商品轮播图表';
```

### 4.4 商品详情图表（gmall_product_detail_img）

| 字段名 | 中文名 | 类型 | 主键 | 非空 | 描述 |
|---|---|---|---|---|---|
| id | 记录 ID | bigint | 是 | 是 | 主键，自增 |
| spu_id | SPU ID | bigint | 否 | 是 | 关联的 SPU ID |
| img_url | 图片 URL | varchar(500) | 否 | 是 | 详情图文件访问 URL，由 ruoyi-file 上传至 MinIO 后返回 |
| img_sort | 排序号 | int | 否 | 是 | 排序号，数值越小越靠前，默认 0 |
| create_user_id | 创建人 ID | bigint | 否 | 是 | 创建人用户 ID |
| create_time | 创建时间 | datetime | 否 | 是 | 创建时间 |
| update_user_id | 更新人 ID | bigint | 否 | 否 | 最后更新人用户 ID |
| update_time | 更新时间 | datetime | 否 | 否 | 最后更新时间 |
| is_deleted | 删除标记 | int | 否 | 是 | 0-未删除，1-已删除 |

```sql
CREATE TABLE `gmall_product_detail_img` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '记录 ID，主键，自增',
  `spu_id` bigint NOT NULL COMMENT '关联的 SPU ID',
  `img_url` varchar(500) NOT NULL COMMENT '详情图文件访问 URL，由 ruoyi-file 上传至 MinIO 后返回',
  `img_sort` int NOT NULL DEFAULT 0 COMMENT '排序号，数值越小越靠前',
  `create_user_id` bigint NOT NULL COMMENT '创建人用户 ID',
  `create_time` datetime NOT NULL COMMENT '创建时间',
  `update_user_id` bigint DEFAULT NULL COMMENT '最后更新人用户 ID',
  `update_time` datetime DEFAULT NULL COMMENT '最后更新时间',
  `is_deleted` int NOT NULL DEFAULT 0 COMMENT '删除标记：0-未删除，1-已删除',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='商品详情图表';
```

### 4.5 设计约束

1. 所有表不设置外键约束，不设置额外索引。表间关联关系（SPU 与 SKU、SPU 与轮播图、SPU 与详情图）通过 spu_id 字段维护，关联完整性在应用层保证。
2. 删除操作均为逻辑删除（is_deleted = 1），不进行物理删除。删除 SPU 时需同步逻辑删除关联的所有 SKU、轮播图和详情图记录。
3. SPU ID 从 1000 开始自增，由数据库 AUTO_INCREMENT 起始值控制（`AUTO_INCREMENT=1000`），确保 SPU ID 为至少 4 位数。
4. SKU 编码（sku_code）格式为 SPU_ID + 三位序号（如 SPU ID=1000 时，SKU 编码依次为 1000001、1000002...），由服务端在保存时根据 SPU ID 和当前 SKU 序号自动生成。SKU 编码为只读字段，不提供手动修改能力。
5. spec_value 字段存储结构化 JSON，格式固定为 `[{"key":"规格项名称","value":"规格值"}]`，与规则管理模块中 spec_items 字段的格式不同。SKU 的 spec_value 存储的是笛卡尔积后的单条规格组合。
6. stock_available（可用库存）由 stock_total（总库存）减 stock_locked（锁定库存）计算得到，保存时在应用层计算并写入。当 stock_total 变更时需重新计算 stock_available。
7. 轮播图和详情图通过 ruoyi-file 模块上传至 MinIO 对象存储，数据库仅保存文件访问 URL。
8. 编辑商品时，SKU 列表、轮播图列表和详情图列表采用"先删后增"策略——先将该 SPU 下所有未删除的关联记录批量逻辑删除，再批量插入新的记录。此策略简化了差异对比逻辑，但需在事务中执行以保证一致性。
9. 上架状态（publish_status）为 0 表示初始/下架，1 表示上架。仅下架状态的商品可编辑和删除，上架状态的商品不可编辑（前端禁用表单，后端校验拒绝修改）。

## 5. 后端设计

### 5.1 Entity 层

#### 5.1.1 ProductSpu（商品 SPU 实体）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSpu`
- **对应表**：gmall_product_spu
- **注解**：`@Data`、`@TableName("gmall_product_spu")`、`@TableId(type = IdType.AUTO)`、`@TableLogic`（is_deleted 字段）
- **字段**：
  - `id(Long)`、`spuName(String)`、`publishStatus(Integer)`、`brandId(Long)`、`categoryId(Long)`、`unit(String)`、`specId(Long)`、`createUserId(Long)`、`createTime(LocalDateTime)`、`updateUserId(Long)`、`updateTime(LocalDateTime)`、`isDeleted(Integer)`

#### 5.1.2 ProductSku（商品 SKU 实体）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSku`
- **对应表**：gmall_product_sku
- **注解**：`@Data`、`@TableName("gmall_product_sku")`、`@TableId(type = IdType.AUTO)`、`@TableLogic`
- **字段**：
  - `id(Long)`、`spuId(Long)`、`skuCode(String)`、`specId(Long)`、`specValue(String)`（存储 JSON 字符串）、`skuName(String)`、`skuImg(String)`、`price(BigDecimal)`、`stockTotal(Integer)`、`stockLocked(Integer)`、`stockAvailable(Integer)`、`soldNum(Integer)`、`createUserId(Long)`、`createTime(LocalDateTime)`、`updateUserId(Long)`、`updateTime(LocalDateTime)`、`isDeleted(Integer)`

#### 5.1.3 ProductCarousel（商品轮播图实体）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductCarousel`
- **对应表**：gmall_product_carousel
- **注解**：`@Data`、`@TableName("gmall_product_carousel")`、`@TableId(type = IdType.AUTO)`、`@TableLogic`
- **字段**：
  - `id(Long)`、`spuId(Long)`、`imgUrl(String)`、`imgSort(Integer)`、`createUserId(Long)`、`createTime(LocalDateTime)`、`updateUserId(Long)`、`updateTime(LocalDateTime)`、`isDeleted(Integer)`

#### 5.1.4 ProductDetailImg（商品详情图实体）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductDetailImg`
- **对应表**：gmall_product_detail_img
- **注解**：`@Data`、`@TableName("gmall_product_detail_img")`、`@TableId(type = IdType.AUTO)`、`@TableLogic`
- **字段**：
  - `id(Long)`、`spuId(Long)`、`imgUrl(String)`、`imgSort(Integer)`、`createUserId(Long)`、`createTime(LocalDateTime)`、`updateUserId(Long)`、`updateTime(LocalDateTime)`、`isDeleted(Integer)`

#### 5.1.5 ProductSpuSaveDTO（商品新增/编辑请求参数）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSpuSaveDTO`
- **用途**：商品新增和编辑接口的请求参数对象，封装 SPU 基础信息、SKU 列表、轮播图列表和详情图列表。
- **注解**：`@Data`
- **字段**：
  - `id(Long)`：编辑时必填，新增时为空
  - `spuName(String)`：商品名称，必填，最大 200 字符
  - `brandId(Long)`：品牌 ID，必填
  - `categoryId(Long)`：三级分类 ID，必填
  - `unit(String)`：计量单位，必填
  - `specId(Long)`：规格模板 ID，必填
  - `skuList(List<ProductSkuSaveDTO>)`：SKU 列表
  - `carouselImgList(List<CarouselImgDTO>)`：轮播图列表
  - `detailImgList(List<DetailImgDTO>)`：详情图列表

#### 5.1.6 ProductSkuSaveDTO（SKU 保存请求参数）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSkuSaveDTO`
- **用途**：SKU 新增/编辑时的保存参数。
- **注解**：`@Data`
- **字段**：
  - `id(Long)`、`specId(Long)`、`specValue(String)`（JSON 字符串）、`skuName(String)`、`skuImg(String)`、`price(BigDecimal)`、`stockTotal(Integer)`、`stockLocked(Integer)`、`stockAvailable(Integer)`、`soldNum(Integer)`

#### 5.1.7 CarouselImgDTO（轮播图 DTO）

- **类路径**：`com.atguigu.gmall.product.info.entity.CarouselImgDTO`
- **用途**：轮播图保存参数。
- **注解**：`@Data`
- **字段**：
  - `imgUrl(String)`：图片 URL
  - `imgSort(Integer)`：排序号

#### 5.1.8 DetailImgDTO（详情图 DTO）

- **类路径**：`com.atguigu.gmall.product.info.entity.DetailImgDTO`
- **用途**：详情图保存参数。
- **注解**：`@Data`
- **字段**：
  - `imgUrl(String)`：图片 URL
  - `imgSort(Integer)`：排序号

#### 5.1.9 ProductSpuDetailVO（商品详情返回对象）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSpuDetailVO`
- **用途**：商品详情查询的返回对象，包含 SPU 基础信息、SKU 列表、轮播图列表、详情图列表的完整数据。
- **注解**：`@Data`
- **字段**：
  - `id(Long)`、`spuName(String)`、`publishStatus(Integer)`、`brandId(Long)`、`brandName(String)`、`categoryId(Long)`、`categoryPath(String)`、`unit(String)`、`specId(Long)`、`skuList(List<ProductSkuListVO>)`、`carouselImgList(List<CarouselImgVO>)`、`detailImgList(List<DetailImgVO>)`、`createTime(LocalDateTime)`、`updateTime(LocalDateTime)`

#### 5.1.10 ProductSkuListVO（SKU 列表返回对象）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSkuListVO`
- **用途**：商品详情中 SKU 列表的返回对象。
- **注解**：`@Data`
- **字段**：
  - `id(Long)`、`spuId(Long)`、`skuCode(String)`、`specId(Long)`、`specValue(List<SpecValueItemVO>)`、`skuName(String)`、`skuImg(String)`、`price(BigDecimal)`、`stockTotal(Integer)`、`stockLocked(Integer)`、`stockAvailable(Integer)`、`soldNum(Integer)`

#### 5.1.11 SpecValueItemVO（规格值项）

- **类路径**：`com.atguigu.gmall.product.info.entity.SpecValueItemVO`
- **用途**：SKU 中单个规格项的 key-value 表示。
- **注解**：`@Data`
- **字段**：
  - `key(String)`：规格项名称
  - `value(String)`：规格值

#### 5.1.12 CarouselImgVO（轮播图返回对象）

- **类路径**：`com.atguigu.gmall.product.info.entity.CarouselImgVO`
- **注解**：`@Data`
- **字段**：`id(Long)`、`spuId(Long)`、`imgUrl(String)`、`imgSort(Integer)`

#### 5.1.13 DetailImgVO（详情图返回对象）

- **类路径**：`com.atguigu.gmall.product.info.entity.DetailImgVO`
- **注解**：`@Data`
- **字段**：`id(Long)`、`spuId(Long)`、`imgUrl(String)`、`imgSort(Integer)`

#### 5.1.14 ProductSpuListVO（商品列表返回对象）

- **类路径**：`com.atguigu.gmall.product.info.entity.ProductSpuListVO`
- **用途**：商品分页列表中每条 SPU 的返回对象。
- **注解**：`@Data`
- **字段**：
  - `id(Long)`、`spuName(String)`、`brandName(String)`、`categoryName(String)`（完整分类路径）、`unit(String)`、`publishStatus(Integer)`、`publishStatusText(String)`、`createTime(LocalDateTime)`、`updateTime(LocalDateTime)`

### 5.2 Controller 层

#### 5.2.1 ProductInfoController

- **类路径**：`com.atguigu.gmall.product.info.controller.ProductInfoController`
- **接口路径前缀**：`/product/info`
- **继承**：`BaseController`
- **依赖注入**：`ProductInfoService productInfoService`

**方法清单**：

| 方法名 | 请求方式 | 路径 | 权限注解 | 日志注解 | 说明 |
|---|---|---|---|---|---|
| getProductList | GET | /product/info/list | @PreAuthorize("product:info:list") | @Log(title = "商品管理", businessType = BusinessType.OTHER) | 分页查询商品列表 |
| getProductDetail | GET | /product/info/{id} | @PreAuthorize("product:info:query") | - | 查询商品详情 |
| addProduct | POST | /product/info | @PreAuthorize("product:info:add") | @Log(title = "商品管理", businessType = BusinessType.INSERT) | 新增商品 |
| updateProduct | PUT | /product/info | @PreAuthorize("product:info:edit") | @Log(title = "商品管理", businessType = BusinessType.UPDATE) | 编辑商品 |
| deleteProduct | DELETE | /product/info/{id} | @PreAuthorize("product:info:remove") | @Log(title = "商品管理", businessType = BusinessType.DELETE) | 删除商品 |
| publishProduct | PUT | /product/info/{id}/publish | @PreAuthorize("product:info:publish") | @Log(title = "商品管理", businessType = BusinessType.UPDATE) | 上架商品 |
| unpublishProduct | PUT | /product/info/{id}/unpublish | @PreAuthorize("product:info:publish") | @Log(title = "商品管理", businessType = BusinessType.UPDATE) | 下架商品 |

**方法详细说明**：

##### 5.2.1.1 getProductList — 分页查询商品列表

- **参数**：
  - `spuName(String)`：商品名称，可选，Query 参数
  - `brandId(Long)`：品牌 ID，可选，Query 参数
  - `categoryId(Long)`：分类 ID，可选，Query 参数
  - `publishStatus(Integer)`：上下架状态，可选，Query 参数
  - `pageNum(Integer)`：页码，默认 1，Query 参数
  - `pageSize(Integer)`：每页条数，默认 10，Query 参数
- **返回值**：`AjaxResult`（data 为分页对象，records 为 `List<ProductSpuListVO>`）
- **逻辑**：
  1. 打印 debug 日志：`商品分页查询请求：spuName={}, brandId={}, categoryId={}, publishStatus={}, pageNum={}, pageSize={}`
  2. 调用 `productInfoService.pageProductList(spuName, brandId, categoryId, publishStatus, pageNum, pageSize)`
  3. 打印 info 日志：`商品分页查询完成，总条数：{}`
  4. 返回 AjaxResult.success(pageResult)

##### 5.2.1.2 getProductDetail — 查询商品详情

- **参数**：
  - `id(Long)`：SPU ID，必填，路径参数
- **返回值**：`AjaxResult`（data 为 `ProductSpuDetailVO`）
- **逻辑**：
  1. 打印 debug 日志：`商品详情查询：spuId={}`
  2. 调用 `productInfoService.getProductDetail(id)`
  3. 打印 info 日志：`商品详情查询完成：spuName={}`
  4. 返回 AjaxResult.success(detail)

##### 5.2.1.3 addProduct — 新增商品

- **参数**：`ProductSpuSaveDTO`（JSON Body）
- **返回值**：`AjaxResult`（data 为 `{id: spuId}`）
- **逻辑**：
  1. 打印 debug 日志：`新增商品请求：spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}`
  2. 调用 `productInfoService.saveProduct(dto)`
  3. 打印 info 日志：`新增商品成功：spuId={}, spuName={}, skuCount={}`
  4. 返回 AjaxResult.success({id: spuId})

##### 5.2.1.4 updateProduct — 编辑商品

- **参数**：`ProductSpuSaveDTO`（JSON Body，id 必填）
- **返回值**：`AjaxResult`
- **逻辑**：
  1. 打印 debug 日志：`编辑商品请求：spuId={}, spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}`
  2. 调用 `productInfoService.updateProduct(dto)`
  3. 打印 info 日志：`编辑商品成功：spuId={}, spuName={}`
  4. 返回 AjaxResult.success()

##### 5.2.1.5 deleteProduct — 删除商品

- **参数**：`id(Long)`：SPU ID，必填，路径参数
- **返回值**：`AjaxResult`
- **逻辑**：
  1. 打印 debug 日志：`删除商品请求：spuId={}`
  2. 调用 `productInfoService.deleteProduct(id)`
  3. 打印 info 日志：`删除商品成功：spuId={}, spuName={}`
  4. 返回 AjaxResult.success()

##### 5.2.1.6 publishProduct — 上架商品

- **参数**：`id(Long)`：SPU ID，必填，路径参数
- **返回值**：`AjaxResult`
- **逻辑**：
  1. 打印 debug 日志：`上架商品请求：spuId={}`
  2. 调用 `productInfoService.publishProduct(id)`
  3. 打印 info 日志：`上架商品成功：spuId={}, spuName={}`
  4. 返回 AjaxResult.success()

##### 5.2.1.7 unpublishProduct — 下架商品

- **参数**：`id(Long)`：SPU ID，必填，路径参数
- **返回值**：`AjaxResult`
- **逻辑**：
  1. 打印 debug 日志：`下架商品请求：spuId={}`
  2. 调用 `productInfoService.unpublishProduct(id)`
  3. 打印 info 日志：`下架商品成功：spuId={}, spuName={}`
  4. 返回 AjaxResult.success()

### 5.3 Service 层

#### 5.3.1 ProductInfoService（接口）

**类路径**：`com.atguigu.gmall.product.info.service.ProductInfoService`

**方法清单**：

| 方法名 | 参数 | 返回 | 说明 |
|---|---|---|---|
| pageProductList | spuName(String), brandId(Long), categoryId(Long), publishStatus(Integer), pageNum(Integer), pageSize(Integer) | IPage\<ProductSpuListVO\> | 分页查询商品列表，含品牌名称和分类路径 |
| getProductDetail | id(Long) | ProductSpuDetailVO | 查询商品完整详情 |
| saveProduct | dto(ProductSpuSaveDTO) | Long | 新增商品，事务性保存，返回 SPU ID |
| updateProduct | dto(ProductSpuSaveDTO) | void | 编辑商品，先删后增策略 |
| deleteProduct | id(Long) | void | 逻辑删除商品及关联数据 |
| publishProduct | id(Long) | void | 上架商品 |
| unpublishProduct | id(Long) | void | 下架商品 |

#### 5.3.2 ProductInfoServiceImpl（实现类）

**类路径**：`com.atguigu.gmall.product.info.service.impl.ProductInfoServiceImpl`

**依赖注入**：
- `ProductSpuMapper productSpuMapper`
- `ProductSkuMapper productSkuMapper`
- `ProductCarouselMapper productCarouselMapper`
- `ProductDetailImgMapper productDetailImgMapper`
- （同服务内）`BrandInfoMapper brandInfoMapper`
- （同服务内）`CategoryInfoMapper categoryInfoMapper`
- （同服务内）`SpecInfoMapper specInfoMapper`

##### 5.3.2.1 pageProductList — 分页查询商品列表

1. 入口 debug 日志：`商品分页查询：spuName={}, brandId={}, categoryId={}, publishStatus={}, pageNum={}, pageSize={}`
2. 构建 `LambdaQueryWrapper<ProductSpu>`，条件：
   - `spuName` 非空时：`like(ProductSpu::getSpuName, spuName)`
   - `brandId` 非空时：`eq(ProductSpu::getBrandId, brandId)`
   - `categoryId` 非空时：`eq(ProductSpu::getCategoryId, categoryId)`
   - `publishStatus` 非空时：`eq(ProductSpu::getPublishStatus, publishStatus)`
3. 创建 `Page<ProductSpu>` 分页对象，调用 `productSpuMapper.selectPage(page, wrapper)`
4. 遍历分页结果每条 SPU：
   - 根据 `brandId` 查询 `brandInfoMapper.selectById(brandId)` 获取品牌名称
   - 根据 `categoryId` 查询分类表并递归拼接完整路径（一级 > 二级 > 三级）
5. 组装为 `List<ProductSpuListVO>`，设置 publishStatusText（publishStatus=1 → "已上架"，0 → "已下架"）
6. 完成 info 日志：`商品分页查询完成，总条数：{}`
7. 返回分页结果

##### 5.3.2.2 getProductDetail — 查询商品详情

1. 入口 debug 日志：`商品详情查询：spuId={}`
2. 校验：SPU 存在且未删除，不存在则抛出业务异常 "商品不存在"
3. 查询 SPU 基本信息：`productSpuMapper.selectById(id)`
4. 查询 SKU 列表：`productSkuMapper.selectList(new LambdaQueryWrapper<ProductSku>().eq(ProductSku::getSpuId, spuId))`
5. 查询轮播图列表：`productCarouselMapper.selectList(new LambdaQueryWrapper<ProductCarousel>().eq(ProductCarousel::getSpuId, spuId).orderByAsc(ProductCarousel::getImgSort))`
6. 查询详情图列表：`productDetailImgMapper.selectList(new LambdaQueryWrapper<ProductDetailImg>().eq(ProductDetailImg::getSpuId, spuId).orderByAsc(ProductDetailImg::getImgSort))`
7. 查询品牌名称
8. 查询分类完整路径
9. 将 SKU 的 spec_value JSON 字符串解析为 `List<SpecValueItemVO>`
10. 组装为 `ProductSpuDetailVO` 返回
11. 完成 info 日志：`商品详情查询完成：spuName={}`

##### 5.3.2.3 saveProduct — 新增商品

1. 入口 debug 日志：`保存商品：spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}, carouselCount={}, detailImgCount={}`
2. 校验参数完整性和业务规则：
   - SPU 名称非空
   - 分类 ID 有效：`categoryInfoMapper.selectById(categoryId)` 存在且 categoryLevel = 3，否则抛出 "分类无效（分类不存在或不是三级分类）"
   - 品牌 ID 有效：`brandInfoMapper.selectById(brandId)` 存在且未删除，否则抛出 "品牌无效（品牌不存在或已删除）"
   - 规格模板 ID 有效：`specInfoMapper.selectById(specId)` 存在且未删除，否则抛出 "规格模板无效"
   - 轮播图列表非空，否则抛出 "轮播图不能为空"
   - 详情图列表非空，否则抛出 "详情图不能为空"
   - SKU 列表非空，否则抛出 "SKU 列表不能为空"
   - 每条 SKU 售价 > 0，否则抛出 "SKU 售价必须大于 0"
   - 每条 SKU 总库存 >= 0，否则抛出 "SKU 总库存必须大于等于 0"
   - 校验失败打印 warn 日志：`商品参数校验失败：原因={...}`
3. **事务开始**（`@Transactional`）。
4. 保存 SPU 基本信息：`productSpuMapper.insert(productSpu)`，获取 SPU ID。
5. 根据 SPU ID 按序生成 SKU 编码（格式：SPU_ID + 三位序号，如 1000001、1000002...）。
6. 遍历 SKU 列表设置 spuId、skuCode、计算 stockAvailable = stockTotal - stockLocked，批量保存：`productSkuMapper.insert(sku)`。
7. 批量保存轮播图列表：遍历设置 spuId，`productCarouselMapper.insert(carousel)`。
8. 批量保存详情图列表：遍历设置 spuId，`productDetailImgMapper.insert(detailImg)`。
9. **事务提交**。
10. 完成 info 日志：`保存商品成功：spuId={}, spuName={}, skuCount={}`
11. 返回 SPU ID

##### 5.3.2.4 updateProduct — 编辑商品

1. 入口 debug 日志：`更新商品：spuId={}, spuName={}, skuCount={}`
2. 校验商品存在：`productSpuMapper.selectById(dto.getId())` 非空，否则抛出 "商品不存在"
3. 校验商品处于下架状态：publishStatus = 0，否则打印 warn 日志 `编辑校验失败：spuId={}, 原因={商品已上架}`，抛出 "商品已上架，不允许编辑"
4. 参数校验（同新增第 2 步）
5. **事务开始**。
6. 更新 SPU 基本信息：`productSpuMapper.updateById(productSpu)`
7. SKU 列表"先删后增"：
   - 批量逻辑删除旧 SKU：`productSkuMapper.update(null, new LambdaUpdateWrapper<ProductSku>().eq(ProductSku::getSpuId, spuId).set(ProductSku::getIsDeleted, 1))`
   - 重新生成 SKU 编码
   - 批量插入新 SKU 列表
8. 轮播图列表"先删后增"：批量逻辑删除旧记录 + 批量插入新记录
9. 详情图列表"先删后增"：批量逻辑删除旧记录 + 批量插入新记录
10. **事务提交**。
11. 完成 info 日志：`更新商品成功：spuId={}, spuName={}`

##### 5.3.2.5 deleteProduct — 删除商品

1. 入口 debug 日志：`删除商品：spuId={}`
2. 校验商品存在且未删除
3. 校验商品处于下架状态（publishStatus = 0），否则打印 warn 日志 `删除校验失败：spuId={}, 原因={商品已上架}`，抛出 "商品已上架，不允许删除"
4. **事务开始**。
5. 逻辑删除 SPU：`productSpuMapper.updateById(spu)` 设置 isDeleted = 1
6. 逻辑删除所有 SKU：`productSkuMapper.update(null, wrapper.eq(ProductSku::getSpuId, spuId).set(ProductSku::getIsDeleted, 1))`
7. 逻辑删除所有轮播图：`productCarouselMapper.update(null, wrapper.eq(ProductCarousel::getSpuId, spuId).set(ProductCarousel::getIsDeleted, 1))`
8. 逻辑删除所有详情图：`productDetailImgMapper.update(null, wrapper.eq(ProductDetailImg::getSpuId, spuId).set(ProductDetailImg::getIsDeleted, 1))`
9. **事务提交**。
10. 完成 info 日志：`删除商品成功：spuId={}, spuName={}`

##### 5.3.2.6 publishProduct — 上架商品

1. 入口 debug 日志：`上架商品：spuId={}`
2. 校验商品存在且未删除，publishStatus = 0，否则抛出对应错误（"商品不存在" 或 "商品已是上架状态"）
3. 校验上架条件：
   - 轮播图至少一张：查询 count > 0，否则打印 warn 日志 `上架校验失败：spuId={}, 原因={缺少轮播图}`，抛出 "上架条件不满足：缺少轮播图"
   - 详情图至少一张：查询 count > 0，否则抛出 "上架条件不满足：缺少详情图"
   - 至少存在一个 stock_available > 0 的 SKU，否则抛出 "上架条件不满足：无可售 SKU"
4. 更新 publishStatus = 1：`productSpuMapper.updateById(spu)`
5. 完成 info 日志：`上架商品成功：spuId={}, spuName={}`

##### 5.3.2.7 unpublishProduct — 下架商品

1. 入口 debug 日志：`下架商品：spuId={}`
2. 校验商品存在且未删除，publishStatus = 1，否则抛出对应错误（"商品不存在" 或 "商品已是下架状态"）
3. 更新 publishStatus = 0：`productSpuMapper.updateById(spu)`
4. 完成 info 日志：`下架商品成功：spuId={}, spuName={}`

### 5.4 Mapper 层

#### 5.4.1 ProductSpuMapper

- **类路径**：`com.atguigu.gmall.product.info.mapper.ProductSpuMapper`
- **继承**：`BaseMapper<ProductSpu>`
- **说明**：对应 gmall_product_spu 表。使用 MyBatis Plus 内置方法：
  - `selectPage(page, wrapper)`：分页查询商品列表，配合 LambdaQueryWrapper 按 spuName 模糊匹配、brandId/categoryId/publishStatus 精确匹配
  - `selectById(id)`：根据 ID 查询商品 SPU
  - `insert(entity)`：插入商品 SPU
  - `updateById(entity)`：根据 ID 更新商品 SPU（含 is_deleted 逻辑删除和 publishStatus 状态更新）
  - 不编写 XML SQL

#### 5.4.2 ProductSkuMapper

- **类路径**：`com.atguigu.gmall.product.info.mapper.ProductSkuMapper`
- **继承**：`BaseMapper<ProductSku>`
- **说明**：对应 gmall_product_sku 表。使用 MyBatis Plus 内置方法：
  - `selectList(wrapper)`：按 spu_id 查询 SKU 列表
  - `insert(entity)`：插入单条 SKU（批量插入时循环调用）
  - `update(null, wrapper)`：配合 LambdaUpdateWrapper 按 spu_id 批量逻辑删除（set is_deleted = 1）
  - 不编写 XML SQL

#### 5.4.3 ProductCarouselMapper

- **类路径**：`com.atguigu.gmall.product.info.mapper.ProductCarouselMapper`
- **继承**：`BaseMapper<ProductCarousel>`
- **说明**：对应 gmall_product_carousel 表。使用 MyBatis Plus 内置方法：
  - `selectList(wrapper)`：按 spu_id 查询轮播图列表，orderByAsc imgSort
  - `insert(entity)`：插入单条轮播图
  - `update(null, wrapper)`：配合 LambdaUpdateWrapper 按 spu_id 批量逻辑删除
  - 不编写 XML SQL

#### 5.4.4 ProductDetailImgMapper

- **类路径**：`com.atguigu.gmall.product.info.mapper.ProductDetailImgMapper`
- **继承**：`BaseMapper<ProductDetailImg>`
- **说明**：对应 gmall_product_detail_img 表。使用 MyBatis Plus 内置方法：
  - `selectList(wrapper)`：按 spu_id 查询详情图列表，orderByAsc imgSort
  - `insert(entity)`：插入单条详情图
  - `update(null, wrapper)`：配合 LambdaUpdateWrapper 按 spu_id 批量逻辑删除
  - 不编写 XML SQL

## 6. 前端设计

### 6.1 商品列表页（index.vue）

- **文件路径**：`project/gmall2026-admin-frontend/src/views/product/info/index.vue`

#### 6.1.1 状态变量

| 变量名 | 类型 | 说明 |
|---|---|---|
| productList | ref\<ProductSpuListVO[]\> | 商品列表数据 |
| loading | ref\<boolean\> | 表格加载状态，默认 true |
| total | ref\<number\> | 总条数 |
| brandList | ref\<BrandListVO[]\> | 品牌下拉数据源 |
| categoryTree | ref\<CategoryTreeNode[]\> | 分类树数据 |
| queryParams | reactive | 查询参数对象：{ spuName, brandId, categoryId, publishStatus, pageNum(1), pageSize(10) } |

#### 6.1.2 模板结构

- **搜索区（第一行）**（`<el-form :inline="true">`）：
  - 商品名称输入框：`<el-input v-model="queryParams.spuName" placeholder="请输入商品名称" clearable @keyup.enter="handleSearch" />`
  - 品牌下拉：`<el-select v-model="queryParams.brandId" placeholder="请选择品牌" clearable>`，选项来自 brandList
  - 搜索按钮：`<el-button type="primary" icon="Search" @click="handleSearch">搜索</el-button>`
  - 重置按钮：`<el-button icon="Refresh" @click="handleReset">重置</el-button>`

- **搜索区（第二行）**（`<el-form :inline="true">`）：
  - 分类级联选择器：`<el-cascader v-model="queryParams.categoryId" :options="categoryTree" :props="{ checkStrictly: true, value: 'id', label: 'categoryName', children: 'children', emitPath: false }" placeholder="请选择分类" clearable />`
  - 状态下拉：`<el-select v-model="queryParams.publishStatus" placeholder="上下架状态" clearable>`，选项"已上架"(1)、"已下架"(0)

- **操作区**：
  - 新增商品按钮：`v-hasPermi="['product:info:add']"`，`type="primary" plain icon="Plus"`，点击跳转 `/product/info/edit`

- **商品列表区**（`<el-table>`）：
  - 列定义：

| prop/label | 宽度 | 对齐 | 特殊渲染 |
|---|---|---|---|
| spuName / 商品名称 | min-width="150" | - | - |
| brandName / 品牌 | min-width="100" | - | - |
| categoryName / 分类 | min-width="200" | - | template 插槽渲染 |
| unit / 计量单位 | width="80" | center | - |
| publishStatus / 状态 | width="100" | center | `<el-tag>`：1→success"已上架"，0→info"已下架" |
| createTime / 创建时间 | width="180" | center | parseTime 格式化 |
| updateTime / 更新时间 | width="180" | center | parseTime 格式化 |
| 操作 | width="240" | center | 动态显示查看/编辑/上架/下架/删除按钮 |

  - 操作列按钮逻辑：
    - 上架状态（publishStatus === 1）：显示"查看"(v-hasPermi="product:info:query")、"下架"(v-hasPermi="product:info:publish")
    - 下架状态（publishStatus !== 1）：显示"编辑"(v-hasPermi="product:info:edit")、"上架"(v-hasPermi="product:info:publish")、"删除"(v-hasPermi="product:info:remove")
  - 按钮样式：link 类型，编辑=primary、上架=success、下架=warning、删除=danger

- **分页区**：`<el-pagination>` 绑定 total、page-sizes="[10, 20, 50, 100]"，右对齐

- **空数据**：`<el-empty v-if="!loading && productList.length === 0" description="暂无商品数据，请先新增商品" />`

#### 6.1.3 方法清单

| 方法名 | 说明 |
|---|---|
| loadBrandList() | 加载品牌全部列表作为下拉数据源 |
| loadCategoryTree() | 加载分类树数据用于级联选择器 |
| getList() | 调用 getProductList API 查询商品分页列表 |
| handleSearch() | 重置 pageNum=1 后查询 |
| handleReset() | 清空所有筛选条件，以默认条件查询 |
| handleAdd() | 跳转编辑页（新增模式，无参数） |
| handleView(row) | 跳转编辑页（查看模式，query: { id, mode: 'view' }） |
| handleEdit(row) | 跳转编辑页（编辑模式，query: { id }） |
| handlePublish(row) | 调用 publishProduct API，成功后提示并刷新 |
| handleUnpublish(row) | 弹出确认框后调用 unpublishProduct API，成功后提示并刷新 |
| handleDelete(row) | 弹出确认框后调用 deleteProduct API，成功后提示并刷新 |
| handleSizeChange(val) | 修改 pageSize 后重新查询 |
| handleCurrentChange(val) | 修改 pageNum 后重新查询 |

### 6.2 商品编辑页（edit.vue）

- **文件路径**：`project/gmall2026-admin-frontend/src/views/product/info/edit.vue`

#### 6.2.1 状态变量

| 变量名 | 类型 | 说明 |
|---|---|---|
| mode | ref\<string\> | 页面模式：'add' / 'edit' / 'view' |
| spuId | ref\<number \| undefined\> | 编辑/查看模式下的 SPU ID |
| submitLoading | ref\<boolean\> | 保存按钮 loading 状态 |
| formRef | ref\<FormInstance\> | 表单引用 |
| categoryTree | ref\<CategoryTreeNode[]\> | 分类树数据 |
| brandList | ref\<BrandListVO[]\> | 品牌列表（按分类加载） |
| specList | ref\<SpecDetailVO[]\> | 规格模板列表（按分类加载） |
| selectedSpec | ref\<SpecDetailVO \| null\> | 当前选中的规格模板详情 |
| predictedSkuCount | ref\<number\> | 笛卡尔积预计生成 SKU 数量 |
| uploadUrl | ref\<string\> | 上传接口 URL（baseApi + '/file/upload'） |
| uploadHeaders | ref\<Record\<string, string\>\> | 上传请求头（Authorization: Bearer + token） |
| batchDialogVisible | ref\<boolean\> | 批量填充弹窗可见性 |
| batchForm | reactive | 批量填充表单：{ price, stockTotal } |
| publishStatus | ref\<number\> | 上架状态：0-下架，1-上架，编辑/查看模式回显 |
| manualSkuDialogVisible | ref\<boolean\> | 手动添加 SKU 弹窗可见性 |
| manualSkuForm | ref\<Record\<string, string\>\> | 手动添加 SKU 表单，key 为规格项名，value 为所选规格值 |
| submitForm | reactive\<ProductSpuSaveDTO\> | 提交表单：{ spuName, brandId, categoryId, unit, specId, skuList[], carouselImgList[], detailImgList[] } |

#### 6.2.2 模板结构

- **页面标题区**：`<template #header>` 根据 mode 展示不同标题 —— "新增商品" / "编辑商品" / "商品详情"

- **基础信息区**（`<el-form :disabled="mode === 'view'"`>）：
  - 商品名称：`<el-input v-model="submitForm.spuName" maxlength="200" show-word-limit />`
  - 三级分类：`<el-cascader v-model="submitForm.categoryId" :props="{ checkStrictly: false, emitPath: false }" @change="handleCategoryChange" />`
  - 品牌：`<el-select v-model="submitForm.brandId">` 选项来自 brandList，分类下无品牌时显示 "该分类下暂无绑定品牌"
  - 计量单位：`<el-select v-model="submitForm.unit">` 固定选项（件/台/个/箱）

- **上架状态区**（`<el-card>`）：
  - 新增模式：提示 "新增商品保存后默认为下架状态，需在列表页手动上架"
  - 编辑/查看模式：`<el-tag>` 展示当前上下架状态（上架=success绿色，下架=info灰色）

- **轮播图区**（`<el-card>`）：
  - 图片网格（`.image-grid` flex-wrap）：每张图片为卡片（边框圆角），含 `<el-image>`(120x120px) + `<el-input-number>` 排序号 + 删除按钮
  - 上传组件：`<el-upload action="/file/upload" list-type="picture-card" :before-upload="handleBeforeUpload" :on-success="handleCarouselUploadSuccess" />`
  - 查看模式下不显示上传和删除按钮
  - 空数据提示："至少上传一张轮播图"

- **规格选择区**（`<el-card>`）：
  - 未选择分类时：提示 "请先选择三级分类"（居中灰色文字）
  - 已选择分类后：
    - `<el-radio-group v-model="submitForm.specId" @change="handleSpecChange">`
    - 选中规格后：`<el-tag>` 展示规格项和值列表（格式 "规格项名：值1、值2、值3"）
    - `<el-alert type="info">` 提示 "预计生成 N 个 SKU"
    - 操作按钮：1 自动生成 SKU（primary）、2 手动添加 SKU（default）、3 批量填充库存/售价按钮（warning plain，SKU 为空时禁用） 
    - 查看模式下所有操作按钮不显示

- **SKU 矩阵列表区**（`<el-card>`）：
  - SKU 表格（`<el-table border>`）：

| 列 | 宽度 | 对齐 | 渲染方式 |
|---|---|---|---|
| SKU 编码 | 110 | center | 灰色只读文字，新增时为 "-" |
| 规格组合 | min-width=200 | - | JSON 解析后格式化为 "颜色：黑色 / 内存：8GB" |
| 缩略图 | 100 | center | `<el-image>` 60x60px + 上传按钮 |
| 售价(元) | 140 | center | `<el-input-number :precision="2" :min="0" controls-position="right">` |
| 总库存 | 110 | center | `<el-input-number :min="0" controls-position="right">` |
| 可用库存 | 110 | center | 只读文字，= 总库存 - 锁定库存 |
| 锁定库存 | 110 | center | 只读文字 |
| 已售 | 90 | center | 只读文字，展示 soldNum，默认 0 |
| 操作 | 80 | center | 删除按钮，查看模式不显示 |

  - 空数据：`<el-empty description="请选择规格模板并点击自动生成 SKU，或手动添加 SKU 规格" />`

- **详情图区**（`<el-card>`）：结构同轮播图区

- **底部操作栏**（居中）：
  - 保存按钮：`v-if="mode !== 'view'" type="primary" :loading="submitLoading"`
  - 取消按钮：`@click="handleCancel"`

- **手动添加 SKU 弹窗**（`<el-dialog title="手动添加 SKU"`）：
  - 展示当前规格模板的所有规格项，每个规格项对应一个下拉选择框（`<el-select>`），选项为该项的 valueList
  - 确定 / 取消按钮
  - 确定后校验所选规格组合不与已有 SKU 的 specValue 重复，通过后生成一行 SKU

- **批量填充弹窗**（`<el-dialog>`）：
  - 售价输入框：`<el-input-number :precision="2" :min="0">`
  - 总库存输入框：`<el-input-number :min="0">`
  - 确定 / 取消按钮

#### 6.2.3 表单校验规则

| 字段 | 规则 |
|---|---|
| spuName | `[{ required: true, message: '请输入商品名称', trigger: 'blur' }, { max: 200, message: '商品名称不超过200字符', trigger: 'blur' }]` |
| categoryId | `[{ required: true, message: '请选择三级分类', trigger: 'change' }]` |
| brandId | `[{ required: true, message: '请选择品牌', trigger: 'change' }]` |
| unit | `[{ required: true, message: '请选择计量单位', trigger: 'change' }]` |

**保存自定义校验**（表单校验通过后额外执行）：
- 轮播图列表 length > 0，否则提示 "请至少上传一张轮播图"
- 详情图列表 length > 0，否则提示 "请至少上传一张详情图"
- specId 非空，否则提示 "请选择规格模板"
- SKU 列表 length > 0，否则提示 "请生成 SKU 列表"
- 遍历每条 SKU：price > 0，否则提示 "第 N 行 SKU 售价必须大于 0"；stockTotal >= 0，否则提示 "第 N 行 SKU 总库存必须大于等于 0"

#### 6.2.4 方法清单

| 方法名 | 说明 |
|---|---|
| initPage() | 页面初始化：判断模式（路由无 query → add；有 id + mode='view' → view；仅有 id → edit），加载分类树，编辑/查看模式时加载商品详情 |
| loadCategoryTree() | 加载分类树数据 |
| loadProductDetail(id) | 调用 getProductDetail API，回显所有字段到 submitForm（含 SPU/SKU/轮播图/详情图），SKU 的 specValue JSON 序列化存储 |
| handleCategoryChange(val) | 分类变更：清空 brandId/specId/skuList/selectedSpec/predictedSkuCount/brandList/specList，调用 loadBrandList 和 loadSpecList |
| loadBrandList(categoryId) | 调用 getBrandsByCategory API 加载品牌列表 |
| loadSpecList(categoryId, selectedSpecId?) | 调用 getSpecByCategory API 加载规格列表，编辑模式下回显高亮已选规格 |
| handleSpecChange(specId) | 规格变更：编辑模式下已有 SKU 时弹出确认 "将清除已有 SKU 组合并重新生成，确认继续？"，确认后执行 selectSpec |
| selectSpec(specId) | 从 specList 查找选中规格，设置 selectedSpec，计算笛卡尔积 |
| calcCartesianProduct(specItems) | 计算笛卡尔积生成数：`valueList长度相乘` |
| handleAutoGenerateSku() | 自动生成 SKU：笛卡尔积算法生成所有规格组合，每条 SKU 的 specValue JSON 序列化，skuName = spuName + 空格 + 规格值以空格连接 |
| generateCombinations(specItems) | 递归笛卡尔积算法 |
| handleManualAddSku() | 打开"手动添加 SKU"弹窗：重置 manualSkuForm，为每个规格项设置空值，显示弹窗 |
| handleManualSkuConfirm() | 手动添加 SKU 确认：校验所有规格项已选择 → 构建 specValue JSON → 校验不重复 → 生成 SKU 行追加到列表 → 关闭弹窗 |
| handleRemoveSku(index) | 从 skuList 移除指定下标 SKU |
| formatSpecValueDisplay(specValueStr) | JSON 解析后格式化为 "key：value / key：value" |
| handleOpenBatchDialog() | 打开批量填充弹窗 |
| handleBatchFill() | 至少填写一项，遍历所有 SKU 填充售价和/或总库存，重新计算 stockAvailable |
| handleBeforeUpload(file) | 上传前校验：仅 image/* 类型、不超过 5MB |
| handleCarouselUploadSuccess(response) | 轮播图上传成功：追加到 carouselImgList |
| handleDetailImgUploadSuccess(response) | 详情图上传成功：追加到 detailImgList |
| handleSkuImgUploadSuccess(response, index) | SKU 缩略图上传成功：设置对应 SKU 的 skuImg |
| handleRemoveCarousel(index) | 从 carouselImgList 移除指定下标图片 |
| handleRemoveDetailImg(index) | 从 detailImgList 移除指定下标图片 |
| handleSubmit() | 表单校验 → 自定义校验 → 编辑模式调用 updateProduct / 新增模式调用 addProduct → 成功提示并跳转列表页 |
| handleCancel() | 跳转回 `/product/info` |

### 6.3 前端 API 封装（info.ts）

- **文件路径**：`project/gmall2026-admin-frontend/src/api/product/info.ts`

| 方法名 | 请求方式 | 接口路径 | 参数 | 说明 |
|---|---|---|---|---|
| getProductList | GET | /product/info/list | { spuName?, brandId?, categoryId?, publishStatus?, pageNum, pageSize } | 分页查询商品列表 |
| getProductDetail | GET | /product/info/{id} | id | 查询商品详情 |
| addProduct | POST | /product/info | data(ProductSpuSaveDTO) | 新增商品 |
| updateProduct | PUT | /product/info | data(ProductSpuSaveDTO) | 编辑商品 |
| deleteProduct | DELETE | /product/info/{id} | id | 删除商品 |
| publishProduct | PUT | /product/info/{id}/publish | id | 上架商品 |
| unpublishProduct | PUT | /product/info/{id}/unpublish | id | 下架商品 |

每个方法内部调用若依封装的 `request` 方法，传入 method、url、params 或 data。

### 6.4 前端类型定义（info.ts）

- **文件路径**：`project/gmall2026-admin-frontend/src/types/api/product/info.ts`

| 类型名 | 说明 | 核心字段 |
|---|---|---|
| ProductSpuListVO | 商品列表返回对象 | id, spuName, brandName, categoryName, unit, publishStatus, publishStatusText, createTime, updateTime |
| ProductSpuDetailVO | 商品详情返回对象 | id, spuName, publishStatus, brandId, brandName, categoryId, categoryPath, unit, specId, skuList[], carouselImgList[], detailImgList[], createTime, updateTime |
| ProductSkuListVO | SKU 列表返回对象 | id, spuId, skuCode, specId, specValue: SpecValueItemVO[], skuName, skuImg, price, stockTotal, stockLocked, stockAvailable, soldNum |
| SpecValueItemVO | 规格值项 | key, value |
| ProductCarouselVO | 轮播图返回对象 | id, spuId, imgUrl, imgSort |
| ProductDetailImgVO | 详情图返回对象 | id, spuId, imgUrl, imgSort |
| ProductSpuSaveDTO | 商品新增/编辑请求参数 | id?, spuName, brandId, categoryId, unit, specId, skuList[], carouselImgList[], detailImgList[] |
| ProductSkuSaveDTO | SKU 保存请求参数 | id?, specId, specValue(string), skuName, skuImg?, price, stockTotal, stockLocked?, stockAvailable?, soldNum? |
| CarouselImgDTO | 轮播图 DTO | imgUrl, imgSort |
| DetailImgDTO | 详情图 DTO | imgUrl, imgSort |

## 7. 接口契约

### 7.1 统一响应结构

所有接口遵循若依统一响应格式 `AjaxResult`：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

分页接口 data 结构：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {
    "total": 25,
    "pages": 3,
    "current": 1,
    "size": 10,
    "records": [...]
  }
}
```

### 7.2 分页查询商品列表

- **路径**：`GET /product/info/list`
- **权限**：product:info:list

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| spuName | String | 否 | 商品名称，模糊搜索 |
| brandId | Long | 否 | 品牌 ID |
| categoryId | Long | 否 | 分类 ID（任意层级） |
| publishStatus | Integer | 否 | 上下架状态：0-下架，1-上架 |
| pageNum | Integer | 是 | 页码，默认 1 |
| pageSize | Integer | 是 | 每页条数，默认 10 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {
    "total": 25,
    "pages": 3,
    "current": 1,
    "size": 10,
    "records": [
      {
        "id": 1000,
        "spuName": "iPhone 15",
        "brandName": "苹果",
        "categoryName": "手机通讯 > 智能手机 > 5G手机",
        "unit": "台",
        "publishStatus": 1,
        "publishStatusText": "已上架",
        "createTime": "2026-05-27 10:00:00",
        "updateTime": "2026-05-27 10:00:00"
      }
    ]
  }
}
```

### 7.3 查询商品详情

- **路径**：`GET /product/info/{id}`
- **权限**：product:info:query

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SPU ID，路径参数 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {
    "id": 1000,
    "spuName": "iPhone 15",
    "publishStatus": 0,
    "brandId": 5,
    "brandName": "苹果",
    "categoryId": 10,
    "categoryPath": "手机通讯 > 智能手机 > 5G手机",
    "unit": "台",
    "specId": 1,
    "skuList": [
      {
        "id": 1,
        "spuId": 1000,
        "skuCode": "1000001",
        "specId": 1,
        "specValue": [
          { "key": "颜色", "value": "黑色" },
          { "key": "内存", "value": "8GB" }
        ],
        "skuName": "iPhone 15 黑色 8GB",
        "skuImg": "http://minio-server/bucket/iphone15-black.jpg",
        "price": 5999.00,
        "stockTotal": 100,
        "stockLocked": 0,
        "stockAvailable": 100,
        "soldNum": 0
      }
    ],
    "carouselImgList": [
      { "id": 1, "spuId": 1000, "imgUrl": "http://minio-server/bucket/iphone15-banner1.jpg", "imgSort": 0 }
    ],
    "detailImgList": [
      { "id": 1, "spuId": 1000, "imgUrl": "http://minio-server/bucket/iphone15-detail1.jpg", "imgSort": 0 }
    ],
    "createTime": "2026-05-27 10:00:00",
    "updateTime": "2026-05-27 10:00:00"
  }
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品不存在 |

### 7.4 新增商品

- **路径**：`POST /product/info`
- **权限**：product:info:add

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| spuName | String | 是 | 商品名称，最大 200 字符 |
| brandId | Long | 是 | 品牌 ID |
| categoryId | Long | 是 | 三级分类 ID |
| unit | String | 是 | 计量单位 |
| specId | Long | 是 | 规格模板 ID |
| skuList | List\<ProductSkuSaveDTO\> | 是 | SKU 列表，至少 1 条 |
| carouselImgList | List\<CarouselImgDTO\> | 是 | 轮播图列表，至少 1 条 |
| detailImgList | List\<DetailImgDTO\> | 是 | 详情图列表，至少 1 条 |

**请求示例**：

```json
{
  "spuName": "iPhone 15",
  "brandId": 5,
  "categoryId": 10,
  "unit": "台",
  "specId": 1,
  "skuList": [
    {
      "specId": 1,
      "specValue": "[{\"key\":\"颜色\",\"value\":\"黑色\"},{\"key\":\"内存\",\"value\":\"8GB\"}]",
      "skuName": "iPhone 15 黑色 8GB",
      "skuImg": "http://minio-server/bucket/iphone15-black.jpg",
      "price": 5999.00,
      "stockTotal": 100,
      "stockLocked": 0,
      "stockAvailable": 100,
      "soldNum": 0
    }
  ],
  "carouselImgList": [
    { "imgUrl": "http://minio-server/bucket/iphone15-banner1.jpg", "imgSort": 0 }
  ],
  "detailImgList": [
    { "imgUrl": "http://minio-server/bucket/iphone15-detail1.jpg", "imgSort": 0 }
  ]
}
```

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": { "id": 1000 }
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品名称不能为空 |
| 400 | 分类无效（分类不存在或不是三级分类） |
| 400 | 品牌无效（品牌不存在或已删除） |
| 400 | 规格模板无效 |
| 400 | 轮播图不能为空 |
| 400 | 详情图不能为空 |
| 400 | SKU 列表不能为空 |
| 400 | SKU 售价必须大于 0 |
| 400 | SKU 总库存必须大于等于 0 |

### 7.5 编辑商品

- **路径**：`PUT /product/info`
- **权限**：product:info:edit

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SPU ID |
| 其他参数同新增 | | | |

**请求示例**：同新增，增加 `"id": 1000`

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品不存在 |
| 400 | 商品已上架，不允许编辑 |
| 其他同新增错误码 | |

### 7.6 删除商品

- **路径**：`DELETE /product/info/{id}`
- **权限**：product:info:remove

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SPU ID，路径参数 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品不存在 |
| 400 | 商品已上架，不允许删除 |

### 7.7 上架商品

- **路径**：`PUT /product/info/{id}/publish`
- **权限**：product:info:publish

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SPU ID，路径参数 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品不存在 |
| 400 | 商品已是上架状态 |
| 400 | 上架条件不满足（缺少轮播图/缺少详情图/无可售 SKU） |

### 7.8 下架商品

- **路径**：`PUT /product/info/{id}/unpublish`
- **权限**：product:info:publish

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SPU ID，路径参数 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 商品不存在 |
| 400 | 商品已是下架状态 |

## 8. 权限配置

### 8.1 权限标识清单

| 权限标识 | 权限名称 | 类型 | 说明 |
|---|---|---|---|
| product:info:list | 商品列表查询 | 菜单+接口 | 商品信息管理菜单入口和商品分页查询接口 |
| product:info:query | 商品详情查询 | 按钮+接口 | 查看商品详情（上架商品查看按钮） |
| product:info:add | 商品新增 | 按钮+接口 | 新增商品和保存接口 |
| product:info:edit | 商品编辑 | 按钮+接口 | 编辑商品和更新接口 |
| product:info:remove | 商品删除 | 按钮+接口 | 删除商品接口 |
| product:info:publish | 商品上下架 | 按钮+接口 | 上架和下架操作接口 |

### 8.2 菜单配置

- 菜单名称：商品信息管理
- 上级菜单：商品管理（product）
- 菜单路径：product/info
- 组件路径：product/info/index
- 权限标识：product:info:list

## 9. 日志点清单

### 9.1 后端日志点

| 位置 | 级别 | 内容格式 |
|---|---|---|
| ProductInfoController.getProductList | debug | `商品分页查询请求：spuName={}, brandId={}, categoryId={}, publishStatus={}, pageNum={}, pageSize={}` |
| ProductInfoController.getProductList | info | `商品分页查询完成，总条数：{}` |
| ProductInfoController.getProductDetail | debug | `商品详情查询：spuId={}` |
| ProductInfoController.getProductDetail | info | `商品详情查询完成：spuName={}` |
| ProductInfoController.addProduct | debug | `新增商品请求：spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}` |
| ProductInfoController.addProduct | info | `新增商品成功：spuId={}, spuName={}, skuCount={}` |
| ProductInfoController.updateProduct | debug | `编辑商品请求：spuId={}, spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}` |
| ProductInfoController.updateProduct | info | `编辑商品成功：spuId={}, spuName={}` |
| ProductInfoController.deleteProduct | debug | `删除商品请求：spuId={}` |
| ProductInfoController.deleteProduct | info | `删除商品成功：spuId={}, spuName={}` |
| ProductInfoController.publishProduct | debug | `上架商品请求：spuId={}` |
| ProductInfoController.publishProduct | info | `上架商品成功：spuId={}, spuName={}` |
| ProductInfoController.unpublishProduct | debug | `下架商品请求：spuId={}` |
| ProductInfoController.unpublishProduct | info | `下架商品成功：spuId={}, spuName={}` |
| ProductInfoServiceImpl.saveProduct 入口 | debug | `保存商品：spuName={}, brandId={}, categoryId={}, specId={}, skuCount={}, carouselCount={}, detailImgCount={}` |
| ProductInfoServiceImpl.saveProduct 完成 | info | `保存商品成功：spuId={}, spuName={}, skuCount={}` |
| ProductInfoServiceImpl.saveProduct 校验失败 | warn | `商品参数校验失败：原因={分类无效/品牌无效/规格无效/轮播图为空/详情图为空/SKU列表为空/SKU售价无效}` |
| ProductInfoServiceImpl.updateProduct 入口 | debug | `更新商品：spuId={}, spuName={}, skuCount={}` |
| ProductInfoServiceImpl.updateProduct 完成 | info | `更新商品成功：spuId={}, spuName={}` |
| ProductInfoServiceImpl.updateProduct 校验失败 | warn | `编辑校验失败：spuId={}, 原因={商品不存在/商品已上架}` |
| ProductInfoServiceImpl.deleteProduct 入口 | debug | `删除商品：spuId={}` |
| ProductInfoServiceImpl.deleteProduct 完成 | info | `删除商品成功：spuId={}, spuName={}` |
| ProductInfoServiceImpl.deleteProduct 校验失败 | warn | `删除校验失败：spuId={}, 原因={商品不存在/商品已上架}` |
| ProductInfoServiceImpl.publishProduct 入口 | debug | `上架商品：spuId={}` |
| ProductInfoServiceImpl.publishProduct 完成 | info | `上架商品成功：spuId={}, spuName={}` |
| ProductInfoServiceImpl.publishProduct 校验失败 | warn | `上架校验失败：spuId={}, 原因={缺少轮播图/缺少详情图/无可售SKU}` |
| ProductInfoServiceImpl.unpublishProduct 入口 | debug | `下架商品：spuId={}` |
| ProductInfoServiceImpl.unpublishProduct 完成 | info | `下架商品成功：spuId={}, spuName={}` |

### 9.2 前端日志点

| 位置 | 内容格式 |
|---|---|
| index.vue getList 调用前 | `console.log('商品列表查询参数：', queryParams)` |
| index.vue getList 调用后 | `console.log('商品列表查询结果：', response)` |
| index.vue handlePublish 调用前 | `console.log('上架商品，ID：', row.id)` |
| index.vue handlePublish 调用后 | `console.log('上架商品结果：', response)` |
| index.vue handleUnpublish 调用前 | `console.log('下架商品，ID：', row.id)` |
| index.vue handleUnpublish 调用后 | `console.log('下架商品结果：', response)` |
| index.vue handleDelete 调用前 | `console.log('删除商品，ID：', row.id)` |
| index.vue handleDelete 调用后 | `console.log('删除商品结果：', response)` |
| edit.vue loadCategoryTree 调用后 | `console.log('分类树数据：', response)` |
| edit.vue loadBrandList 调用前 | `console.log('按分类查询品牌，categoryId：', categoryId)` |
| edit.vue loadBrandList 调用后 | `console.log('分类品牌列表：', response)` |
| edit.vue loadSpecList 调用前 | `console.log('按分类查询规格，categoryId：', categoryId)` |
| edit.vue loadSpecList 调用后 | `console.log('分类规格列表：', response)` |
| edit.vue loadProductDetail 调用前 | `console.log('获取商品详情，ID：', id)` |
| edit.vue loadProductDetail 调用后 | `console.log('商品详情数据：', response)` |
| edit.vue handleSubmit 调用前 | `console.log('保存商品，参数：', submitForm)` |
| edit.vue handleSubmit 调用后 | `console.log('保存商品结果：', response)` |

## 10. 验收标准

### 10.1 商品列表页

- [ ] 商品列表页以分页表格形式展示商品数据，默认每页 10 条
- [ ] 表格列展示商品名称、品牌、分类（完整路径）、计量单位、上下架状态（标签样式）、创建时间和更新时间
- [ ] 搜索区支持按商品名称模糊搜索，输入名称后点击搜索按钮或按回车刷新列表（pageNum 重置为 1）
- [ ] 搜索区支持按品牌下拉筛选，品牌下拉数据源为全部品牌列表
- [ ] 搜索区支持按分类筛选（分类级联选择器，checkStrictly 支持任意层级选择）
- [ ] 搜索区支持按上下架状态筛选（已上架/已下架）
- [ ] 多个筛选条件可组合使用
- [ ] 重置按钮清空所有筛选条件（spuName='', brandId/categoryId/publishStatus=undefined），以默认条件查询
- [ ] 分页组件切换页码和每页条数后正确刷新列表数据，保持当前搜索条件
- [ ] "新增商品"按钮跳转编辑页（新增模式，无路由参数）
- [ ] 上架状态商品显示"查看"和"下架"按钮，下架状态商品显示"编辑"、"上架"和"删除"按钮
- [ ] 查看按钮跳转编辑页（只读模式，query={id, mode:'view'}），页面所有字段禁用
- [ ] 编辑按钮跳转编辑页（编辑模式，query={id}），页面正确回显商品信息
- [ ] 上架按钮直接调用上架接口，成功后提示"上架成功"并刷新列表
- [ ] 下架按钮弹出确认框"确认下架该商品？下架后用户端将不再展示该商品。"，确认后调用下架接口，成功后提示并刷新
- [ ] 删除按钮弹出确认框"确认删除该商品？删除后将同时删除关联的 SKU、轮播图和详情图数据，此操作不可恢复。"，确认后调用删除接口，成功后提示并刷新
- [ ] 操作按钮（新增/编辑/删除/上架/下架）受若依权限指令 v-hasPermi 控制，无权限时按钮不显示
- [ ] 商品列表为空时展示空数据提示"暂无商品数据，请先新增商品"
- [ ] 列表页加载时同时加载品牌全部列表和分类树数据

### 10.2 商品编辑页

- [ ] 新增模式下所有字段为空或默认值，分类级联选择器加载完整分类树，仅可选择三级分类节点（checkStrictly: false）
- [ ] 选择三级分类后，品牌下拉自动加载该分类下绑定的品牌列表
- [ ] 选择三级分类后，规格模板区自动加载该分类下可用的规格模板列表
- [ ] 分类下无绑定品牌时展示提示"该分类下暂无绑定品牌"
- [ ] 未选择分类时，规格模板区展示提示"请先选择三级分类"
- [ ] 选择和切换规格模板后，正确展示规格项和值标签，并计算预计生成 SKU 数量
- [ ] 编辑模式下切换分类时弹出确认提示"切换分类可能影响已关联商品的规格选择范围，确认继续？"
- [ ] 编辑模式下切换规格模板且已有 SKU 时弹出确认提示"将清除已有 SKU 组合并重新生成，确认继续？"
- [ ] 自动生成 SKU 正确执行笛卡尔积，生成所有规格组合，SKU 名称由商品名称和规格组合拼接
- [ ] 手动添加 SKU 弹出对话框展示所有规格项及其可选值列表，用户选择一组规格后，系统根据所选规格正确生成一行 SKU，且所选规格组合不与已有 SKU 重复
- [ ] 手动添加 SKU 弹窗确认前校验每个规格项均已选择，未选择时提示"请选择{规格项名}"
- [ ] 手动添加 SKU 弹窗中规格组合重复时弹出提示"该规格组合已存在"
- [ ] 批量填充售价和库存：打开弹窗 → 填写售价和/或库存 → 确认后正确填充所有 SKU 行的对应字段，可用库存自动计算
- [ ] 每条 SKU 可独立上传缩略图（通过 ruoyi-file 上传至 MinIO）
- [ ] 每条 SKU 可编辑售价和总库存，可用库存自动计算（= 总库存 - 锁定库存）
- [ ] SKU 表格展示已售列（soldNum，只读，默认 0）
- [ ] SKU 编码列在新增模式下展示"-"，编辑模式下展示已有编码
- [ ] 支持删除 SKU 行
- [ ] 添加 SKU 规格按钮（SKU 列表区上方快捷入口）可用
- [ ] 上架状态区在新增模式下展示提示文字"新增商品保存后默认为下架状态，需在列表页手动上架"
- [ ] 上架状态区在编辑/查看模式下以标签形式展示当前上下架状态（上架=绿色，下架=灰色）
- [ ] 轮播图和详情图通过 `<el-upload>` 组件上传，上传前校验文件类型（仅 image/*）和大小（不超过 5MB）
- [ ] 轮播图和详情图支持上传多张、调整排序号、删除
- [ ] 基础表单校验：商品名称必填（最大 200 字符）、分类必选（三级）、品牌必选、计量单位必选
- [ ] 保存自定义校验：轮播图至少一张、详情图至少一张、规格模板必选、SKU 列表至少一条、每条 SKU 售价大于 0、总库存大于等于 0
- [ ] 校验失败时给出明确提示信息
- [ ] 保存时按钮显示 loading 状态，防止重复提交
- [ ] 新增成功后提示"新增成功"并跳转回列表页
- [ ] 编辑成功后提示"修改成功"并跳转回列表页
- [ ] 取消按钮返回列表页，不保存修改
- [ ] 查看模式下所有表单字段和上传组件禁用，不显示保存按钮，仅显示取消按钮
- [ ] 编辑模式下正确回显 SPU 基础信息、轮播图列表（含排序号）、详情图列表（含排序号）、规格模板选中状态、SKU 完整列表

### 10.3 接口

- [ ] 商品分页查询接口支持按商品名称模糊搜索、品牌 ID/分类 ID/上下架状态精确筛选，返回正确的分页数据和总数
- [ ] 商品详情接口返回 SPU 基础信息、完整 SKU 列表（specValue 解析为 JSON 数组）、轮播图列表、详情图列表
- [ ] 新增商品接口校验参数完整性和业务规则（分类/品牌/规格有效性、轮播图/详情图/SKU 非空等），事务性保存四表数据
- [ ] 新增商品接口正确生成 SKU 编码（格式：SPU_ID + 三位序号，如 1000001）
- [ ] 编辑商品接口校验商品存在且为下架状态，采用"先删后增"策略更新 SKU/轮播图/详情图数据
- [ ] 删除商品接口校验商品存在且为下架状态，逻辑删除 SPU 及所有关联数据（在同一事务中）
- [ ] 上架商品接口校验上架条件（轮播图至少一张、详情图至少一张、至少一个 stock_available > 0 的 SKU），校验通过后更新状态
- [ ] 下架商品接口校验商品存在且为上架状态，更新状态为下架
- [ ] 所有接口遵循若依权限注解校验，无权限时返回明确错误
- [ ] 所有接口遵循若依统一响应格式（AjaxResult）

### 10.4 文件上传

- [ ] 轮播图、详情图、SKU 缩略图可通过 ruoyi-file 模块（POST /file/upload）成功上传至 MinIO 对象存储
- [ ] 上传成功后列表页和编辑页可正常加载展示图片
- [ ] 上传前校验文件类型（仅图片）和文件大小（不超过 5MB），不满足时给出提示
- [ ] 图片 URL 正确保存到对应数据库字段（gmall_product_carousel.img_url、gmall_product_detail_img.img_url、gmall_product_sku.sku_img）

### 10.5 权限

- [ ] 商品信息管理菜单正确接入若依菜单体系，权限标识 product:info:list
- [ ] 新增（product:info:add）、编辑（product:info:edit）、删除（product:info:remove）、查看（product:info:query）、上下架（product:info:publish）按钮受权限标识控制，无权限时不显示
- [ ] 所有接口受 @PreAuthorize 权限注解保护，无权限时返回明确错误

### 10.6 日志

- [ ] 新增、编辑、删除、上架、下架操作在若依操作日志中可查（@Log 注解生效，businessType 分别为 INSERT/UPDATE/DELETE/UPDATE/UPDATE）
- [ ] 后端关键节点 debug 日志已输出参数和业务处理结果，info 日志记录关键操作结果
- [ ] 上架校验失败、参数校验失败、编辑/删除校验失败时 warn 日志记录拒绝原因
- [ ] 前端关键接口调用前后有 console.log 输出参数和返回值
- [ ] 日志内容包含必要的业务标识（spuId、spuName、skuCount 等），不输出敏感信息
