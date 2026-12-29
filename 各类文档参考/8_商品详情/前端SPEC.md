# 尚品智选微信小程序商品详情页前端 SPEC

## 1. 文档说明

### 1.1 文档目的

本文档是尚品智选微信小程序商品详情页模块的前端实现规格说明，基于 `project/doc/2_原型图/微信端/商品详情页.pen`、`project/doc/1_PRD/尚品智选电商项目PRD.md`、`project/doc/3_概要设计/尚品智选电商项目概要设计总纲.md`、商品信息管理 SPEC、规格管理概要设计、商品列表页前端 SPEC 和当前 `project/gmall2026-wx-frontend` 代码编写。

本文档只覆盖 uniapp + unibest 微信小程序前端页面、状态、交互、API 封装、接口字段约束、入口跳转、样式和验收标准，不新增后端代码、数据库表和后台管理权限。商品详情查询核心接口必须基于 `skuId` 查询。

### 1.2 适用范围

- 前端工程：`project/gmall2026-wx-frontend`
- 商品详情页：`src/pages/product/detail.vue`
- 商品详情类型定义：`src/pages/product/types.ts`
- 商品详情 API 封装：`src/api/product.ts`
- 商品详情 API 类型：`src/api/types/product.ts`
- 商品列表页跳转承接：`src/pages/search/list.vue`
- 不包含范围：后端商品详情聚合实现、购物车后端实现、结算页后端实现、库存锁定、订单创建、支付链路。

### 1.3 相关文档

| 文档 | 路径 | 说明 |
|---|---|---|
| PRD | `project/doc/1_PRD/尚品智选电商项目PRD.md` | 5.2.4 商品详情页，定义详情展示、规格切换、加购和立即购买 |
| 概要设计总纲 | `project/doc/3_概要设计/尚品智选电商项目概要设计总纲.md` | 导购模块承接商品详情、购物车和交易转化 |
| 商品详情页原型 | `project/doc/2_原型图/微信端/商品详情页.pen` | 商品详情主页面、加购弹层、立即购买弹层 |
| 商品信息管理 SPEC | `project/doc/5_各个模块的文档/4_商品信息管理/SPEC.md` | SPU、SKU、轮播图、详情图表和字段定义 |
| 规格管理概要设计 | `project/doc/5_各个模块的文档/3_规格管理/概要设计.md` | 规格模板和 SKU `specValue` JSON 格式说明 |
| 商品列表前端 SPEC | `project/doc/5_各个模块的文档/6_商品列表/前端SPEC.md` | 商品列表点击商品后携带 `skuId` 进入详情页 |
| unibest 指导手册 | `project/doc/5_各个模块的文档/环境搭建/unibest-uniapp微信小程序开发上手指导手册.md` | 小程序页面、接口、登录态和目录规范参考 |

## 2. 模块概览

### 2.1 模块定位

商品详情页是微信小程序导购链路的转化页，承接商品列表页传入的 `skuId`，展示商品轮播图、标题、当前 SKU 价格、销量、库存、规格选项和详情长图。

页面支持用户切换 SKU、调整购买数量、加入购物车和立即购买。游客可浏览详情；加入购物车、立即购买属于登录态能力，前端需在提交前校验登录态并引导登录。

### 2.2 依赖关系

```text
商品列表页 pages/search/list.vue
  |-- handleProductClick(product)
  |-- uni.navigateTo('/pages/product/detail?skuId={skuId}')
  v
商品详情页 pages/product/detail.vue
  |-- onLoad 读取 skuId
  |-- GET /app/product/{skuId}
  |-- 渲染轮播图、标题、价格、销量、库存、规格、详情图
  |-- 切换规格后以新 skuId 刷新当前展示
  |-- 加入购物车 / 立即购买前校验登录、SKU 和库存
  v
购物车页 pages/cart/index.vue（已有占位）
结算页 pages/order/confirm.vue（后续模块）
```

### 2.3 原型结构摘要

| 区域 | 原型节点 | 主要内容 | 交互要求 |
|---|---|---|---|
| 顶部安全区 | `statusBar` | 微信状态栏占位 | 使用 `safeAreaInsets` / `systemInfo.statusBarHeight` 计算，不手写时间电量 |
| 导航栏 | `navBar` | 返回、标题、更多 | 返回上一页；存在弹层时先关闭弹层 |
| 轮播区 | `carousel` | 商品主图、轮播图 | 根据 `carouselImgList` 渲染，空数据使用 SKU 图兜底 |
| 信息区 | `titleBox`、`priceBoxNew` | 商品标题、到手价、已售 | 标题来自 `spuName` / `skuName`，价格和销量直接使用数字字段 |
| 详情图片区 | `detailSection` | 详情长图 | 按 `imgSort` 顺序展示 `detailImgList` |
| 底部操作栏 | `bottomBar` | 购物车、加入购物车、立即购买 | 固定底部，避开底部安全区 |
| 加购弹层 | `cartSheet` | SKU 图、价格、数量、规格选项 | 选择 SKU 和数量后提交加购 |
| 购买弹层 | `buySheet` | 地址、SKU 图、价格、库存、规格选项 | 展示默认地址占位，选择 SKU 和数量后进入结算 |

## 3. 目录与文件放置

### 3.1 后端目录结构

本 SPEC 只完成微信小程序前端部分，不新增后端 Controller、Service、Mapper、Entity。

```text
project/gmall2026/
└── 本期不新增商品详情页后端代码
```

### 3.2 前端目录结构

```text
project/gmall2026-wx-frontend/src/
├── pages/
│   ├── product/
│   │   ├── detail.vue                 # 商品详情页
│   │   └── types.ts                   # 商品详情页面状态和展示类型
│   └── search/
│       └── list.vue                   # 商品列表页，点击商品携带 skuId 进入详情
└── api/
    ├── product.ts                     # 商品详情 API 封装
    └── types/
        └── product.ts                 # 商品详情接口请求和响应类型
```

### 3.3 页面注册要求

`src/pages/product/detail.vue` 必须使用 `definePage`，由 uni-pages 自动生成 `pages.json`。

```ts
definePage({
  style: {
    navigationStyle: 'custom',
    navigationBarTitleText: '商品详情',
  },
})
```

商品详情页不是 tabbar 页面，商品列表页进入详情页必须使用 `uni.navigateTo`。

## 4. 数据库与前端对象

### 4.1 数据库范围说明

本期商品详情页只开发微信小程序前端，不新增数据库表，不修改已有数据库表，不编写建表 SQL。前端字段来源必须严格取自现有后端商品对象：

| 数据来源 | 后端字段 | 前端用途 |
|---|---|---|
| `gmall_product_spu` | `id`、`spuName`、`publishStatus` | SPU 标识、商品标题、后端可售校验 |
| `gmall_product_sku` | `id`、`spuId`、`specValue`、`skuName`、`skuImg`、`price`、`stockAvailable`、`soldNum` | SKU 切换、图片、价格、库存、销量 |
| `gmall_product_carousel` | `id`、`spuId`、`imgUrl`、`imgSort` | 轮播图 |
| `gmall_product_detail_img` | `id`、`spuId`、`imgUrl`、`imgSort` | 详情长图 |

前端不得要求后端返回拼接后的展示文案，例如 `stockText`、`salesText`、`priceText`。销量、库存、价格展示文案由页面根据 `soldNum`、`stockAvailable`、`price` 计算。

### 4.2 前端数据对象设计

#### 4.2.1 ProductDetailRouteQuery

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
|---|---|---|---|---|
| skuId | string | 是 | `''` | 商品详情入口 SKU ID，来自商品列表页 `product.skuId` |

#### 4.2.2 ProductDetailResult

| 字段名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| spuId | string | 是 | SPU ID，对应 `gmall_product_spu.id` |
| spuName | string | 是 | 商品名称，对应 `spuName` |
| selectedSku | ProductSkuItem | 是 | 当前选中的 SKU，接口按路径 `skuId` 命中 |
| skuList | ProductSkuItem[] | 是 | 同一 SPU 下可售 SKU 列表 |
| carouselImgList | ProductImageItem[] | 是 | 商品轮播图列表 |
| detailImgList | ProductImageItem[] | 是 | 商品详情图列表 |

#### 4.2.3 ProductSkuItem

| 字段名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | 是 | SKU ID，对应 `gmall_product_sku.id` |
| spuId | string | 是 | SPU ID，对应 `gmall_product_sku.spuId` |
| specValue | SpecValueItem[] | 是 | SKU 规格组合，对应 `specValue` JSON 解析结果 |
| skuName | string | 是 | SKU 名称 |
| skuImg | string | 否 | SKU 缩略图 |
| price | number | 是 | 售价，单位元 |
| stockAvailable | number | 是 | 可用库存，页面用来判断是否可购买和限制数量 |
| soldNum | number | 是 | 已售数量，页面自行格式化展示 |

#### 4.2.4 SpecValueItem

| 字段名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| key | string | 是 | 规格项名称，如颜色、内存、尺寸 |
| value | string | 是 | 当前 SKU 对应的规格值 |

#### 4.2.5 ProductImageItem

| 字段名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | 是 | 图片记录 ID |
| imgUrl | string | 是 | 图片访问 URL |
| imgSort | number | 是 | 排序号，数值越小越靠前 |

#### 4.2.6 ProductDetailPageState

| 变量名 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| skuId | Ref<string> | `''` | 当前详情入口 SKU ID |
| productDetail | Ref<ProductDetailResult \| null> | `null` | 商品详情数据 |
| selectedSku | ComputedRef<ProductSkuItem \| null> | 从 `productDetail.selectedSku` 计算 | 当前 SKU |
| quantity | Ref<number> | `1` | 加购或购买数量 |
| activeSheetType | Ref<'none' \| 'cart' \| 'buy'> | `none` | 当前弹层类型 |
| loading | Ref<boolean> | `false` | 详情加载状态 |
| submitting | Ref<boolean> | `false` | 加购或购买提交状态 |
| errorText | Ref<string> | `''` | 详情加载失败文案 |
| statusBarHeight | ComputedRef<number> | 安全区计算值 | 顶部安全区高度，详情页最小按 `62px` 兜底 |
| navBarHeight | number | `54` | 原型导航栏高度 |
| bottomSafeHeight | ComputedRef<number> | 底部安全区计算值 | 底部操作栏避让 |

## 5. 后端设计

### 5.1 后端范围说明

本期前端 SPEC 不新增后端程序。后续后端需提供 `GET /app/product/{skuId}`，返回字段必须与本文档第 7 章接口契约一致，且只能基于现有商品 SPU、SKU、轮播图、详情图字段聚合。

### 5.2 可售校验约束

| 校验项 | 后端约束 | 前端处理 |
|---|---|---|
| 商品存在 | `skuId` 对应 SKU 必须存在且未删除 | 404/400 时展示错误状态 |
| 商品上架 | 所属 SPU `publishStatus = 1` | 非上架时不展示可购买详情 |
| SKU 可售 | `stockAvailable > 0` | 库存为 0 时禁用加购和购买提交 |
| 图片排序 | 轮播图、详情图按 `imgSort` 升序 | 前端按接口顺序渲染，必要时二次排序 |

## 6. 前端设计

### 6.1 商品详情页 detail.vue

- 文件路径：`project/gmall2026-wx-frontend/src/pages/product/detail.vue`
- 页面名称：`ProductDetail`
- 页面类型：普通页面，非 tabbar
- 技术栈：uniapp + Vue3 + TypeScript + unibest + UnoCSS / SCSS
- 导航样式：`navigationStyle: 'custom'`

#### 6.1.1 页面状态

| 变量名 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| skuId | Ref<string> | `''` | 路由传入 SKU ID |
| productDetail | Ref<ProductDetailResult \| null> | `null` | 详情数据 |
| quantity | Ref<number> | `1` | 当前选择数量 |
| activeSheetType | Ref<'none' \| 'cart' \| 'buy'> | `none` | 弹层类型 |
| loading | Ref<boolean> | `false` | 首次加载状态 |
| submitting | Ref<boolean> | `false` | 提交加购或购买状态 |
| statusBarHeight | ComputedRef<number> | `Math.max(topSafeArea, 62)` | 顶部安全区高度 |
| pageContentStyle | ComputedRef<object> | 动态计算 | 主滚动区高度，扣除顶部导航和底部操作栏 |

#### 6.1.2 模板结构

```text
product-detail-page
├── custom-header
│   ├── safe-area
│   └── nav-bar
│       ├── back-button
│       ├── title
│       └── more-button
├── scroll-view detail-content
│   ├── carousel-swiper
│   ├── info-panel
│   │   ├── title-box
│   │   └── price-box
│   └── detail-section
│       └── detail-image x N
├── bottom-bar
│   ├── current-cart-button
│   ├── add-cart-button
│   └── buy-button
└── sku-sheet
    ├── sheet-mask
    └── sheet-panel
        ├── address-row（buy 模式展示）
        ├── sku-top
        ├── quantity-stepper
        ├── spec-title
        ├── spec-chip-list
        └── sheet-submit-button
```

#### 6.1.3 页面区块详细定义

| 区块 | 组件/标签 | 样式要求 | 数据来源 | 交互 |
|---|---|---|---|---|
| 页面容器 | `view` | 背景 `#F5F5F5`，最小高度 100vh | 无 | 无 |
| 顶部安全区 | `view` | 高度 `statusBarHeight`，白底 | `safeAreaInsets`、`systemInfo` | 不与微信状态栏和胶囊按钮重叠 |
| 导航栏 | `view` | 高 54px，白底，底部分割线 | 无 | 返回按钮调用 `handleBack` |
| 轮播区 | `swiper` + `image` | 高 320px，图片 `aspectFill` | `carouselImgList` | 支持滑动，空数据展示 `skuImg` |
| 标题区 | `view` + `text` | 白底卡片，圆角 10px，标题 18px 加粗 | `spuName`、`skuName` | 无 |
| 价格区 | `view` + `text` | 淡橙背景，价格红色 30px | `selectedSku.price`、`selectedSku.soldNum` | 页面格式化为 `已售 2.4w+` |
| 详情图片区 | `image` | 宽度 100%，圆角 10px，懒加载 | `detailImgList` | 纵向滚动 |
| 底部操作栏 | `view` | 固定底部，高 84px + 安全区，白底 | 当前 SKU 库存 | 库存不足时按钮置灰 |
| SKU 弹层 | `view` | 底部弹出，圆角 24px 24px 0 0 | `skuList`、`selectedSku` | 点击遮罩关闭，选择规格切换 SKU |

#### 6.1.4 规格与数量规则

| 规则 | 说明 |
|---|---|
| SKU 命中 | 详情接口根据路由 `skuId` 返回 `selectedSku`；用户点击规格项时，用被点击 SKU 的 `id` 更新当前 `skuId` 和 `selectedSku` |
| 规格展示 | 每个 SKU 的 `specValue` 按 `key:value` 拼接为按钮展示，例如 `颜色: 黑色 / 内存: 8GB` |
| 不可售 SKU | `stockAvailable <= 0` 的规格按钮可展示但置灰，点击时提示 `该规格暂无库存` |
| 数量下限 | `quantity` 最小为 1 |
| 数量上限 | `quantity` 最大不超过 `selectedSku.stockAvailable` |
| SKU 切换 | 切换 SKU 后价格、库存、缩略图、销量同步刷新，数量若超过库存则回落到库存上限 |

#### 6.1.5 方法清单

| 方法名 | 参数 | 返回 | 触发位置 | 说明 |
|---|---|---|---|---|
| initRouteParams | options: Record<string, string> | void | `onLoad` | 解析并校验 `skuId` |
| loadProductDetail | targetSkuId: string | Promise<void> | `onLoad`、SKU 切换 | 调用 `getAppProductDetail(targetSkuId)` |
| applyProductDetail | detail: ProductDetailResult | void | 详情接口成功后 | 赋值详情数据，重置非法数量 |
| handleBack | 无 | void | 返回按钮 | 有弹层先关闭弹层，否则 `uni.navigateBack` |
| handleMoreTap | 无 | void | 更多按钮 | 本期 toast 展示 `功能开发中` |
| handleCartIconTap | 无 | void | 底部购物车图标 | `uni.switchTab({ url: '/pages/cart/index' })` |
| openCartSheet | 无 | void | 加入购物车按钮 | 校验库存后打开加购弹层 |
| openBuySheet | 无 | void | 立即购买按钮 | 校验库存后打开购买弹层 |
| closeSkuSheet | 无 | void | 遮罩、返回按钮 | 关闭弹层，保留页面滚动位置 |
| handleSkuSelect | sku: ProductSkuItem | void | 规格按钮 | 切换当前 SKU |
| decreaseQuantity | 无 | void | 数量减号 | 数量大于 1 时减 1 |
| increaseQuantity | 无 | void | 数量加号 | 数量小于库存时加 1 |
| validateSelectedSku | 无 | boolean | 加购/购买提交前 | 校验 SKU、库存和数量 |
| handleAddCartSubmit | 无 | Promise<void> | 加购弹层确认按钮 | 登录校验通过后提交购物车模块 |
| handleBuySubmit | 无 | void | 购买弹层确认按钮 | 登录校验通过后跳转结算页并传递 `skuId`、`quantity` |
| formatSoldNum | soldNum: number | string | 模板展示 | 将数字销量格式化为展示文案 |
| formatPrice | price: number | string | 模板展示 | 价格保留 2 位或按设计展示 |

#### 6.1.6 登录态处理

| 场景 | 是否需要登录 | 前端处理 |
|---|---|---|
| 打开详情页 | 否 | 游客可浏览 |
| 切换规格 | 否 | 游客可切换 |
| 查看详情图 | 否 | 游客可查看 |
| 点击加入购物车确认 | 是 | 未登录调用 `toLoginPage()` |
| 点击立即购买确认 | 是 | 未登录调用 `toLoginPage()` |
| 点击底部购物车图标 | 后续购物车页决定 | 可先进入购物车页，由购物车页处理未登录状态 |

#### 6.1.7 样式要求

| 样式项 | 规格 |
|---|---|
| 页面背景 | `#F5F5F5` |
| 内容卡片背景 | `#FFFFFF` |
| 主色 | `#E1251B` |
| 主文本 | `#1A1A1A` |
| 次文本 | `#666666` |
| 分割线 | `#EBEBEB` |
| 顶部安全区 | `Math.max(safeAreaInsets.top || systemInfo.statusBarHeight || 0, 62)` |
| 导航栏高度 | 54px |
| 轮播图高度 | 320px |
| 底部操作栏 | 高 84px + `safeAreaInsets.bottom`，固定底部 |
| 加购/购买弹层 | 底部弹出，高度约 746px，顶部圆角 24px |
| 操作按钮 | 高 52px，圆角 26px，文字 16px 加粗 |
| 规格按钮 | 高 46px，圆角 10px，选中红色边框和浅红背景 |

### 6.2 前端 API 封装 product.ts

- 文件路径：`project/gmall2026-wx-frontend/src/api/product.ts`

| 方法名 | 请求方式 | 接口路径 | 参数 | 说明 |
|---|---|---|---|---|
| getAppProductDetail | GET | `/app/product/{skuId}` | skuId: string | 基于 SKU ID 查询商品详情聚合数据 |

API 调用前后必须保留开发日志：

```ts
console.log('查询小程序商品详情参数：', skuId)
console.log('查询小程序商品详情结果：', response)
```

接口失败时页面展示错误状态，不使用包含业务字段不一致的 mock 覆盖真实错误；本地开发如需 mock，mock 字段也必须与 `ProductDetailResult` 完全一致。

### 6.3 API 类型 product.ts

- 文件路径：`project/gmall2026-wx-frontend/src/api/types/product.ts`

| 类型名 | 字段 | 说明 |
|---|---|---|
| ProductDetailResult | spuId, spuName, selectedSku, skuList, carouselImgList, detailImgList | 商品详情聚合响应 |
| ProductSkuItem | id, spuId, specValue, skuName, skuImg, price, stockAvailable, soldNum | SKU 展示和切换字段 |
| SpecValueItem | key, value | SKU 规格值项 |
| ProductImageItem | id, imgUrl, imgSort | 轮播图和详情图通用类型 |

### 6.4 商品列表页跳转补充

商品列表页点击商品时必须以 `skuId` 作为详情主参数：

```ts
function handleProductClick(product: SearchProductItem) {
  const targetSkuId = product.skuId || ''
  if (!targetSkuId) {
    uni.showToast({
      title: '商品信息缺少 SKU ID',
      icon: 'none',
    })
    return
  }
  uni.navigateTo({
    url: `/pages/product/detail?skuId=${encodeURIComponent(targetSkuId)}`,
  })
}
```

`spuId` 可作为列表搜索索引或后续埋点字段存在，但不得作为商品详情页查询主参数。

## 7. 接口契约

### 7.1 统一响应结构

前端按以下统一响应结构处理：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {}
}
```

### 7.2 查询商品详情

- 路径：`GET /app/product/{skuId}`
- 权限：公开浏览接口，游客可访问
- 说明：接口必须基于路径参数 `skuId` 查询当前 SKU，再聚合同 SPU 下可售 SKU、轮播图和详情图。

请求参数：

| 参数名 | 类型 | 必填 | 说明 |
|---|---|---|---|
| skuId | string | 是 | SKU ID，路径参数，对应 `gmall_product_sku.id` |

成功响应：

```json
{
  "code": 200,
  "msg": "操作成功",
  "data": {
    "spuId": "1000",
    "spuName": "Nordic Lamp 北欧落地灯",
    "selectedSku": {
      "id": "2000",
      "spuId": "1000",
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
        "id": "2000",
        "spuId": "1000",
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
        "id": "2001",
        "spuId": "1000",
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
        "id": "3000",
        "imgUrl": "https://minio.example.com/gmall/lamp-banner-1.jpg",
        "imgSort": 0
      },
      {
        "id": "3001",
        "imgUrl": "https://minio.example.com/gmall/lamp-banner-2.jpg",
        "imgSort": 1
      }
    ],
    "detailImgList": [
      {
        "id": "4000",
        "imgUrl": "https://minio.example.com/gmall/lamp-detail-1.jpg",
        "imgSort": 0
      },
      {
        "id": "4001",
        "imgUrl": "https://minio.example.com/gmall/lamp-detail-2.jpg",
        "imgSort": 1
      }
    ]
  }
}
```

错误码：

| 错误码 | 说明 | 前端处理 |
|---|---|---|
| 400 | `skuId` 为空或格式不合法 | 展示 `商品参数缺失`，不发起后续提交 |
| 404 | 商品或 SKU 不存在 | 展示 `商品不存在或已下架` |
| 409 | 商品未上架或 SKU 不可售 | 展示 `商品暂不可购买` |
| 500 | 服务异常 | 展示 `商品详情加载失败，请稍后重试` |

### 7.3 购物车与结算接口约束

本 SPEC 不定义购物车和结算后端接口契约。商品详情页前端只负责在提交前准备最小必要数据：

| 场景 | 最小字段 | 字段来源 | 说明 |
|---|---|---|---|
| 加入购物车 | `skuId`、`quantity` | `selectedSku.id`、`quantity` | 后续以购物车模块 SPEC 为准 |
| 立即购买 | `skuId`、`quantity` | `selectedSku.id`、`quantity` | 后续以结算页/订单模块 SPEC 为准 |

前端不得向购物车或结算链路传递 `stockText`、`priceText`、`salesText` 等拼接文案字段。

## 8. 权限配置

### 8.1 权限范围说明

微信小程序商品详情页为公开导购页面，游客可访问。本期不接入后端 RBAC，不新增权限标识。

### 8.2 页面访问规则

| 页面/操作 | 是否需要登录 | 本期处理 |
|---|---|---|
| 打开商品详情页 | 否 | 正常进入 |
| 查看轮播图和详情图 | 否 | 正常展示 |
| 切换 SKU | 否 | 正常切换 |
| 加入购物车确认 | 是 | 未登录引导登录 |
| 立即购买确认 | 是 | 未登录引导登录 |
| 进入购物车页 | 后续购物车页决定 | 允许跳转到已有购物车占位页 |

## 9. 日志点清单

### 9.1 后端日志点

本期无后端程序，无后端日志点。

### 9.2 前端日志点

| 位置 | 内容格式 | 说明 |
|---|---|---|
| detail.vue onLoad | `console.log('商品详情页入口参数：', options)` | 记录入口 query |
| initRouteParams | `console.log('商品详情页初始化 skuId：', skuId.value)` | 记录归一化后的 SKU ID |
| getAppProductDetail 调用前 | `console.log('查询小程序商品详情参数：', skuId)` | API 调用前参数 |
| getAppProductDetail 调用后 | `console.log('查询小程序商品详情结果：', response)` | API 响应 |
| loadProductDetail catch | `console.log('查询小程序商品详情失败：', error)` | API 异常 |
| handleSkuSelect | `console.log('商品详情切换 SKU：', sku.id)` | SKU 切换 |
| openCartSheet | `console.log('打开加入购物车弹层，skuId=', selectedSku.id)` | 加购弹层 |
| openBuySheet | `console.log('打开立即购买弹层，skuId=', selectedSku.id)` | 购买弹层 |
| handleAddCartSubmit | `console.log('提交加入购物车：', { skuId, quantity })` | 加购提交 |
| handleBuySubmit | `console.log('立即购买进入结算：', { skuId, quantity })` | 购买提交 |

日志只用于开发调试，不能输出手机号、详细地址、token、openid 等敏感信息。购买弹层中的地址展示来自后续地址模块时，日志不得打印完整地址。

## 10. 验收标准

### 10.1 页面布局

- [ ] 打开 `pages/product/detail?skuId=2000` 时展示商品详情页，不显示 unibest 示例内容。
- [ ] 页面包含自定义顶部安全区、返回按钮、标题、更多按钮、轮播图、商品标题、价格、销量、详情图片区和底部操作栏。
- [ ] 顶部导航栏不能与微信顶部状态栏、胶囊按钮重叠。
- [ ] 页面主体高度和底部操作栏使用同一份安全区数据计算，底部按钮不被底部安全区遮挡。
- [ ] 轮播图、详情图缺失时页面不白屏，并有稳定占位。
- [ ] 商品标题超长时最多展示合理行数，不挤压价格区和底部操作栏。

### 10.2 入口与接口

- [ ] 商品列表页点击商品后使用 `/pages/product/detail?skuId={skuId}` 跳转。
- [ ] 商品详情页未获取到 `skuId` 时提示 `商品参数缺失`，不调用详情接口。
- [ ] 商品详情页调用 `GET /app/product/{skuId}`，不得调用基于 `spuId` 的详情接口。
- [ ] 详情接口响应字段只使用 `spuId`、`spuName`、`selectedSku`、`skuList`、`carouselImgList`、`detailImgList` 及其子字段。
- [ ] 页面展示销量、库存、价格时由前端基于 `soldNum`、`stockAvailable`、`price` 格式化，不要求后端返回拼接文本。

### 10.3 SKU 与库存

- [ ] 默认选中接口返回的 `selectedSku`。
- [ ] 切换 SKU 后，价格、库存、缩略图、规格选中态同步更新。
- [ ] `stockAvailable <= 0` 的 SKU 不允许提交加购或立即购买。
- [ ] 数量最小为 1，最大不超过当前 SKU 的 `stockAvailable`。
- [ ] 切换 SKU 后当前数量超过库存时自动回落到库存上限。

### 10.4 加购与购买弹层

- [ ] 点击加入购物车打开加购弹层，弹层展示 SKU 图、价格、数量步进器和规格选项。
- [ ] 点击立即购买打开购买弹层，弹层除 SKU 信息外展示地址区域占位。
- [ ] 有弹层时点击返回按钮先关闭弹层，不直接退出详情页。
- [ ] 弹层关闭后保留详情页已浏览位置。
- [ ] 未登录点击加购确认或购买确认时跳转登录，不直接提交。

### 10.5 日志与异常

- [ ] API 调用前后均输出前端调试日志。
- [ ] 接口异常时展示错误状态或 toast，不出现页面白屏。
- [ ] 商品不存在、已下架、SKU 不可售时给出明确提示。
- [ ] 日志不输出 token、openid、手机号、完整地址等敏感信息。
