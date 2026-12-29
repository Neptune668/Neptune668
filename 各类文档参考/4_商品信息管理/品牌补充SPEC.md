# 尚品智选品牌管理补充 SPEC —— 按分类查询品牌接口

## 1. 文档说明

### 1.1 文档目的

本文档是《尚品智选品牌管理 SPEC》的补充实现规格说明（SPEC），基于《品牌管理补充概要设计》编写。品牌管理模块在商品信息管理编辑页中，运营人员选择三级分类后需要联动加载该分类下已绑定的品牌列表，经核查品牌管理模块现有接口，缺少按分类 ID 查询品牌列表的接口。本文档对该补充功能的实现细节进行精确定义，为编码开发提供直接依据。

### 1.2 适用范围

- 后端：gmall-product 服务中 `com.atguigu.gmall.product.brand.controller.BrandInfoController` 新增方法，`com.atguigu.gmall.product.brand.service.BrandInfoService` 接口和 `com.atguigu.gmall.product.brand.service.impl.BrandInfoServiceImpl` 实现类新增方法。
- 前端：管理后台 `frontend-admin/src/api/product/brand.ts` 中新增 `getBrandsByCategory` 方法，商品信息管理编辑页 `product/info/edit.vue` 中调用该接口实现品牌联动加载。
- 数据库：本次补充不新增或修改数据库表，仅使用已有的 `gmall_product_brand_info` 表和 `gmall_product_brand_category` 表。

### 1.3 相关文档

| 文档 | 路径 | 说明 |
|---|---|---|
| PRD | `project/doc/1_PRD/尚品智选电商项目PRD.md` | 品牌管理功能描述见 5.1.1 节，分类品牌管理见 5.1.4 节 |
| 概要设计总纲 | `project/doc/3_概要设计/尚品智选电商项目概要设计总纲.md` | 系统级架构、模块划分与统一设计规范 |
| 品牌管理 SPEC | `project/doc/5_各个模块的文档/2_品牌管理/SPEC.md` | 品牌管理模块完整 SPEC，本补充文档对其追加接口 |
| 商品信息管理概要设计 | `project/doc/5_各个模块的文档/4_商品信息管理/概要设计.md` | 调用方模块的概要设计，见 6.4.2 节"调用品牌管理" |
| 商品信息管理 SPEC | `project/doc/5_各个模块的文档/4_商品信息管理/SPEC.md` | 调用方模块的完整 SPEC，见 5.2.1.2 节商品详情查询 |
| 品牌管理补充概要设计 | `project/doc/5_各个模块的文档/4_商品信息管理/品牌管理补充概要设计.md` | 本补充设计的概要设计依据 |

## 2. 模块概览

### 2.1 补充范围与定位

本次补充属于品牌管理模块（`com.atguigu.gmall.product.brand`）的功能追加，在已有的 BrandInfoController 和 BrandInfoService 中新增按分类查询品牌方法，不新增 Controller 类、不修改数据库表结构、不新增 Mapper。新增接口路径为 `GET /product/brand/byCategory/{categoryId}`，复用品牌列表查询权限 `product:brand:list`。

### 2.2 依赖与调用关系

```
┌────────────────────────────────────────────────────────────────┐
│                    商品信息管理编辑页                               │
│            frontend-admin/src/views/product/info/edit.vue        │
│  选择三级分类 → handleCategoryChange → loadBrandList(categoryId)   │
└──────────────────────┬─────────────────────────────────────────┘
                       │ GET /product/brand/byCategory/{categoryId}
                       ▼
┌────────────────────────────────────────────────────────────────┐
│         品牌管理模块（同服务内追加）                                  │
│         com.atguigu.gmall.product.brand                          │
│  ┌────────────────────────────────────────────────────────┐    │
│  │ BrandInfoController.getBrandsByCategory                 │    │
│  │ BrandInfoService.getBrandsByCategory                    │    │
│  │ BrandInfoServiceImpl.getBrandsByCategory                │    │
│  └──────────────┬─────────────────────────────────────────┘    │
│                 │                                                   │
│                 ▼                                                   │
│  ┌────────────────────────────────────────────────────────┐    │
│  │ BrandCategoryMapper.selectList (按 categoryId 查关系)     │    │
│  │ BrandInfoMapper.selectBatchIds (批量查品牌基本信息)        │    │
│  │ CategoryInfoMapper.selectById (校验三级分类有效性)         │    │
│  └────────────────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────────────┘
                       │
                       │ 使用的表
                       ▼
  ┌────────────────────────────────────────────────────────────────┐
  │  gmall_product_brand_info         (品牌基本信息)                  │
  │  gmall_product_brand_category     (品牌分类关系)                  │
  │  gmall_product_category_info      (分类信息，校验三级分类)          │
  └────────────────────────────────────────────────────────────────┘
```

**说明**：

- 品牌模块与商品模块同属 gmall-product 服务，不涉及 Feign 远程调用，Controller/Service 直接通过同服务内 Mapper 查询。
- 调用方为商品信息管理编辑页，选择三级分类后通过前端 API 调用此接口获取分类下绑定的品牌列表。
- 分类校验通过同服务内 `CategoryInfoMapper.selectById` 完成，校验分类存在且 `category_level = 3`。

## 3. 目录与文件放置

### 3.1 后端变更文件

本次补充仅修改已有的品牌管理模块文件，不新增文件：

```
project/gmall2026/gmall-modules/gmall-product/src/main/java/com/atguigu/gmall/product/brand/
├── controller/
│   └── BrandInfoController.java           # 【修改】新增 getBrandsByCategory 方法
├── service/
│   ├── BrandInfoService.java               # 【修改】新增 getBrandsByCategory 方法声明
│   └── impl/
│       └── BrandInfoServiceImpl.java       # 【修改】新增 getBrandsByCategory 方法实现
├── mapper/
│   ├── BrandInfoMapper.java                # 不变，复用已有 selectById
│   └── BrandCategoryMapper.java            # 不变，复用已有 selectList
└── entity/
    └── BrandListVO.java                    # 不变，复用已有返回对象
```

### 3.2 前端变更文件

```
project/gmall2026-admin-frontend/src/
├── api/product/
│   └── brand.ts                            # 【修改】新增 getBrandsByCategory 方法
└── views/product/info/
    └── edit.vue                            # 【修改】调用 getBrandsByCategory 实现品牌联动
```

## 4. 数据库设计

本次补充不新增或修改数据库表。使用的已有表结构参见《尚品智选品牌管理 SPEC》第 4 章：

- `gmall_product_brand_info`：品牌基本信息表（id, brand_name, logo_file_url, remark, create_user_id, create_time, update_user_id, update_time, is_deleted）
- `gmall_product_brand_category`：品牌分类关系表（id, brand_id, category_id, create_user_id, create_time, update_user_id, update_time, is_deleted）
- `gmall_product_category_info`：分类信息表（id, category_name, category_level, parent_id, sort_num, create_user_id, create_time, update_user_id, update_time, is_deleted），仅用于校验三级分类有效性

## 5. 后端设计

### 5.1 Entity 层

本次补充不新增 Entity 类，复用已有类：

- **BrandListVO**：`com.atguigu.gmall.product.brand.entity.BrandListVO`，字段 `id(Long)`、`brandName(String)`、`logoFileUrl(String)`，用于按分类查询品牌的返回对象。定义参见《尚品智选品牌管理 SPEC》5.1.5 节。

### 5.2 Controller 层新增方法

在已有的 **BrandInfoController**（`com.atguigu.gmall.product.brand.controller.BrandInfoController`）中新增以下方法：

| 方法名 | 请求方式 | 路径 | 权限注解 | 日志注解 | 说明 |
|---|---|---|---|---|---|
| getBrandsByCategory | GET | /byCategory/{categoryId} | @PreAuthorize("product:brand:list") | 无 | 按三级分类查询关联的品牌列表 |

#### 5.2.1 getBrandsByCategory — 按分类查询品牌列表

- **参数**：
  - `categoryId(Long)`：三级分类 ID，必填，路径参数
- **返回值**：`AjaxResult`（data 为 `List<BrandListVO>`，每个元素含 id、brandName、logoFileUrl）
- **逻辑**：
  1. 打印 debug 日志：`按分类查询品牌请求：categoryId={}`
  2. 调用 `brandInfoService.getBrandsByCategory(categoryId)`
  3. 打印 info 日志：`按分类查询品牌完成，品牌数：{}`
  4. 返回 `AjaxResult.success(brandList)`

### 5.3 Service 层新增方法

#### 5.3.1 BrandInfoService 接口新增方法

在已有接口中新增方法声明：

| 方法名 | 参数 | 返回 | 说明 |
|---|---|---|---|
| getBrandsByCategory | Long categoryId | List\<BrandListVO\> | 按三级分类查询关联的未删除品牌列表，仅含 id、brandName、logoFileUrl |

#### 5.3.2 BrandInfoServiceImpl 新增实现

在已有实现类中新增方法：

**getBrandsByCategory** — 按分类查询品牌列表：

1. 入口 debug 日志：`按分类查询品牌：categoryId={}`
2. 校验 categoryId 非空，为空则抛出业务异常，打印 warn 日志：`分类ID为空`
3. 调用 `categoryInfoMapper.selectById(categoryId)` 校验分类存在且 `categoryLevel = 3`，不满足则抛出业务异常，打印 warn 日志：`分类校验失败：categoryId={}, 原因={分类不存在/非三级分类}`
4. 调用 `brandCategoryMapper.selectList(new LambdaQueryWrapper<BrandCategory>().eq(BrandCategory::getCategoryId, categoryId))` 查询所有该分类下未逻辑删除的品牌分类关系记录（MyBatis Plus 的 `@TableLogic` 自动处理 is_deleted = 0）
5. 收集关系记录列表中的所有 `brandId`，调用 `brandInfoMapper.selectBatchIds(brandIds)` 批量查询品牌基本信息，组装为 `BrandListVO` 添加到结果列表。由于 `deleteBrand` 删除品牌时在同一事务中同步逻辑删除了对应的 `BrandCategory` 关系记录（两个实体均使用 `@TableLogic`），因此能查出 `BrandCategory` 记录的 `brand_id` 必然对应未删除的品牌，无需逐个判断品牌是否存在。
6. 组装 `List<BrandListVO>`：每个元素设置 `id`（brandId）、`brandName`、`logoFileUrl`
7. info 日志：`按分类查询品牌完成，品牌数：{}`
8. 返回品牌列表（分类下无绑定品牌时返回空列表，非错误）

### 5.4 Mapper 层

本次补充不新增 Mapper 类，复用已有 Mapper：

| Mapper | 类路径 | 复用方法 | 业务场景 |
|---|---|---|---|
| BrandInfoMapper | `com.atguigu.gmall.product.brand.mapper.BrandInfoMapper` | selectBatchIds(ids) | 根据 brandId 列表批量查询品牌基本信息（id、brandName、logoFileUrl） |
| BrandCategoryMapper | `com.atguigu.gmall.product.brand.mapper.BrandCategoryMapper` | selectList(wrapper) | 按 categoryId 查询所有未删除的品牌分类关系记录 |
| CategoryInfoMapper | `com.atguigu.gmall.product.category.mapper.CategoryInfoMapper` | selectById(id) | 校验分类 ID 对应的分类存在且 categoryLevel = 3 |

所有操作使用 MyBatis Plus 内置方法，不编写 XML SQL。

## 6. 前端设计

### 6.1 前端 API 新增方法

在已有的 **frontend-admin/src/api/product/brand.ts** 文件中新增方法：

| 方法名 | 请求方式 | 接口路径 | 参数 | 说明 |
|---|---|---|---|---|
| getBrandsByCategory | GET | /product/brand/byCategory/{categoryId} | categoryId(number) | 按三级分类查询品牌列表，用于商品建档时品牌联动加载 |

**方法实现**：

```typescript
// 按三级分类查询品牌列表
export function getBrandsByCategory(categoryId: number): Promise<AjaxResult<BrandListVO[]>> {
  return request({
    url: '/product/brand/byCategory/' + categoryId,
    method: 'get'
  })
}
```

### 6.2 调用方集成说明

商品信息管理编辑页（`project/gmall2026-admin-frontend/src/views/product/info/edit.vue`）已通过 `import { getBrandsByCategory } from "@/api/product/brand"` 引入该方法，在分类变更回调 `handleCategoryChange` 中调用 `loadBrandList(categoryId)` 方法：

**loadBrandList 方法逻辑**：

1. 打印日志：`console.log('按分类查询品牌，categoryId：', categoryId)`
2. 调用 `getBrandsByCategory(categoryId)` 获取该分类下的品牌列表
3. 打印日志：`console.log('分类品牌列表：', response)`
4. 将返回的品牌列表赋值给 `brandList`（ref），刷新品牌下拉选项
5. 若返回空数组，品牌下拉展示空数据提示"该分类下暂无绑定品牌"

`loadBrandList` 方法在 `initPage`（编辑/查看模式回显时）和 `handleCategoryChange`（分类变更时）中被调用。分类变更时还会清空已选的 `brandId`。

详细调用方逻辑参见《尚品智选商品信息管理 SPEC》第 6.2.4 节 `loadBrandList` 方法。

## 7. 接口契约

### 7.1 统一响应结构

本次补充接口遵循若依统一响应格式 `AjaxResult`：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": null
}
```

### 7.2 按分类查询品牌列表

- **路径**：`GET /product/brand/byCategory/{categoryId}`
- **权限**：product:brand:list

**请求参数**：

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| categoryId | Long | 是 | 三级分类 ID，路径参数 |

**成功响应**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": [
    {
      "id": 1,
      "brandName": "华为",
      "logoFileUrl": "http://minio-server/bucket/huawei-logo.png"
    },
    {
      "id": 2,
      "brandName": "小米",
      "logoFileUrl": "http://minio-server/bucket/xiaomi-logo.png"
    }
  ]
}
```

**分类下无绑定品牌时返回**：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": []
}
```

**错误码**：

| 错误码 | 说明 |
|---|---|
| 400 | 分类 ID 不能为空 |
| 400 | 分类不存在或不是三级分类 |

## 8. 权限配置

### 8.1 新增接口权限

新增接口复用品牌管理模块已有权限标识，不新增权限点：

| 权限标识 | 权限名称 | 类型 | 说明 |
|---|---|---|---|
| product:brand:list | 品牌列表查询 | 菜单+接口 | 原品牌管理列表权限，新增接口复用此标识 |

本次补充接口的调用场景为商品信息管理编辑页，用户在拥有商品信息管理菜单权限的前提下才能进入编辑页并调用此接口，因此不需额外分配权限。

## 9. 日志点清单

### 9.1 后端日志点

| 位置 | 级别 | 内容格式 |
|---|---|---|
| BrandInfoController.getBrandsByCategory | debug | `按分类查询品牌请求：categoryId={}` |
| BrandInfoController.getBrandsByCategory | info | `按分类查询品牌完成，品牌数：{}` |
| BrandInfoServiceImpl.getBrandsByCategory 入口 | debug | `按分类查询品牌：categoryId={}` |
| BrandInfoServiceImpl.getBrandsByCategory 完成 | info | `按分类查询品牌完成，品牌数：{}` |
| BrandInfoServiceImpl.getBrandsByCategory categoryId 为空 | warn | `按分类查询品牌参数无效：categoryId=` |
| BrandInfoServiceImpl.getBrandsByCategory 校验失败 | warn | `分类校验失败：categoryId={}, 原因={分类不存在/非三级分类}` |

### 9.2 前端日志点

| 位置 | 内容格式 |
|---|---|
| edit.vue loadBrandList 调用前 | `console.log('按分类查询品牌，categoryId：', categoryId)` |
| edit.vue loadBrandList 调用后 | `console.log('分类品牌列表：', response)` |

## 10. 验收标准

### 10.1 接口功能

- [ ] 接口 `GET /product/brand/byCategory/{categoryId}` 正确返回指定三级分类下所有关联的未删除品牌列表（仅含 id、brandName、logoFileUrl）
- [ ] 分类 ID 为空时返回 400 错误"分类 ID 不能为空"
- [ ] 分类不存在时返回 400 错误"分类不存在或不是三级分类"
- [ ] 分类不是三级分类（如一级分类或二级分类）时返回 400 错误"分类不存在或不是三级分类"
- [ ] 分类下无绑定品牌时返回空数组（HTTP 200，非错误）
- [ ] 品牌已被逻辑删除（is_deleted = 1）的不出现在返回结果中
- [ ] 品牌分类关系已被逻辑删除的不出现在返回结果中
- [ ] 接口受 `product:brand:list` 权限保护，无权限时返回明确错误

### 10.2 前端集成

- [ ] `getBrandsByCategory` 方法正确调用接口并返回类型安全的 `BrandListVO[]`
- [ ] 接口调用前后 `console.log` 输出参数和返回值
- [ ] 商品编辑页选择三级分类后，品牌下拉选项仅展示该分类下的绑定品牌
- [ ] 分类下无绑定品牌时，品牌下拉展示空数据提示"该分类下暂无绑定品牌"
- [ ] 切换分类后品牌列表正确刷新，不残留上一次查询结果

### 10.3 日志

- [ ] 后端 Controller 层 debug 和 info 日志按规范输出
- [ ] 后端 Service 层 debug、info 和 warn 日志按规范输出
- [ ] 校验失败时 warn 日志记录失败原因（分类不存在 / 非三级分类）
- [ ] 日志内容包含 categoryId 等必要业务标识，不输出敏感信息

### 10.4 兼容性

- [ ] 品牌管理模块已有的其他接口（分页查询、详情、新增、编辑、删除、获取全部品牌）功能不受影响
- [ ] 品牌管理模块的数据库表结构不发生变更
- [ ] 品牌管理模块的已有 Mapper 类不发生变更
- [ ] 品牌管理模块的已有菜单配置和权限配置不发生变更
