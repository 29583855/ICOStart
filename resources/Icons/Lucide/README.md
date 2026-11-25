# Lucide 图标来源与使用说明

更新日期：2026-11-14。

项目来源：https://github.com/lucide-icons/lucide

固定提交：`55782beff3a0133df79c417eb68f96e8f19e2404`。

本目录保留该提交 `icons/` 目录中的 14 个 SVG 原稿：`x`、`type`、`file`、`folder`、`sliders-horizontal`、`plus`、`keyboard`、`calendar-days`、`power`、`search`、`palette`、`check`、`chevron-left`、`chevron-right`。

完整上游许可见 [LICENSE](LICENSE)，包含 Lucide 的 ISC 许可与 Feather 衍生部分的 MIT 许可，保留原版权声明及免责条款。LICENSE 文件 SHA-256：`B495047BD93A9B06913511076F504DABA17D5BBEB3E0650F3BB53A4220329C57`。

ICOStart 在 `src/App/App.UiButtons.pas` 的 `DrawUiGlyph` 中，依据这些图标的 24×24 坐标网格转绘并简化部分路径，统一线宽、圆形线帽和端点。实际运行使用 GDI+ 矢量路径，不加载 SVG，也不联网获取图标。原稿用于设计追溯；实际绘制结果属于适配版本，并非逐条照搬 SVG 路径。

图标颜色由按钮状态或当前皮肤传入。此目录不替换应用原有 S 图标，也不引入 VCL 控件库或第三方运行时。
