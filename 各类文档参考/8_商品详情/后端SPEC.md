# 尚品智选微信小程序商品详情页后端 SPEC

## 1. 文档说明

### 1.1 文档目的

本文档是尚品智选微信小程序商品详情页模块的后端实现规格说明，基于《尚品智选电商项目 PRD》、概要设计总纲、商品信息管理 SPEC、商品详情页前端 SPEC 和《关于缓存的若干问题》编写。

本文档明确 `gmall-product` 服务中商品详情后端接口、类路径、数据对象、缓存策略、Redis KV 结构、接口契约、日志点和验收标准，为后续编码提供直接依据。

### 1.2 适用范围

- 后端服务：`project/gmall2026/gmall-modules/gmall-product`
- 后端包路径：`com.atguigu.gmall.product.detail`
- 对外接口：`GET /app/product/{skuId}`
- 数据范围：复用商品信息管理模块已有的 `gmall_product_spu`、`gmall_product_sku`、`gmall_product_carousel`、`gmall_product_detail_img` 四张表
- 缓存范围：商品详情聚合缓存、SKU 到 SPU 映射缓存、空值缓存、Redisson 互斥锁
- 不包含范围：购物车、结算、下单、支付、评价、收藏、浏览历史

### 1.3 相关文档

| 文档 | 路径 | 说明 |
|---|---|---|
| PRD | `project/doc/1_PRD/尚品智选电商项目PRD.md` | 5.2.4 商品详情页定义详情展示、规格切换、加购和立即购买 |
| 概要设计总纲 | `project/doc/3_概要设计/尚品智选电商项目概要设计总纲.md` | 商品服务、Redis、微信小程序端和统一响应规范 |
| 商品信息管理 SPEC | `project/doc/5_各个模块的文档/4_商品信息管理/SPEC.md` | SPU、SKU、轮播图、详情图表结构和后台商品上下架规则 |
| 商品详情前端 SPEC | `project/doc/5_各个模块的文档/8_商品详情/前端SPEC.md` | 小程序详情页接口路径、请求参数和响应字段 |
| 缓存策略说明 | `project/doc/5_各个模块的文档/8_商品详情/关于缓存的若干问题.md` | Cache-Aside、穿透、雪崩、击穿、写后脏读处理方案 |

## 2. 模块概览

### 2.1 模块定位

商品详情后端模块属于 `gmall-product` 商品服务的用户端导购能力，面向微信小程序提供公开浏览接口。模块以 `skuId` 为入口，校验 SKU 和所属 SPU 的可售状态，聚合同一 SPU 下 SKU 列表、轮播图和详情图，返回前端商品详情页所需的完整数据。

商品详情页是高频读取链路，后端必须实现基于旁路缓存的查询流程，并处理缓存穿透、缓存雪崩、缓存击穿和写后脏读问题。

### 2.2 依赖关系

```text
微信小程序商品列表页
  |-- 点击商品，携带 skuId
  v
GET /app/product/{skuId}
  |
  v
AppProductDetailController
  |
  v
ProductDetailService.getAppProductDetail(skuId)
  |
  |-- RedisService
  |     |-- gmall:product:detail:sku:{skuId}
  |     |-- gmall:product:detail:spu:{spuId}
  |     |-- gmall:product:detail:spu:{spuId}:mutex
  |
  |-- RedissonClient / RLock
  |
  |-- ProductSkuMapper
  |-- ProductSpuMapper
  |-- ProductCarouselMapper
  |-- ProductDetailImgMapper
  |
  v
返回 ProductDetailResult
```

### 2.3 核心处理原则

| 事项 | 设计要求 |
|---|---|
| 查询入口 | 必须使用 `skuId`，不得要求小程序传 `spuId` |
| 可访问性 | 公开浏览接口，游客可访问，不接入后台 RBAC |
| 可售校验 | SKU 存在且未删除；SPU 存在、未删除且 `publishStatus = 1` |
| SKU 列表 | 返回同一 SPU 下全部未删除 SKU；`stockAvailable <= 0` 的 SKU 可以返回，由前端置灰 |
| 图片排序 | 轮播图和详情图按 `imgSort` 升序返回 |
| 展示字段 | 返回数字字段，不返回 `priceText`、`stockText`、`salesText` 等拼接文案 |
| 缓存粒度 | SPU 维度缓存完整详情 VO，SKU 维度缓存 `skuId -> spuId` 映射 |
| 写后一致性 | 商品新增不写缓存；编辑、删除、上架、下架、库存变更后删除相关缓存并执行延迟双删 |

## 3. 目录与文件放置

### 3.1 后端目录结构

```text
project/gmall2026/gmall-modules/gmall-product/src/main/java/com/atguigu/gmall/product/detail/
├── controller/
│   └── AppProductDetailController.java        # 微信小程序商品详情接口控制器
├── service/
│   ├── ProductDetailService.java              # 商品详情服务接口
│   └── impl/
│       └── ProductDetailServiceImpl.java      # 商品详情服务实现，含旁路缓存和 Redisson 互斥加载
├── entity/
│   ├── AppProductDetailVO.java                # 小程序商品详情聚合返回对象
│   ├── AppProductSkuVO.java                   # 小程序 SKU 返回对象
│   ├── AppProductImageVO.java                 # 小程序商品图片返回对象
│   └── AppSpecValueItemVO.java                # SKU 规格值项
├── constant/
│   └── ProductDetailCacheConstants.java       # 商品详情缓存 key、TTL、空值标记常量
└── config/
    └── RedissonConfig.java                    # Redisson 配置；若 starter 已自动装配，可只保留依赖和配置说明
```

### 3.2 复用文件

```text
project/gmall2026/gmall-modules/gmall-product/src/main/java/com/atguigu/gmall/product/info/
├── mapper/
│   ├── ProductSpuMapper.java
│   ├── ProductSkuMapper.java
│   ├── ProductCarouselMapper.java
│   └── ProductDetailImgMapper.java
└── entity/
    ├── ProductSpu.java
    ├── ProductSku.java
    ├── ProductCarousel.java
    └── ProductDetailImg.java
```

商品详情模块不新增 Mapper，不编写 XML SQL，所有查询使用 MyBatis Plus 内置 `selectById`、`selectOne`、`selectList`。

### 3.3 依赖补充

`gmall-product/pom.xml` 需要补充 Redis 和 Redisson 依赖：

```xml
<dependency>
    <groupId>com.ruoyi</groupId>
    <artifactId>ruoyi-common-redis</artifactId>
</dependency>
<dependency>
    <groupId>org.redisson</groupId>
    <artifactId>redisson-spring-boot-starter</artifactId>
</dependency>
```

如项目父 POM 未统一管理 Redisson 版本，需要在父 POM 或 `gmall-product` 模块中显式指定版本。

## 4. 数据库设计

### 4.1 数据库范围说明

商品详情后端模块只读取商品信息管理模块已有表，不新增数据库表，不修改表结构，不新增外键和索引。

| 表名 | 用途 | 本模块读取字段 |
|---|---|---|
| `gmall_product_spu` | 商品 SPU 主表 | `id`、`spu_name`、`publish_status`、`is_deleted` |
| `gmall_product_sku` | 商品 SKU 表 | `id`、`spu_id`、`spec_value`、`sku_name`、`sku_img`、`price`、`stock_available`、`sold_num`、`is_deleted` |
| `gmall_product_carousel` | 商品轮播图表 | `id`、`spu_id`、`img_url`、`img_sort`、`is_deleted` |
| `gmall_product_detail_img` | 商品详情图表 | `id`、`spu_id`、`img_url`、`img_sort`、`is_deleted` |

### 4.2 查询约束

1. 根据 `skuId` 查询 `gmall_product_sku`，SKU 不存在或已逻辑删除时返回商品不存在。
2. 根据 SKU 的 `spu_id` 查询 `gmall_product_spu`，SPU 不存在、已逻辑删除或未上架时返回商品不可购买。
3. 查询同一 `spu_id` 下全部未删除 SKU，按 `id` 升序返回。
4. 查询同一 `spu_id` 下全部未删除轮播图和详情图，按 `img_sort` 升序、`id` 升序返回。
5. `spec_value` 存储为 JSON 字符串，服务端必须解析成数组对象返回，解析失败时记录 warn 日志并返回空数组。

### 4.3 设计约束

1. 商品详情读取链路不允许更新数据库。
2. 商品详情读取接口不改变库存，不做库存锁定。
3. `stockAvailable <= 0` 的 SKU 可在 `skuList` 中返回，前端负责置灰并禁止提交。
4. 商品编辑、删除、上架、下架和后续库存变更必须触发缓存失效，详见第 6 章。

## 5. 后端设计

### 5.1 Entity 层

#### 5.1.1 AppProductDetailVO

- 类路径：`com.atguigu.gmall.product.detail.entity.AppProductDetailVO`
- 用途：小程序商品详情聚合响应对象，对齐前端 `ProductDetailResult`
- 注解：`@Data`
- 字段：

| 字段名 | Java 类型 | 必填 | 说明 |
|---|---|---|---|
| spuId | Long | 是 | SPU ID |
| spuName | String | 是 | 商品名称 |
| selectedSku | AppProductSkuVO | 是 | 当前路径 `skuId` 命中的 SKU |
| skuList | List<AppProductSkuVO> | 是 | 同一 SPU 下 SKU 列表 |
| carouselImgList | List<AppProductImageVO> | 是 | 轮播图列表 |
| detailImgList | List<AppProductImageVO> | 是 | 详情图列表 |

#### 5.1.2 AppProductSkuVO

- 类路径：`com.atguigu.gmall.product.detail.entity.AppProductSkuVO`
- 用途：小程序 SKU 展示和切换对象
- 注解：`@Data`
- 字段：

| 字段名 | Java 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | SKU ID |
| spuId | Long | 是 | SPU ID |
| specValue | List<AppSpecValueItemVO> | 是 | SKU 规格组合 |
| skuName | String | 是 | SKU 名称 |
| skuImg | String | 否 | SKU 缩略图 URL |
| price | BigDecimal | 是 | 售价，单位元 |
| stockAvailable | Integer | 是 | 可用库存 |
| soldNum | Integer | 是 | 已售数量 |

#### 5.1.3 AppSpecValueItemVO

- 类路径：`com.atguigu.gmall.product.detail.entity.AppSpecValueItemVO`
- 用途：SKU 规格值项
- 注解：`@Data`
- 字段：

| 字段名 | Java 类型 | 必填 | 说明 |
|---|---|---|---|
| key | String | 是 | 规格项名称，如颜色、内存、尺寸 |
| value | String | 是 | 规格值 |

#### 5.1.4 AppProductImageVO

- 类路径：`com.atguigu.gmall.product.detail.entity.AppProductImageVO`
- 用途：轮播图和详情图通用返回对象
- 注解：`@Data`
- 字段：

| 字段名 | Java 类型 | 必填 | 说明 |
|---|---|---|---|
| id | Long | 是 | 图片记录 ID |
| imgUrl | String | 是 | 图片访问 URL |
| imgSort | Integer | 是 | 排序号 |

### 5.2 Controller 层

#### 5.2.1 AppProductDetailController

- 类路径：`com.atguigu.gmall.product.detail.controller.AppProductDetailController`
- 请求路径前缀：无独立前缀，方法直接映射 `/app/product/{skuId}`
- 继承：`BaseController`
- 依赖注入：`ProductDetailService productDetailService`
- 权限要求：公开接口，不加 `@RequiresPermissions`

| 方法名 | 请求方式 | 路径 | 权限注解 | 日志注解 | 说明 |
|---|---|---|---|---|---|
| getAppProductDetail | GET | `/app/product/{skuId}` | 无 | 无 | 小程序按 SKU ID 查询商品详情 |

方法详细说明：

| 参数名 | 类型 | 必填 | 来源 | 说明 |
|---|---|---|---|---|
| skuId | Long | 是 | PathVariable | SKU ID |

- 返回值：`AjaxResult`，`data` 为 `AppProductDetailVO`
- 入口日志：`debug` 输出 `小程序商品详情查询请求：skuId={}`
- 完成日志：`info` 输出 `小程序商品详情查询完成：skuId={}, spuId={}, skuCount={}`
- 逻辑：校验 `skuId` 不为空且大于 0，调用 `productDetailService.getAppProductDetail(skuId)`，返回 `success(detailVO)`

### 5.3 Service 层

#### 5.3.1 ProductDetailService

- 类路径：`com.atguigu.gmall.product.detail.service.ProductDetailService`

| 方法名 | 参数 | 返回 | 说明 |
|---|---|---|---|
| getAppProductDetail | Long skuId | AppProductDetailVO | 基于 SKU ID 查询小程序商品详情，包含缓存读取和互斥加载 |
| removeProductDetailCache | Long spuId | void | 删除指定 SPU 的详情缓存和锁相关 key |
| removeProductDetailCacheBySkuId | Long skuId | void | 根据 SKU ID 删除所属 SPU 的详情缓存 |
| delayRemoveProductDetailCache | Long spuId | void | 延迟二次删除缓存，用于写后脏读兜底 |

#### 5.3.2 ProductDetailServiceImpl

- 类路径：`com.atguigu.gmall.product.detail.service.impl.ProductDetailServiceImpl`
- 注解：`@Service`
- 依赖注入：

| 依赖 | 用途 |
|---|---|
| `RedisService redisService` | 读写和删除 Redis 缓存 |
| `RedissonClient redissonClient` | 获取商品维度互斥锁 |
| `ProductSpuMapper productSpuMapper` | 查询 SPU |
| `ProductSkuMapper productSkuMapper` | 查询当前 SKU 和同 SPU SKU 列表 |
| `ProductCarouselMapper productCarouselMapper` | 查询轮播图 |
| `ProductDetailImgMapper productDetailImgMapper` | 查询详情图 |
| `ObjectMapper objectMapper` | 解析 SKU `specValue` JSON |

##### 5.3.2.1 getAppProductDetail

核心逻辑：

1. 打印入口 debug 日志：`查询小程序商品详情：skuId={}`。
2. 校验 `skuId`，为空或小于等于 0 时记录 warn 日志并抛出 `商品参数缺失`。
3. 读取 SKU 映射缓存 `gmall:product:detail:sku:{skuId}`。
4. 若映射缓存命中空值标记，直接抛出 `商品不存在或已下架`。
5. 若映射缓存命中 `spuId`，进入 SPU 详情缓存读取流程。
6. 若映射缓存未命中，查询 DB 中当前 SKU；不存在时写入 SKU 空值缓存，抛出 `商品不存在或已下架`。
7. 查询到 SKU 后写入 SKU 映射缓存 `skuId -> spuId`，TTL 使用随机偏移。
8. 读取 SPU 详情缓存 `gmall:product:detail:spu:{spuId}`。
9. 若详情缓存命中空值标记，抛出 `商品不存在或已下架`。
10. 若详情缓存命中正常数据，从 `skuList` 中根据入参 `skuId` 重新设置 `selectedSku` 后返回。
11. 若详情缓存未命中，获取 Redisson 锁 `gmall:product:detail:spu:{spuId}:mutex`。
12. 获取锁失败时短暂 sleep 50ms 后重试，最多重试 3 次；超过次数仍失败时抛出 `商品详情加载繁忙，请稍后重试`。
13. 获取锁成功后 Double Check 再读一次详情缓存。
14. 仍未命中时调用 `queryProductDetailFromDb(skuId, spuId)` 查询 DB 并组装 VO。
15. DB 查询结果为空时写入 SPU 空值缓存，TTL 3 分钟。
16. DB 查询结果正常时写入 SPU 详情缓存，TTL 为 30 分钟 + 0~10 分钟随机偏移。
17. 释放锁前必须判断 `lock.isHeldByCurrentThread()`。
18. 打印完成 info 日志：`查询小程序商品详情完成：skuId={}, spuId={}, skuCount={}`。

中文伪代码：

```text
getAppProductDetail(skuId):
  校验 skuId
  spuId = 从 sku 映射缓存读取 skuId
  如果命中空标记：抛出商品不存在
  如果未命中：
    sku = 查询 SKU
    如果 sku 不存在：写 sku 空标记并抛出商品不存在
    spuId = sku.spuId
    写 skuId -> spuId 映射缓存

  detail = 从 spu 详情缓存读取 spuId
  如果命中正常数据：按 skuId 设置 selectedSku 后返回
  如果命中空标记：抛出商品不存在

  lock = redissonClient.getLock(spu详情锁)
  如果拿锁失败：短暂等待后重试
  拿锁成功后：
    Double Check 再读缓存
    如果命中：设置 selectedSku 后返回
    detail = 查询 DB 并组装
    如果 detail 为空：写空标记
    否则：写正常详情缓存
    返回 detail
  finally:
    当前线程持有锁才释放
```

##### 5.3.2.2 queryProductDetailFromDb

- 方法名：`queryProductDetailFromDb`
- 参数：`Long skuId, Long spuId`
- 返回：`AppProductDetailVO`
- 访问级别：`private`

逻辑：

1. 根据 `spuId` 查询 SPU。
2. SPU 不存在、已删除或 `publishStatus != 1` 时返回 `null`。
3. 查询同 SPU 下未删除 SKU 列表，按 `id` 升序。
4. SKU 列表为空时返回 `null`。
5. 将 SKU 转换为 `AppProductSkuVO`，解析 `specValue` JSON。
6. 从 SKU 列表中匹配入参 `skuId`，匹配不到时返回 `null`。
7. 查询轮播图列表，按 `imgSort`、`id` 升序转换为 `AppProductImageVO`。
8. 查询详情图列表，按 `imgSort`、`id` 升序转换为 `AppProductImageVO`。
9. 组装 `AppProductDetailVO` 并返回。

##### 5.3.2.3 removeProductDetailCache

- 方法名：`removeProductDetailCache`
- 参数：`Long spuId`
- 返回：`void`

逻辑：

1. 校验 `spuId` 为空时直接返回。
2. 删除 `gmall:product:detail:spu:{spuId}`。
3. 查询该 SPU 下所有 SKU ID，批量删除 `gmall:product:detail:sku:{skuId}`。
4. 记录 info 日志：`商品详情缓存删除完成：spuId={}, skuCount={}`。

##### 5.3.2.4 delayRemoveProductDetailCache

- 方法名：`delayRemoveProductDetailCache`
- 参数：`Long spuId`
- 返回：`void`

逻辑：

1. 通过线程池或 Spring `@Async` 延迟 300ms。
2. 再次调用 `removeProductDetailCache(spuId)`。
3. 捕获异常并记录 warn 日志，不影响主写流程返回。

### 5.4 Mapper 层

商品详情模块复用商品信息管理模块已有 Mapper。

| Mapper | 类路径 | 继承 | 使用方法 | 业务场景 |
|---|---|---|---|---|
| ProductSpuMapper | `com.atguigu.gmall.product.info.mapper.ProductSpuMapper` | `BaseMapper<ProductSpu>` | `selectById` | 查询 SPU 和上架状态 |
| ProductSkuMapper | `com.atguigu.gmall.product.info.mapper.ProductSkuMapper` | `BaseMapper<ProductSku>` | `selectById`、`selectList` | 查询入口 SKU 和同 SPU SKU 列表 |
| ProductCarouselMapper | `com.atguigu.gmall.product.info.mapper.ProductCarouselMapper` | `BaseMapper<ProductCarousel>` | `selectList` | 查询轮播图 |
| ProductDetailImgMapper | `com.atguigu.gmall.product.info.mapper.ProductDetailImgMapper` | `BaseMapper<ProductDetailImg>` | `selectList` | 查询详情图 |

不新增 XML 文件，不手写 SQL。

### 5.5 写操作缓存失效接入

商品详情读取缓存由 `detail` 包实现，但缓存失效必须接入商品信息管理写操作。`ProductInfoServiceImpl` 中以下方法在数据库事务提交成功后删除详情缓存：

| 写操作 | 当前方法 | 缓存处理 |
|---|---|---|
| 新增商品 | `saveProduct` | 不写缓存；新增默认下架，不需要失效 |
| 编辑商品 | `updateProduct` | 更新 DB 成功后删除 `spuId` 详情缓存和 SKU 映射缓存，并触发延迟双删 |
| 删除商品 | `deleteProduct` | 逻辑删除成功后删除 `spuId` 详情缓存和 SKU 映射缓存，并触发延迟双删 |
| 上架商品 | `publishProduct` | 状态更新成功后删除 `spuId` 详情缓存和 SKU 映射缓存，并触发延迟双删 |
| 下架商品 | `unpublishProduct` | 状态更新成功后删除 `spuId` 详情缓存和 SKU 映射缓存，并触发延迟双删 |

实现要求：

1. 写流程必须以数据库为唯一真实来源，不更新缓存内容。
2. 写流程采用“先写 DB，再删缓存”的顺序。
3. 删除缓存动作应放在数据库写入成功之后；如使用事务事件，建议使用 `TransactionSynchronization` 在 commit 后执行。
4. 延迟双删用于清理极小概率的旧值回写，延迟时间建议 300ms。

## 6. 缓存设计

### 6.1 缓存模式

商品详情查询采用 Cache-Aside 旁路缓存：

```text
读流程：
  先读 Redis
  命中则返回
  未命中则获取 Redisson 互斥锁
  锁内 Double Check
  查询 MySQL
  回写 Redis
  返回数据

写流程：
  先写 MySQL
  再删除 Redis
  延迟 300ms 再删除一次
```

### 6.2 缓存穿透处理

| 场景 | 处理 |
|---|---|
| 不存在的 `skuId` | 写入 `gmall:product:detail:sku:{skuId}` 空值标记，TTL 3 分钟 |
| SKU 存在但 SPU 不存在/未上架 | 写入 `gmall:product:detail:spu:{spuId}` 空值标记，TTL 3 分钟 |
| 详情组装结果为空 | 写入 SPU 详情空值标记，TTL 3 分钟 |

空值标记建议使用字符串常量 `__NULL__` 或带 `nullMarker=true` 的轻量对象。为避免反序列化混乱，推荐 SKU 映射空值使用字符串，详情缓存空值使用字符串。

### 6.3 缓存雪崩处理

正常详情缓存 TTL 使用随机偏移：

```text
baseTtl = 30 分钟
randomOffset = 0~10 分钟
actualTtl = baseTtl + randomOffset
```

SKU 映射缓存可使用相同 TTL 策略。空值缓存 TTL 固定 3 分钟，不参与长 TTL。

### 6.4 缓存击穿处理

热点商品详情缓存失效时，必须使用 Redisson `RLock` 做 SPU 维度互斥加载。

| 参数 | 建议值 | 说明 |
|---|---|---|
| lockKey | `gmall:product:detail:spu:{spuId}:mutex` | 按 SPU 维度隔离 |
| waitTime | 200ms | 获取锁最长等待时间 |
| leaseTime | 30s | 自动释放时间，防止死锁 |
| retrySleep | 50ms | 未获取锁时短暂等待 |
| maxRetryCount | 3 | 避免递归无限等待 |

释放锁前必须判断：

```java
if (locked && lock.isHeldByCurrentThread()) {
    lock.unlock();
}
```

### 6.5 写后脏读处理

写操作采用“先写 DB，再删缓存 + 延迟双删”：

```text
updateProduct / deleteProduct / publishProduct / unpublishProduct:
  1. 更新 MySQL
  2. 删除商品详情缓存
  3. 删除 skuId -> spuId 映射缓存
  4. 延迟 300ms 后再次删除
```

此策略用于兜底并发读在旧值查询后、缓存回写前被写操作穿插导致的短暂脏缓存。

## 7. Redis 缓存 KV 数据结构

### 7.1 KV 总览

| Key | Value 类型 | TTL | 说明 |
|---|---|---|---|
| `gmall:product:detail:spu:{spuId}` | `AppProductDetailVO` JSON/对象 | 30~40 分钟 | SPU 维度完整商品详情缓存 |
| `gmall:product:detail:sku:{skuId}` | `Long` 或 `__NULL__` | 30~40 分钟；空值 3 分钟 | SKU 到 SPU 的映射缓存 |
| `gmall:product:detail:spu:{spuId}:mutex` | Redisson lock | 30 秒 | 商品详情互斥加载锁 |

### 7.2 SPU 详情缓存

- Key：`gmall:product:detail:spu:{spuId}`
- 示例 Key：`gmall:product:detail:spu:1000`
- Value 示例：

```json
{
  "spuId": 1000,
  "spuName": "Nordic Lamp 北欧落地灯",
  "selectedSku": {
    "id": 2000,
    "spuId": 1000,
    "specValue": [
      { "key": "颜色", "value": "哑光黑" },
      { "key": "光色", "value": "暖白光" }
    ],
    "skuName": "Nordic Lamp 北欧落地灯 哑光黑 暖白光",
    "skuImg": "https://minio.example.com/gmall/lamp-sku-black.jpg",
    "price": 329.00,
    "stockAvailable": 58,
    "soldNum": 24000
  },
  "skuList": [
    {
      "id": 2000,
      "spuId": 1000,
      "specValue": [
        { "key": "颜色", "value": "哑光黑" },
        { "key": "光色", "value": "暖白光" }
      ],
      "skuName": "Nordic Lamp 北欧落地灯 哑光黑 暖白光",
      "skuImg": "https://minio.example.com/gmall/lamp-sku-black.jpg",
      "price": 329.00,
      "stockAvailable": 58,
      "soldNum": 24000
    }
  ],
  "carouselImgList": [
    {
      "id": 3000,
      "imgUrl": "https://minio.example.com/gmall/lamp-banner-1.jpg",
      "imgSort": 0
    }
  ],
  "detailImgList": [
    {
      "id": 4000,
      "imgUrl": "https://minio.example.com/gmall/lamp-detail-1.jpg",
      "imgSort": 0
    }
  ]
}
```

说明：

1. 缓存值保存完整详情对象，降低后续查询 DB 次数。
2. 返回前必须根据当前请求 `skuId` 从 `skuList` 中重新选择 `selectedSku`，避免同一 SPU 下不同 SKU 入口返回错误选中态。
3. 正常缓存 TTL 为 30~40 分钟。

### 7.3 SKU 映射缓存

- Key：`gmall:product:detail:sku:{skuId}`
- 示例 Key：`gmall:product:detail:sku:2000`
- 正常 Value 示例：

```json
1000
```

- 空值 Value 示例：

```text
__NULL__
```

说明：

1. 商品详情接口以 `skuId` 为入口，SKU 映射缓存用于快速定位 `spuId`。
2. SKU 不存在时写入空值标记，防止恶意不存在 SKU 穿透 DB。
3. 商品编辑、删除、上下架后，需要删除该 SPU 下所有 SKU 映射缓存。

### 7.4 互斥锁 Key

- Key：`gmall:product:detail:spu:{spuId}:mutex`
- 示例 Key：`gmall:product:detail:spu:1000:mutex`
- Value：由 Redisson 管理，不由业务代码直接读写
- Lease Time：30 秒

说明：

1. 锁按 SPU 维度隔离，同一商品只允许一个线程重建详情缓存。
2. 不同 SPU 之间互不阻塞。
3. 业务代码不得手动 `deleteObject(lockKey)` 释放 Redisson 锁。

### 7.5 常量定义

`ProductDetailCacheConstants` 建议定义如下：

```java
public class ProductDetailCacheConstants {
    public static final String PRODUCT_DETAIL_SPU_KEY_PREFIX = "gmall:product:detail:spu:";
    public static final String PRODUCT_DETAIL_SKU_KEY_PREFIX = "gmall:product:detail:sku:";
    public static final String PRODUCT_DETAIL_MUTEX_SUFFIX = ":mutex";
    public static final String NULL_MARKER = "__NULL__";
    public static final long DETAIL_TTL_MINUTES = 30L;
    public static final long DETAIL_TTL_RANDOM_MINUTES = 10L;
    public static final long NULL_TTL_MINUTES = 3L;
    public static final long LOCK_WAIT_MILLIS = 200L;
    public static final long LOCK_LEASE_SECONDS = 30L;
    public static final long LOCK_RETRY_SLEEP_MILLIS = 50L;
    public static final int LOCK_MAX_RETRY_COUNT = 3;
    public static final long DELAY_DELETE_MILLIS = 300L;
}
```

## 8. 接口契约

### 8.1 统一响应结构

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {}
}
```

### 8.2 查询小程序商品详情

- 路径：`GET /app/product/{skuId}`
- 权限：公开接口，游客可访问
- 说明：接口基于路径参数 `skuId` 查询当前 SKU，再聚合同 SPU 下 SKU、轮播图和详情图。

请求参数：

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| skuId | Long | 是 | SKU ID，路径参数，对应 `gmall_product_sku.id` |

成功响应：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {
    "spuId": 1000,
    "spuName": "Nordic Lamp 北欧落地灯",
    "selectedSku": {
      "id": 2000,
      "spuId": 1000,
      "specValue": [
        { "key": "颜色", "value": "哑光黑" },
        { "key": "光色", "value": "暖白光" }
      ],
      "skuName": "Nordic Lamp 北欧落地灯 哑光黑 暖白光",
      "skuImg": "https://minio.example.com/gmall/lamp-sku-black.jpg",
      "price": 329.00,
      "stockAvailable": 58,
      "soldNum": 24000
    },
    "skuList": [
      {
        "id": 2000,
        "spuId": 1000,
        "specValue": [
          { "key": "颜色", "value": "哑光黑" },
          { "key": "光色", "value": "暖白光" }
        ],
        "skuName": "Nordic Lamp 北欧落地灯 哑光黑 暖白光",
        "skuImg": "https://minio.example.com/gmall/lamp-sku-black.jpg",
        "price": 329.00,
        "stockAvailable": 58,
        "soldNum": 24000
      },
      {
        "id": 2001,
        "spuId": 1000,
        "specValue": [
          { "key": "颜色", "value": "砂白" },
          { "key": "光色", "value": "暖白光" }
        ],
        "skuName": "Nordic Lamp 北欧落地灯 砂白 暖白光",
        "skuImg": "https://minio.example.com/gmall/lamp-sku-white.jpg",
        "price": 349.00,
        "stockAvailable": 0,
        "soldNum": 8600
      }
    ],
    "carouselImgList": [
      {
        "id": 3000,
        "imgUrl": "https://minio.example.com/gmall/lamp-banner-1.jpg",
        "imgSort": 0
      }
    ],
    "detailImgList": [
      {
        "id": 4000,
        "imgUrl": "https://minio.example.com/gmall/lamp-detail-1.jpg",
        "imgSort": 0
      }
    ]
  }
}
```

错误码：

| 错误码 | 说明 | 处理要求 |
|---|---|---|
| 400 | `skuId` 为空或格式不合法 | 返回 `商品参数缺失` |
| 404 | 商品或 SKU 不存在 | 返回 `商品不存在或已下架` |
| 409 | 商品未上架或 SKU 不可售 | 返回 `商品暂不可购买` |
| 500 | 服务异常 | 返回 `商品详情加载失败，请稍后重试` |

### 8.3 字段约束

1. `spuId`、`selectedSku.id`、`skuList[].id` 建议后端返回数字类型；前端可按自身类型定义转字符串。
2. `price` 返回数值，单位元，精度到分。
3. `stockAvailable`、`soldNum` 返回数字，不返回拼接文案。
4. `specValue` 必须为数组，不返回 JSON 字符串。
5. `carouselImgList`、`detailImgList` 为空时返回空数组，不返回 `null`。

## 9. 权限配置

### 9.1 权限范围说明

商品详情接口是微信小程序公开导购接口，游客可访问，不接入若依后台 RBAC，不新增菜单，不新增按钮权限。

### 9.2 网关与安全约束

| 项目 | 要求 |
|---|---|
| 网关路由 | `/app/product/**` 路由到 `gmall-product` 服务 |
| 登录态 | 不强制登录 |
| 管理权限 | 不使用 `@RequiresPermissions` |
| 敏感信息 | 响应中不得返回后台创建人、更新人、删除标记、成本价等运营字段 |
| 限流 | 后续可在网关对 `/app/product/**` 配置基础限流，防止异常流量 |

## 10. 日志点清单

### 10.1 后端日志点

| 位置 | 级别 | 内容格式 |
|---|---|---|
| AppProductDetailController.getAppProductDetail 入口 | debug | `小程序商品详情查询请求：skuId={}` |
| AppProductDetailController.getAppProductDetail 完成 | info | `小程序商品详情查询完成：skuId={}, spuId={}, skuCount={}` |
| ProductDetailServiceImpl.getAppProductDetail 入口 | debug | `查询小程序商品详情：skuId={}` |
| ProductDetailServiceImpl.getAppProductDetail 参数异常 | warn | `商品详情参数校验失败：skuId={}, 原因={}` |
| ProductDetailServiceImpl.getAppProductDetail 命中 SKU 空值 | debug | `商品详情 SKU 空值缓存命中：skuId={}` |
| ProductDetailServiceImpl.getAppProductDetail 命中 SPU 缓存 | debug | `商品详情缓存命中：skuId={}, spuId={}` |
| ProductDetailServiceImpl.getAppProductDetail 未命中 | debug | `商品详情缓存未命中：skuId={}, spuId={}` |
| ProductDetailServiceImpl.getAppProductDetail 获取锁成功 | debug | `商品详情缓存重建获取锁成功：spuId={}` |
| ProductDetailServiceImpl.getAppProductDetail 获取锁失败 | warn | `商品详情缓存重建获取锁失败：skuId={}, spuId={}, retryCount={}` |
| ProductDetailServiceImpl.queryProductDetailFromDb 入口 | debug | `从数据库查询商品详情：skuId={}, spuId={}` |
| ProductDetailServiceImpl.queryProductDetailFromDb 不可售 | warn | `商品详情不可售：skuId={}, spuId={}, 原因={}` |
| ProductDetailServiceImpl.queryProductDetailFromDb 完成 | info | `数据库商品详情查询完成：skuId={}, spuId={}, skuCount={}, carouselCount={}, detailImgCount={}` |
| ProductDetailServiceImpl.parseSpecValue 失败 | warn | `解析 SKU 规格值 JSON 失败：skuId={}, specValue={}` |
| ProductDetailServiceImpl.removeProductDetailCache 完成 | info | `商品详情缓存删除完成：spuId={}, skuCount={}` |
| ProductDetailServiceImpl.delayRemoveProductDetailCache 失败 | warn | `商品详情延迟双删失败：spuId={}, 原因={}` |

日志不得输出 token、openid、手机号、完整地址等用户敏感信息。

### 10.2 前端日志对接说明

前端 SPEC 已定义 API 调用前后日志：

| 位置 | 内容格式 |
|---|---|
| getAppProductDetail 调用前 | `console.log('查询小程序商品详情参数：', skuId)` |
| getAppProductDetail 调用后 | `console.log('查询小程序商品详情结果：', response)` |

后端日志需保证可通过 `skuId` 和 `spuId` 与前端日志串联排查。

## 11. 验收标准

### 11.1 接口功能

- [ ] 小程序调用 `GET /app/product/{skuId}` 可获取商品详情聚合数据。
- [ ] 接口入参必须是 `skuId`，不要求前端传 `spuId`。
- [ ] 返回字段包含 `spuId`、`spuName`、`selectedSku`、`skuList`、`carouselImgList`、`detailImgList`。
- [ ] `selectedSku` 与路径参数 `skuId` 对应。
- [ ] `skuList` 返回同一 SPU 下所有未删除 SKU。
- [ ] `specValue` 返回数组对象，不返回 JSON 字符串。
- [ ] 轮播图和详情图按 `imgSort` 升序返回。
- [ ] 商品不存在、SKU 不存在、商品已下架时返回明确错误。

### 11.2 缓存能力

- [ ] 首次查询商品详情时从 DB 查询并写入 `gmall:product:detail:spu:{spuId}`。
- [ ] 再次查询同一 SPU 下任一 SKU 时命中详情缓存。
- [ ] `gmall:product:detail:sku:{skuId}` 能正确缓存 SKU 到 SPU 的映射。
- [ ] 不存在的 SKU 会写入空值缓存，后续请求不再穿透 DB。
- [ ] 正常详情缓存 TTL 带 0~10 分钟随机偏移。
- [ ] 热点 key 过期时 Redisson 互斥锁生效，同一 SPU 同一时刻只有一个线程查 DB 重建缓存。
- [ ] 获取锁后执行 Double Check，避免重复 DB 查询。
- [ ] 锁释放前校验 `isHeldByCurrentThread()`。

### 11.3 写后一致性

- [ ] 商品编辑成功后删除 SPU 详情缓存和该 SPU 下 SKU 映射缓存。
- [ ] 商品删除成功后删除 SPU 详情缓存和该 SPU 下 SKU 映射缓存。
- [ ] 商品上架成功后删除 SPU 详情缓存和该 SPU 下 SKU 映射缓存。
- [ ] 商品下架成功后删除 SPU 详情缓存和该 SPU 下 SKU 映射缓存。
- [ ] 写操作执行延迟双删，延迟时间约 300ms。
- [ ] 写流程不直接更新缓存内容。

### 11.4 性能与稳定性

- [ ] 缓存命中时不查询 MySQL。
- [ ] 缓存未命中时 DB 查询次数只包含当前 SKU、SPU、SKU 列表、轮播图、详情图必要查询。
- [ ] 并发请求下不会出现大量请求同时穿透查询同一热点商品详情。
- [ ] Redis 或 Redisson 异常时记录 error/warn 日志，并返回明确错误，不导致接口线程无限阻塞。
- [ ] 接口返回空数组而不是 `null`，前端不会因空图片或空 SKU 列表白屏。

### 11.5 权限与安全

- [ ] `/app/product/{skuId}` 游客可访问。
- [ ] 接口未添加后台 RBAC 权限注解。
- [ ] 响应中不返回创建人、更新人、删除标记等后台字段。
- [ ] 日志不输出 token、openid、手机号、完整地址等敏感信息。

### 11.6 日志

- [ ] Controller 入口和完成日志完整输出。
- [ ] Service 缓存命中、未命中、重建、空值缓存、异常分支均有日志。
- [ ] 商品不可售、参数异常、规格 JSON 解析失败记录 warn 日志。
- [ ] 缓存删除和延迟双删结果可通过日志排查。
